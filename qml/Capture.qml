import QtQuick

Item {
    property int frameNumber: 0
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
        running: true
        repeat: true
        interval: 900
        property real step: 0
        property int retries: 0
        onTriggered: {
            if (step > 0 && (win.screenOpacity < 0.999 || Math.abs(win.screenShift) > 0.01))
                return;
            if (step === 0) {
                prefs.kind = 5;
                prefs.reduce = false;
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
                win.shot("home");
                win.go("Library");
                frames.start();
            } else if (step === 3) {
                win.shot("library");
                if (win.library.albums.length)
                    win.openAlbum(win.library.albums.find(a => a.all.length) || win.library.albums[0], null);
            } else if (step === 4) {
                win.shot("album");
                if (win.album?.all.length) {
                    win.expanded = true;
                    step = 3.5;
                    return;
                }
                win.go("Liked Songs");
            } else if (step === 3.5) {
                win.shot("tracklist");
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
                backend.report("settings y=" + (win.screenItem ? win.screenItem.contentY : "?") + " ch=" + (win.screenItem ? win.screenItem.contentHeight : "?") + " spectrum0=" + JSON.stringify((win.playback.spectrum || []).slice(0, 6)));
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
                win.width = 1000;
                win.height = 700;
            } else if (step === 27) {
                win.shot("minimum");
                win.go("Settings");
            } else if (step === 28) {
                win.shot("minimum-settings");
                win.go("Lyrics");
            } else if (step === 29) {
                win.shot("lyrics-late");
                win.send("toggle");
                win.go("Library");
            } else if (step === 30) {
                win.shot("library-late");
                win.edit("create");
            } else if (step === 31) {
                win.shot("dialog");
                dialog.close();
                win.go("Home");
                win.width = 3840;
                win.height = 2160;
            } else {
                win.shot("large");
                Qt.quit();
            }
            console.log(step, win.page, win.playback.status, win.playback.position, win.results.songs.length, win.recommendations.length, win.lyrics.lines?.length, win.playback.error, win.energy);
            step++;
        }
    }
}
