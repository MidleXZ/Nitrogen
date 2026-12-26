import QtQuick

// Isolated review driver. Each request uses the actual catalog and preview library.
Item {
    id: review
    function args(key) {
        return Qt.application.arguments.find(a => a.startsWith("--" + key + "=")).split("=")[1].split(",")
    }
    readonly property var pages: args("review")
    readonly property var sizes: args("sizes")
    property int step: 0
    property int waits: 0
    property bool ready: false
    property bool started: false
    readonly property string scene: pages[Math.floor(step / sizes.length)] || ""
    readonly property string size: sizes[step % sizes.length]
    property var testSong: null
    Component.onCompleted: {
        prefs.reduce = false
        prefs.animateBackground = true
        prefs.kind = 5
        prefs.tint = Theme.blue
        prefs.volumeStep = 0.05
        prefs.seekStep = 5
        prefs.libView = "grid"
        prefs.libFilter = "all"
        if (pages.includes("Search") || pages.includes("Suggest") || pages.includes("Seed")) {
            search.text = "Daft Punk"
            win.query = search.text
            win.send("search", win.query)
        }
    }
    property var probe: null
    property string releaseKey
    property int beforeCount
    property int probeStep: 0
    function checkAlbum() {
        const release = win.library.albums.find(a => a.key === releaseKey)
        if (waits % 10 === 0) backend.report("step=" + probeStep + " count=" + win.screenItem?.view?.count + " saved=" + release?.songs.length + " pending=" + win.pending.length)
        if (probeStep === 0) {
            const choice = win.library.albums.find(a => a.all.length > a.songs.length && a.songs.length)
            if (!choice) return
            probe = choice.all.find(s => !win.albed(s) && s.artist === choice.songs[0].artist)
            if (!probe) return
            releaseKey = choice.key
            beforeCount = choice.songs.length
            win.openAlbum(choice, null)
            backend.report("Testing " + choice.name + " / " + probe.title + ", initial saved=" + beforeCount)
        } else if (probeStep === 1) {
            if (win.expanded || win.screenItem.view.count !== beforeCount) return
            win.toggleAlb(probe, null)
        } else if (probeStep === 2) {
            if (!release || release.songs.length !== beforeCount + 1 || !win.has(release.songs, probe.id)) return
            if (win.screenItem.view.count !== beforeCount + 1) return
            win.shot("alb-added")
            win.screenItem.toggleSongs()
        } else if (probeStep === 3) {
            if (!win.expanded || win.screenItem.view.count !== release.all.length ||
                win.screenItem.items.some((s,i) => s.id !== release.all[i].id)) return
            backend.report("Show all songs: " + release.all.length + " in provider order")
            win.shot("alb-expanded")
            win.screenItem.toggleSongs()
        } else if (probeStep === 4) {
            if (win.expanded || win.screenItem.view.count !== beforeCount + 1) return
            win.toggleAlb(probe, null)
        } else {
            if (win.albed(probe) || win.screenItem.view.count !== beforeCount) return
            backend.report("PASS Alb, verified merge, saved view, Show all songs, Show saved only and removal")
            Qt.quit()
        }
        probeStep++
    }
    function route() {
        win.width = Number(size.split("x")[0])
        win.height = Number(size.split("x")[1])
        const album = win.library.albums.find(a => a.all.length > 1)
        const p = scene
        prefs.reduce = p === "Reduced" || p === "SettingsReduced"
        const nowScenes = ["Now", "Gap", "Manual", "Focus", "Quiet"]
        const mockScenes = ["MockNow", "MockGap", "MockManual", "MockFocus", "MockQuiet"]
        if (mockScenes.includes(p)) {
            win.go("Now")
            win.focusMode = p === "MockFocus" || p === "MockQuiet"
        } else if (nowScenes.includes(p)) {
            if (!review.started) {
                if (!win.library.likes.length) return false
                review.started = true
                review.testSong = win.library.likes[0]
                win.send("volume", 0.04)
                win.send("play", review.testSong)
            }
            win.go("Now")
            win.focusMode = p === "Focus" || p === "Quiet"
        } else if (p === "FilterSongs" || p === "FilterArtists" || p === "FilterAlbums") {
            search.text = "Daft Punk"
            win.query = search.text
            win.send("search", win.query)
            win.go("Search")
        } else if (p === "SearchError" || p === "SearchBusy" || p === "SearchEmpty") {
            search.text = p === "SearchEmpty" ? "qzxvbnm plokij" : "Daft Punk"
            win.query = search.text
            win.go("Search")
        } else if (p === "Recents") {
            if (!win.recentSearches.length)
                win.recentSearches = ["Daft Punk", "Discovery", "Get Lucky"]
            search.text = ""
            win.query = ""
            win.go("Home")
            Qt.callLater(() => win.focusSearch())
        } else if (p === "Album" || p === "All" || p === "Sticky") {
            if (!album) return false
            win.openAlbum(album, null)
            win.expanded = p !== "Album"
        } else if (p === "Playlist") win.openPlaylist(0)
        else if (p === "List" || p === "Liked" || p === "Library") {
            prefs.libView = p === "List" ? "list" : "grid"
            prefs.libFilter = p === "Liked" ? "liked" : "all"
            win.go("Library")
        } else if (p === "Next") {
            win.focusMode = false
            win.wake()
            win.go("Now")
            win.screenItem.tab = 1
        } else if (p === "Suggest") win.focusSearch()
        else if (p === "Bottom" || p === "Light") {
            if (p === "Light") prefs.tint = Theme.swatches[Theme.swatches.length - 1]
            win.go("Settings")
        } else if (p === "Settings" || p === "SettingsBackground" || p === "SettingsMotion" || p === "SettingsPlayback" || p === "SettingsGalleryBottom" || p === "SettingsReduced") {
            if (p === "SettingsBackground" || p === "SettingsGalleryBottom") prefs.tint = Theme.blue
            win.go("Settings")
            const tab = p === "SettingsBackground" || p === "SettingsGalleryBottom" ? 1 : p === "SettingsMotion" || p === "SettingsReduced" ? 2 : p === "SettingsPlayback" ? 3 : 0
            Qt.callLater(() => { if (win.page === "Settings" && win.screenItem) win.screenItem.tab = tab; })
        } else if (p === "Genres" || p === "Recent" || p === "Shelves" || p === "Reduced" || p === "AlbDrop" || p === "HeartBurst" || p === "HoverLight") win.go("Home")
        else if (p === "Artist") win.artistPage("Daft Punk", "Daft Punk")
        else if (win.names.includes(p)) {
            prefs.kind = win.names.indexOf(p)
            win.go("Settings")
            Qt.callLater(() => { if (win.page === "Settings" && win.screenItem) win.screenItem.tab = 0; })
        } else win.go(p)
        return true
    }
    Item {
        id: reviewDemo
        parent: win.contentItem
        anchors.fill: parent
        z: 800
        visible: review.scene === "HoverLight" || review.scene === "HeartBurst"
        Rectangle {
            visible: review.scene === "HoverLight"
            anchors.centerIn: parent
            width: 520
            height: 96
            radius: Theme.rButton
            color: Theme.inset
            border.width: 1
            border.color: Theme.edge
            HoverLight {
                anchors.fill: parent
                corner: Theme.rButton
                pointer: Qt.vector2d(0.36, 0.5)
            }
        }
        Item {
            anchors.centerIn: parent
            width: 1
            height: 1
            DotBurst { id: burstDemo }
        }
    }
    property alias burst: burstDemo
    Timer {
        interval: 300
        repeat: true
        running: true
        onTriggered: {
            if (!review.scene) { Qt.quit(); return }
            if (++review.waits > 70) {
                backend.report("FAIL timeout " + review.scene)
                Qt.quit()
                return
            }
            if (review.scene === "VerifyAlb") { review.checkAlbum(); return }
            if (!review.ready) {
                if (!review.route()) return
                review.ready = true
                review.waits = 0
                return
            }
            if (review.waits < 2 || win.screenOpacity < 0.999) return
            const p = review.scene
            const page = win.screenItem
            if (p === "Home" && review.waits < 6) return
            if (p === "Home" && !win.recommendations.length && win.feed.busy && review.waits < 12) return
            const constLines = (p === "MockNow" || p === "MockGap" || p === "MockManual" || p === "MockFocus" || p === "MockQuiet") ? [
                { time: 1000, text: "Like the legend of the phoenix, huh" },
                { time: 8000, text: "Our ends were beginnings" },
                { time: 15000, text: "What keeps the planet spinning? Ah" },
                { time: 22000, text: "The force from the beginning" },
                { time: 28000, text: "Look" },
                { time: 34000, text: "We've come too far" },
                { time: 42000, text: "To give up who we are" },
                { time: 50000, text: "So let's raise the bar" },
                { time: 55000, text: "And our cups to the stars" },
                { time: 62000, text: "She's all night 'til the sun" },
                { time: 68000, text: "I'm up all night to get some" },
                { time: 74000, text: "She's up all night for good fun" }
            ] : null
            if (constLines) {
                if (review.waits === 2) {
                    const song = win.library.likes[0]
                    win.playback = {
                        song: song,
                        status: "Playing",
                        position: p === "MockGap" ? 1200 : 54500,
                        duration: song.duration || 370000,
                        line: p === "MockGap" ? -1 : 6,
                        volume: 0.04,
                        index: 0,
                        spectrum: Array.from({ length: 32 }, (_, i) => 0.25 + 0.2 * Math.sin(i * 0.4))
                    }
                    win.lyrics = { lines: constLines, message: "" }
                    if (!win.queue.length)
                        win.queue = [song]
                }
                if (review.waits < 5) return
                if (p === "MockManual" && win.screenItem?.lyricView && !win.screenItem.lyricView.manual) {
                    win.screenItem.lyricView.manual = true
                    return
                }
                if (p === "MockFocus" && win.quiet) {
                    win.wake()
                    return
                }
                if (p === "MockQuiet" && !win.quiet && review.waits < 30)
                    return
            }
            const nowScene = p === "Now" || p === "Gap" || p === "Manual" || p === "Focus" || p === "Quiet"
            if (nowScene) {
                if (p !== "Manual" && win.screenItem?.lyricView?.manual) {
                    win.screenItem.lyricView.manual = false
                    win.screenItem.lyricView.followLine()
                    return
                }
                const playing = win.playback.status === "Playing"
                if (win.playback.status === "Failed" && review.waits < 90) {
                    if (review.waits % 10 === 0) {
                        backend.report("Now retry " + review.waits + " " + (win.playback.error || ""))
                        win.send("play", review.testSong)
                    }
                    return
                }
                if ((!playing || !win.lyrics.lines?.length) && review.waits < 30)
                    return
                const seekTarget = p === "Gap" ? -1 : 54
                if (seekTarget >= 0 && playing && win.lyrics.lines?.length && win.playback.position < seekTarget) {
                    if (win.playback.position < seekTarget - 4 && review.waits > 1)
                        win.send("seek", seekTarget)
                    return
                }
                if (p === "Manual" && win.screenItem.lyricView && !win.screenItem.lyricView.manual && win.playback.position >= 54) {
                    win.screenItem.lyricView.manual = true
                    return
                }
                if (p === "Focus" && win.quiet) {
                    win.wake()
                    return
                }
                if (p === "Quiet" && !win.quiet && review.waits < 40)
                    return
                if (review.waits < 4)
                    return
            }
            if (p.indexOf("Filter") === 0) {
                if (!win.results.songs?.length && review.waits < 30) return
                const f = p === "FilterSongs" ? 1 : p === "FilterArtists" ? 2 : 3
                if (win.screenItem && win.screenItem.filter !== f && win.results.songs?.length) {
                    win.screenItem.filter = f
                    return
                }
                if (review.waits < 5) return
            }
            if (p === "SearchEmpty") {
                if (review.waits === 2)
                    win.results = { query: win.query, busy: false, failed: false, songs: [] }
                if (review.waits < 4) return
            }
            if (p === "SearchError" || p === "SearchBusy") {
                if (review.waits === 2)
                    win.results = { query: win.query, busy: p === "SearchBusy", failed: p === "SearchError", songs: [] }
                if (review.waits < 4) return
            }
            if (p === "Recents" && review.waits < 4) return
            if (p === "Seed") {
                // Fill the preview profile with real catalog tracks so dense layouts can be judged.
                const found = win.recommendations.concat(win.gems, win.results.songs || []).filter(s => !!s.cover)
                if (found.length < 24 && review.waits < 50) return
                if (review.waits < 60) {
                    review.waits = 60
                    found.slice(0, 14).forEach(s => { if (!win.liked(s)) win.send("like", s) })
                    found.slice(4, 11).forEach(s => { if (!win.albed(s)) win.send("alb", s) })
                    if (win.library.lists.length < 3) {
                        win.send("create", { name: "Late drive", index: -1, song: found[2] })
                        win.send("create", { name: "Slow Sunday", index: -1, song: found[12] })
                    }
                    return
                }
                if (review.waits === 61) {
                    found.slice(5, 12).forEach(s => win.send("add", { index: 1, song: s }))
                    found.slice(13, 15).forEach(s => win.send("add", { index: 2, song: s }))
                }
                if (review.waits < 66) return
            }
            if (p === "HeartBurst") {
                if (review.waits === 2) {
                    review.burst.fire();
                    return;
                }
                if (review.waits === 3)
                    backend.report("HeartBurst progress=" + review.burst.progress.toFixed(2));
            }
            if (p === "AlbDrop") {
                if (review.waits === 2) {
                    const song = win.library.likes[0] || win.library.albums[0]?.songs[0];
                    win.dropAlb(song, win.screenItem);
                    return;
                }
                if (review.waits === 3)
                    backend.report("AlbDrop remaining=" + (win.albDropSong ? win.albDropSong.title : "done"));
            }
            if (p === "Search" && !win.results.songs.length && review.waits < 20) return
            if (p === "Artist" && !win.artist.songs?.length && review.waits < 20) return
            if (review.waits === 2) {
                if (p === "Bottom" || p === "Sticky" || p === "Recent" || p === "SettingsGalleryBottom") {
                    const v = (page.item || page).view
                    v.contentY = v.originY + Math.max(0, v.contentHeight - v.height)
                    return
                }
                if (p === "Genres" || p === "Shelves") {
                    page.item.view.contentY = p === "Genres" ? page.item.genreOffset : page.item.shelfOffset
                    return
                }
            }
            backend.report(p + " " + win.width + "x" + win.height + " " + (win.album?.name || "") + " rows=" + (page.items?.length ?? ""))
            if (nowScene)
                backend.report(p + " status=" + win.playback.status + " pos=" + win.playback.position.toFixed(1) + " line=" + win.screenItem.lyricView.current + " quiet=" + win.quiet + " error=" + (win.playback.error || ""))
            win.shot(p + "-" + review.size)
            review.ready = false
            review.waits = 0
            review.step++
        }
    }
}
