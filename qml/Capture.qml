import QtQuick

Item {
    readonly property bool checkFollow: Qt.application.arguments.includes("--check-follow")
    property int frameNumber: 0
    // Run with --capture --check-follow in the isolated preview profile.
    Timer {
        running: checkFollow
        repeat: true
        interval: 750
        property real step: 0
        property int attempts: 0
        property int previous: -1
        property int passes: 0
        property var checks: [
            ["Lyrics", 25], ["Lyrics", 104], ["Lyrics", 165],
            ["Now", -1], ["Now", 52], ["Now", 125],
            ["Lyrics", -1], ["Now", -1]
        ]
        function begin() {
            const check = checks[passes];
            win.go(check[0]);
            if (check[1] >= 0)
                win.send("seek", check[1]);
            previous = -1;
            attempts = 0;
        }
        onTriggered: {
            if (++attempts > 45) {
                backend.report("FAIL timeout at step " + step + " check " + passes + " status " + win.playback.status);
                Qt.quit();
                return;
            }
            if (step === 0) {
                win.send("volume", 0.04);
                win.send("search", "Daft Punk Get Lucky");
            } else if (step === 1) {
                const song = win.results.songs.find(s => s.title.startsWith("Get Lucky") && s.artist.includes("Daft Punk"));
                if (!song || win.results.busy)
                    return;
                win.send("play", song);
                win.send("volume", 0.04);
            } else if (step === 2) {
                if (win.playback.status !== "Playing" || !win.lyrics.lines?.length || !win.now?.title.startsWith("Get Lucky"))
                    return;
                begin();
            } else if (step === 3) {
                const pane = win.screenItem.lyricView;
                const pos = win.playback.position;
                const target = checks[passes][1];
                if (!pane || !pane.currentRow || (target >= 0 && (pos < target - 1 || pos > target + 35)))
                    return;
                const expected = pane.lines.filter(l => l.time <= pos).length - 1;
                if (win.playback.status !== "Playing" || expected !== pane.current || Math.abs(pane.centerError) > 1 || !pane.currentRow.active)
                    return;
                if (previous < 0) {
                    previous = expected;
                    if (passes === 0 || passes === 4)
                        return;
                }
                if ((passes === 0 || passes === 4) && previous === expected)
                    return;
                backend.report(win.page + " at " + pos.toFixed(1) + "s, line " + expected + ", initial " + previous + ", center error " + pane.centerError.toFixed(2));
                win.shot("follow-" + passes + "-" + win.page);
                if (++passes < checks.length) {
                    begin();
                    return;
                }
                win.send("toggle");
                prefs.libFilter = "all";
                prefs.libView = "grid";
                win.go("Library");
            } else if (step === 4) {
                win.shot("library");
                prefs.libFilter = "liked";
            } else if (step === 5) {
                win.shot("library-liked");
                prefs.libFilter = "all";
                prefs.libView = "list";
            } else if (step === 6) {
                win.shot("library-list");
                const album = win.library.albums.find(a => a.all.length > 1);
                if (!album) {
                    backend.report("FAIL no verified album in preview library");
                    Qt.quit();
                    return;
                }
                win.openAlbum(album, null);
            } else if (step === 7) {
                win.shot("album");
                win.expanded = true;
            } else if (step === 8) {
                win.shot("tracklist");
                win.screenItem.view.flick(0, -1200);
            } else if (step === 9) {
                win.shot("scroll");
                win.screenItem.view.cancelFlick();
                step = 9.5;
                return;
            } else if (step === 9.5) {
                win.shot("scroll-idle");
                win.go("Home");
                step = 10;
                return;
            } else if (step === 10) {
                win.shot("home");
                win.width = 1000;
                win.height = 700;
            } else {
                win.shot("minimum");
                backend.report("PASS " + passes + " lyric checks");
                Qt.quit();
            }
            step++;
        }
    }
    property string savedTint: ""
    FrameAnimation {
        id: frames
        running: false
        onTriggered: {
            win.shot("motion-" + frameNumber++);
            if (frameNumber === 6)
                stop();
        }
    }
    Timer {
        running: !checkFollow
        repeat: true
        interval: 900
        property real step: 0
        property int retries: 0
        property int misses: 0
        onTriggered: {
            if (step > 0 && (win.screenOpacity < 0.999 || Math.abs(win.screenShift) > 0.01))
                return;
            if (step === 0) {
                if (!savedTint)
                    savedTint = prefs.tint;
                prefs.kind = 5;
                prefs.reduce = false;
                prefs.libFilter = "all";
                prefs.libSort = "custom";
                prefs.libView = "grid";
                win.shot(win.library.likes.length ? "returning" : "empty");
                search.text = "Kevin MacLeod Monkeys Spinning Monkeys";
                win.runSearch();
            } else if (step === 1) {
                if ((!win.results.songs.length || win.results.busy) && retries++ < 15)
                    return;
                win.shot("search");
                search.clear();
                if (win.results.songs.length) {
                    let s = win.results.songs.find(x => x.sources.some(y => y[0] === "incompetech")) || win.results.songs[0];
                    console.log(JSON.stringify(s.sources));
                    win.send("volume", 0.04);
                    win.send("play", s);
                    if (!win.liked(s))
                        win.send("like", s);
                    if (!win.albed(s))
                        win.send("alb", s);
                    if (!win.library.lists.length)
                        win.send("create", {
                            name: "On repeat",
                            song: s
                        });
                }
                win.go("Home");
            } else if (step === 2) {
                if (win.feed.busy && retries++ < 15)
                    return;
                backend.report("queue after single play=" + win.queue.length + " now=" + (win.now ? win.now.title : "none"));
                win.shot("home");
                win.go("Library");
                frames.start();
            } else if (step === 3) {
                win.shot("library");
                prefs.libFilter = "all";
                prefs.libSort = "custom";
                prefs.libView = "list";
                step = 3.25;
                return;
            } else if (step === 3.25) {
                win.shot("library-list");
                prefs.libView = "grid";
                prefs.libFilter = "liked";
                step = 3.5;
                return;
            } else if (step === 3.5) {
                win.shot("library-liked");
                prefs.libFilter = "all";
                if (win.library.albums.length)
                    win.openAlbum(win.library.albums.find(a => a.all.length) || win.library.albums[0], null);
                else
                    win.go("Liked Songs");
                step = 4;
                return;
            } else if (step === 4) {
                if (win.page !== "Album" || !win.screenItem || win.screenItem.collection !== true)
                    return;
                win.shot("album");
                if (win.album?.all.length) {
                    win.expanded = true;
                    step = 4.25;
                    return;
                }
                win.go("Liked Songs");
                step = 5;
                return;
            } else if (step === 4.25) {
                win.shot("tracklist");
                if (win.screenItem && win.screenItem.view)
                    win.screenItem.view.contentY = 150;
                step = 4.5;
                return;
            } else if (step === 4.5) {
                if (win.screenItem && win.screenItem.view) {
                    const v = win.screenItem.view;
                    backend.report("album ch=" + v.contentHeight + " y=" + v.contentY + " h=" + v.height + " n=" + v.count + " hdr=" + (v.headerItem ? v.headerItem.height : "?"));
                }
                win.shot("album-scrolled");
                if (win.screenItem && win.screenItem.view)
                    win.screenItem.view.contentY = 0;
                win.go("Liked Songs");
                step = 5;
                return;
            } else if (step === 5) {
                win.shot("likes");
                win.listIndex = 0;
                win.go("Playlist");
            } else if (step === 6) {
                win.shot("playlist");
                win.go("Queue");
            } else if (step === 7) {
                win.shot("queue");
                win.go("Lyrics");
            } else if (step === 8) {
                win.shot("lyrics");
                win.send("seek", 50);
                win.artistPage("Daft Punk", "Daft Punk");
            } else if (step === 9) {
                if (win.artist.songs?.length) {
                    let s = win.artist.songs[0];
                    if (!win.albed(s))
                        win.send("alb", s);
                }
                win.shot("artist");
                win.go("Settings");
            } else if (step === 10) {
                const sv = win.screenItem && win.screenItem.view ? win.screenItem.view : win.screenItem;
                backend.report("settings y=" + (sv ? sv.contentY : "?") + " ch=" + (sv ? sv.contentHeight : "?") + " spectrum0=" + JSON.stringify((win.playback.spectrum || []).slice(0, 6)));
                backend.report("layout title=" + titlebar.height + " search=" + searchPanel.width + "x" + searchPanel.height + " sx=" + searchPanel.mapToItem(win.contentItem, 0, 0).x + " sy=" + searchPanel.mapToItem(win.contentItem, 0, 0).y + " center=" + (searchPanel.mapToItem(win.contentItem, 0, 0).x + searchPanel.width / 2) + " winW=" + win.width + " brandRight=" + titlebar.brandRight + " buttonsLeft=" + titlebar.buttonsLeft + " settings=" + settingsPanel.width + "x" + settingsPanel.height + " settingsX=" + settingsPanel.mapToItem(win.contentItem, 0, 0).x + " transport=" + transport.width + "x" + transport.height + " tx=" + transport.x + " ty=" + transport.mapToItem(win.contentItem, 0, 0).y + " body=" + body.width + "x" + body.height + " bodyY=" + body.mapToItem(win.contentItem, 0, 0).y + " suggest=" + suggestPop.mapToItem(win.contentItem, 0, 0).x + "," + suggestPop.mapToItem(win.contentItem, 0, 0).y + "," + suggestPop.width + " shade=" + shade.width + "x" + shade.height);
                win.shot("settings");
                win.send("toggle");
                win.go("Home");
                prefs.kind = 0;
            } else if (step <= 25) {
                if (step === 11)
                    win.send("toggle");
                win.shot(win.names[step - 11]);
                prefs.kind = step === 25 ? 5 : step - 10;
            } else if (step === 26) {
                if (win.library.likes[0])
                    win.send("play", win.library.likes[0]);
                win.go("Now");
                win.miniOpen = true;
            } else if (step === 27) {
                if (win.library.likes[0] && win.now?.id !== win.library.likes[0].id)
                    return;
                backend.grab(mini, "mini");
                win.miniOpen = false;
                win.shot("now");
                if (win.screenItem && win.screenItem.tab !== undefined) {
                    win.screenItem.tab = 1;
                    step = 27.5;
                    return;
                }
                win.width = 1000;
                win.height = 700;
                win.go("Home");
            } else if (step === 27.5) {
                win.shot("now-queue");
                win.screenItem.tab = 0;
                win.width = 1000;
                win.height = 700;
                win.go("Home");
                step = 27;
            } else if (step === 28) {
                backend.report("min layout w=" + win.width + " h=" + win.height + " title=" + titlebar.height + " search=" + searchPanel.width + "x" + searchPanel.height + " sx=" + searchPanel.mapToItem(win.contentItem, 0, 0).x + " sy=" + searchPanel.mapToItem(win.contentItem, 0, 0).y + " center=" + (searchPanel.mapToItem(win.contentItem, 0, 0).x + searchPanel.width / 2) + " brandRight=" + titlebar.brandRight + " buttonsLeft=" + titlebar.buttonsLeft + " settingsX=" + settingsPanel.mapToItem(win.contentItem, 0, 0).x + " transportY=" + transport.mapToItem(win.contentItem, 0, 0).y + " bodyY=" + body.mapToItem(win.contentItem, 0, 0).y);
                win.shot("minimum");
                win.go("Settings");
            } else if (step === 29) {
                win.shot("minimum-settings");
                win.go("Now");
            } else if (step === 30) {
                win.shot("now-small");
                win.showSongMenu(win.now || win.queue[0], 430, 300);
            } else if (step === 31) {
                win.shot("menu");
                songMenu.close();
                win.go("Library");
            } else if (step === 32) {
                win.shot("library-late");
                win.edit("create");
            } else if (step === 33) {
                win.shot("dialog");
                dialog.close();
                win.width = 1280;
                win.height = 860;
                win.artistPage("Daft Punk", "Daft Punk");
            } else if (step === 34) {
                if (!win.artist.songs || !win.artist.songs.length)
                    return;
                const stray = win.artist.songs.find(x => x.album && !win.albed(x));
                if (stray)
                    win.albumFor(stray);
                else
                    win.go("Home");
            } else if (step === 35) {
                win.shot("album-unsaved");
                win.go("Home");
                win.width = 3840;
                win.height = 2160;
            } else if (step === 36) {
                win.shot("large");
                backend.report("large layout w=" + win.width + " h=" + win.height + " title=" + titlebar.height + " search=" + searchPanel.width + "x" + searchPanel.height + " sx=" + searchPanel.mapToItem(win.contentItem, 0, 0).x + " center=" + (searchPanel.mapToItem(win.contentItem, 0, 0).x + searchPanel.width / 2) + " brandRight=" + titlebar.brandRight + " buttonsLeft=" + titlebar.buttonsLeft + " transportY=" + transport.mapToItem(win.contentItem, 0, 0).y + " bodyY=" + body.mapToItem(win.contentItem, 0, 0).y);
                backend.report("toneA=" + win.coverTone + " toneB=" + win.coverDeep + " title=" + (win.now?.title || "") + " page=" + win.page + " album=" + (win.album ? win.album.name + " saved=" + win.album.songs.length + " all=" + win.album.all.length + " exp=" + win.expanded : "none"));
                win.width = 1280;
                win.height = 860;
                win.go("Home");
            } else if (step === 37) {
                const home = win.screenItem.item;
                const view = home && home.view ? home.view : null;
                const st = view ? view.contentItem.children[0] : null;
                if (!st || st.children.length < 8)
                    return;
                view.contentY = st.children[2].y - 12;
                win.shot("home-shelves");
            } else if (step === 38) {
                const home = win.screenItem.item;
                const st = home.view.contentItem.children[0];
                home.view.contentY = st.children[5].y - 12;
                win.shot("home-genres");
            } else if (step === 39) {
                const home = win.screenItem.item;
                const st = home.view.contentItem.children[0];
                backend.report("home children=" + st.children.length + " shelf y=" + st.children[2].y + " genres y=" + st.children[5].y + " gems y=" + st.children[6].y + " ch=" + home.view.contentHeight);
                home.view.contentY = st.children[6].y - 12;
                win.shot("home-gems");
                step = 39.5;
                return;
            } else if (step === 39.5) {
                const view = win.screenItem.item.view;
                view.contentY = Math.max(0, view.contentHeight - view.height);
                win.shot("recent");
                step = 40;
                return;
            } else if (step === 40) {
                win.go("Now");
            } else if (step === 41) {
                if (win.screenItem && win.screenItem.tab !== undefined)
                    win.screenItem.tab = 1;
            } else if (step === 42) {
                win.shot("now-queue");
            } else if (step === 43) {
                if (win.screenItem && win.screenItem.tab !== undefined)
                    win.screenItem.tab = 0;
                search.text = "daft punk";
                win.query = "daft punk";
                win.send("search", "daft punk");
                win.focusSearch();
            } else if (step === 44) {
                if (win.results.query !== "daft punk" || win.results.busy || !win.results.songs.length)
                    return;
                win.shot("search-suggest");
            } else if (step === 45) {
                win.suggestOpen = false;
                win.runSearch();
            } else if (step === 46) {
                if (misses++ > 20) {
                    Qt.quit();
                    return;
                }
                if (win.page !== "Search" || win.results.query !== "daft punk" || win.results.busy || !win.screenItem)
                    return;
                const page = win.screenItem;
                if (!page.view || page.view.contentHeight <= page.view.height + 100)
                    return;
                page.view.contentY = Math.max(0, page.view.contentHeight - page.view.height);
                backend.report("search ch=" + page.view.contentHeight + " h=" + page.view.height + " y=" + page.view.contentY);
            } else if (step === 47) {
                win.shot("search-sections");
            } else if (step === 48) {
                win.toast("Added to queue \u2014 " + (win.now ? win.now.title : "song"), "remove", Math.max(0, win.queue.length - 1));
                step = 48.25;
                return;
            } else if (step === 48.25) {
                win.shot("toast");
                prefs.reduce = true;
                backend.report("reduce short=" + win.shortMs + " page=" + win.pageMs + " slow=" + win.slowMs + " moving=" + win.moving + " hover=" + Theme.hoverMs + " pageTheme=" + Theme.pageMs);
                step = 48.5;
                return;
            } else if (step === 48.5) {
                win.notice = "";
                win.undoAction = "";
                win.undoData = null;
                backend.report("next before=" + win.playback.index + " " + (win.now ? win.now.title : "none"));
                win.send("next");
                win.go("Home");
                step = 48.75;
                return;
            } else if (step === 48.75) {
                backend.report("next after=" + win.playback.index + " " + (win.now ? win.now.title : "none"));
                win.go("Library");
                step = 48.9;
                return;
            } else if (step === 48.9) {
                backend.report("reduced page=" + win.page + " opacity=" + win.screenOpacity + " shift=" + win.screenShift);
                win.shot("reduced-motion");
                prefs.reduce = false;
                prefs.kind = 5;
                prefs.tint = "#EDF5FC";
                win.go("Home");
                step = 48.93;
                return;
            } else if (step === 48.93) {
                win.shot("light-home");
                win.go("Library");
                step = 48.95;
                return;
            } else if (step === 48.95) {
                win.shot("light-library");
                win.go("Settings");
                step = 48.97;
                return;
            } else if (step === 48.97) {
                win.shot("light-settings");
                prefs.tint = savedTint;
                backend.report("queue before clear=" + win.queue.length + " now=" + (win.now ? win.now.title : "none"));
                win.clearQueue();
                step = 48.98;
                return;
            } else if (step === 48.98) {
                backend.report("queue after clear=" + win.queue.length + " now=" + (win.now ? win.now.title : "none") + " notice=" + win.notice);
                win.undo();
                step = 48.99;
                return;
            } else if (step === 48.99) {
                backend.report("queue after undo=" + win.queue.length + " now=" + (win.now ? win.now.title : "none") + " index=" + win.playback.index + " status=" + win.playback.status);
                Qt.quit();
                return;
            }
            console.log(step, win.page, win.playback.status, win.playback.position, win.results.songs.length, win.recommendations.length, win.lyrics.lines?.length, win.playback.error, win.energy);
            step++;
        }
    }
}
