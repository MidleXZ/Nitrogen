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
    function heart() { return find(win.screenItem, i => [2, 6].includes(i.mode) && i.phase !== undefined && i.visible) }
    function find(item, test) {
        if (!item) return null
        if (test(item)) return item
        for (const child of item.children || []) {
            const hit = find(child, test)
            if (hit) return hit
        }
        return null
    }
    // Moves each settings slider one step through its own signal, then reads back what the app stored.
    property var moves: []
    function moveSliders() {
        moves = []
        find(win.screenItem, i => {
            if (i.reading !== undefined && i.stepSize !== undefined && i.visible) moves.push({ bar: i, before: i.reading })
            return false
        })
        for (const m of moves) {
            m.wanted = m.before + (m.before + m.bar.stepSize > m.bar.to + 0.0001 ? -1 : 1) * m.bar.stepSize
            m.bar.value = m.wanted
            m.bar.moved()
        }
    }
    function checkSliders() {
        const good = moves.length > 0 && moves.every(m => Math.abs(m.bar.reading - m.wanted) < 0.006)
        for (const m of moves) {
            m.bar.value = m.before
            m.bar.moved()
        }
        backend.report((good ? "PASS " : "FAIL ") + scene + " moved " + moves.length + " sliders" + (win.now ? " with a song loaded" : ""))
    }
    function firstRun() {
        win.held = true
        win.library = { likes: [], albums: [], lists: [], recent: [] }
        win.feed = { busy: false, failed: scene === "FirstOffline", picks: [], gems: [] }
    }
    function route() {
        win.width = Number(size.split("x")[0])
        win.height = Number(size.split("x")[1])
        const album = win.library.albums.find(a => a.all.length > 1)
        const p = scene
        win.held = false
        prefs.reduce = p === "Reduced" || p === "SettingsReduced"
        const nowScenes = ["Now", "Gap", "Manual", "Focus", "Quiet"]
        const mockScenes = ["PaceNow", "MockMini", "MockNow", "MockGap", "MockManual", "MockFocus", "MockQuiet"]
        if (mockScenes.includes(p)) {
            win.go("Now")
            win.focusMode = p === "MockFocus" || p === "MockQuiet"
        } else if (p === "PaceVisual") {
            mock()
            prefs.visual = 3
            win.go("Visual")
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
        } else if (p === "FirstHome" || p === "FirstOffline" || p === "FirstLibrary") {
            firstRun()
            prefs.libView = "grid"
            prefs.libFilter = "all"
            win.go(p === "FirstLibrary" ? "Library" : "Home")
        } else if (p.startsWith("Load") || p.startsWith("PaceLoad")) {
            firstRun()
            const from = Qt.application.arguments.find(a => a.startsWith("--covers="))?.slice(9) || "http://127.0.0.1:9"
            const song = i => ({ id: "load" + i, title: "Song " + i, artist: "Artist " + i % 5, album: "Album " + i, duration: 200000, sources: [], cover: from + "/" + p + size + i + ".png" })
            const some = (at, n) => Array.from({ length: n }, (_, i) => song(at + i))
            win.library = { likes: some(0, 6), recent: [], albums: some(10, 6).map(s => ({ key: s.id, name: s.album, songs: [s], all: [s] })),
                lists: [0, 1, 2].map(i => ({ key: "l" + i, name: "Playlist " + i, songs: some(20 + i * 4, 4 - i), all: [] })) }
            win.feed = { busy: true, failed: false, picks: [], gems: [] }
            prefs.libView = p === "LoadList" ? "list" : "grid"
            prefs.libFilter = "all"
            if (p === "LoadArtist") { win.artistQuery = win.artistName = "Bonobo"; win.artist = {}; win.go("Artist") }
            else if (p === "LoadAlbum") { win.albumKey = ""; win.selectedSong = "none"; win.foundAlbum = null; win.go("Album") }
            else if (p === "LoadPlaylist") win.openPlaylist(0)
            else win.go(p.includes("Home") ? "Home" : "Library")
        } else if (p === "EmptyPlaylist") {
            firstRun()
            win.library = { likes: [], albums: [], lists: [{ name: "Late drive", tracks: [], songs: [] }], recent: [] }
            win.openPlaylist(0)
        } else if (p === "Playlist") win.openPlaylist(0)
        else if (p === "List" || p === "Liked" || p === "Library" || p === "FlightAlbum" || p === "FlightNow" || p === "PageTurn") {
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
        } else if (p === "Settings" || p === "SettingsBackground" || p === "SettingsMotion" || p === "SettingsPlayback" || p === "SettingsGalleryBottom" || p === "SettingsReduced" || p === "Picker") {
            if (p === "SettingsBackground" || p === "SettingsGalleryBottom") prefs.tint = Theme.blue
            win.go("Settings")
            const tab = p === "SettingsBackground" || p === "SettingsGalleryBottom" ? 1 : p === "SettingsMotion" || p === "SettingsReduced" ? 2 : p === "SettingsPlayback" ? 3 : 0
            Qt.callLater(() => { if (win.page === "Settings" && win.screenItem) win.screenItem.tab = tab; })
        } else if (p === "Genres" || p === "Recent" || p === "Shelves" || p === "Reduced" || p === "AlbDrop" || p === "HeartBurst" || p === "HoverLight" || p === "Dissolve" || p === "PaceHome" || p === "Dialog") win.go("Home")
        else if (p.startsWith("Transfer") || p.startsWith("Wifi")) {
            prefs.libFilter = "all"
            win.go("Library")
        }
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
        visible: ["HoverLight", "HeartBurst", "Dissolve"].includes(review.scene)
        // A cover coming out of its placeholder, held at four moments.
        Row {
            visible: review.scene === "Dissolve"
            anchors.centerIn: parent
            spacing: Theme.s4
            Repeater {
                model: [0, 0.3, 0.55, 0.8]
                CollectionArt {
                    required property real modelData
                    likes: true
                    width: 220
                    height: width
                    Skeleton { anchors.fill: parent; rounding: 0; shape: Skeleton.Record; base: Theme.night; reveal: parent.modelData }
                }
            }
        }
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
    // Every scene at once, at the density of a full window.
    Rectangle {
        parent: win.contentItem
        anchors.fill: parent
        z: 801
        visible: review.scene.startsWith("Wall")
        color: "black"
        Grid {
            columns: 3
            Repeater {
                model: review.scene === "WallB" ? 6 : 9
                Field { required property int index; width: win.width / 3; height: win.height / 3; kind: index + (review.scene === "WallB" ? 9 : 0); animated: false; phase: 40; pitch: 3; light: 1; tint: review.scene === "WallIce" ? "#EDF5FC" : Theme.blue }
            }
        }
    }
    property alias burst: burstDemo
    // Holds one playing song, so a scene looks the same each time.
    function mock(position = 51, extra = {}) {
        win.held = true
        const song = win.library.likes.find(s => s.title.includes("Lucky")) || win.library.likes[0]
        win.queue = win.library.likes.slice(0, 14)
        win.lyrics = { message: "", lines: [[1, "Like the legend of the phoenix, huh"], [8, "Our ends were beginnings"], [15, "What keeps the planet spinning? Ah"], [22, "The force from the beginning"], [42, "To give up who we are"], [50, "So let's raise the bar and our cups"], [55, "And our cups to the stars"], [62, "She's all night 'til the sun"]].map(l => ({ time: l[0], text: l[1] })) }
        win.now = song
        win.position = position
        win.spectrum = Array.from({ length: 32 }, (_, i) => Math.max(0.05, 0.62 * Math.exp(-i / 14) + 0.16 * Math.sin(i * 1.3)))
        win.playback = Object.assign({ status: "Playing", duration: 370, line: 5, volume: 0.6, index: 0, repeat: "Off" }, extra)
    }
    function settings(tab) { win.go("Settings"); Qt.callLater(() => win.screenItem.tab = tab) }
    function bigList() { return win.library.lists.findIndex(l => l.songs.length > 8 && !l.rule) }
    // Scenes made of steps: [what to do, what must be true afterwards or null, name of the picture or "", ticks to wait].
    readonly property var missing: ({ id: "zqxv nobody\u001fqqzz no such song", title: "Qqzz No Such Song", artist: "Zqxv Nobody", album: "", cover: "", duration: 200000, isrc: null, sources: [] })
    // Stops time, playback and the feed, so two builds can be compared pixel by pixel.
    function freeze() {
        prefs.reduce = true
        prefs.seasons = false
        prefs.sceneMode = 0
        mock()
        const own = win.library, likes = own.likes.filter(s => !!s.cover)
        const twin = (s, i) => Object.assign({}, s, { id: "still" + i, title: s.title + " II", why: "Because you like " + s.artist })
        win.library = Object.assign({}, own, { recent: likes.slice(0, 14), pins: ["liked", "alb:" + own.albums[0].key, "list:" + own.lists[0].key] })
        win.feed = { busy: false, failed: false, picks: likes.map(twin), gems: likes.slice(4, 10).map((s, i) => twin(s, i + 100)) }
    }
    function card() { return find(win.screenItem, i => i.tools && i.visible) }
    readonly property var tours: ({
        Still: [[() => { freeze(); win.go("Home") }, null, "still-0", 7]].concat([560, 1120, 1680, 2240, 2800, 99999].map(y => [() => {
            const v = win.screenItem.item.view
            v.contentY = Math.min(y, v.contentHeight - v.height)
        }, null, "still-" + y, 4]), [
            [() => { win.screenItem.item.view.contentY = win.screenItem.item.shelfOffset }, null, "", 4],
            [() => card().forceActiveFocus(), () => card().hot, "still-hot", 3]
        ]),
        StillPages: [
            [() => { freeze(); prefs.libView = "grid"; win.go("Library") }, null, "still-library", 5],
            [() => prefs.libView = "list", null, "still-list", 4],
            [() => { prefs.libView = "grid"; win.go("Liked Songs") }, null, "still-liked", 4],
            [() => win.openAlbum(win.library.albums.find(a => a.all.length > 1), null), null, "still-album", 4],
            [() => win.openPlaylist(0), null, "still-playlist", 4],
            [() => { win.go("Now"); win.screenItem.tab = 0 }, null, "still-now", 5],
            [() => win.screenItem.tab = 1, null, "still-queue", 4],
            [() => { win.go("Library"); win.showSongMenu(win.now, 300, 300) }, () => win.popped, "still-song-menu", 3],
            [() => { win.openPop.close(); listMenu.get().openFor({ kind: "playlist", index: 0, title: win.library.lists[0].name, data: win.library.lists[0] }, transport) }, () => win.popped, "still-list-menu", 3],
            [() => { win.openPop.close(); playerMenu.get().under(transport) }, () => win.popped, "still-player-menu", 3],
            [() => { win.openPop.close(); win.edit("create") }, () => win.sheeted, "still-create", 3],
            [() => { dialog.close(); win.options(win.library.likes.slice(0, 1)) }, () => win.sheeted, "still-add", 3],
            [() => { dialog.close(); win.chooseCover(0) }, () => win.sheeted, "still-cover", 4],
            [() => { coverSheet.close(); win.transferDialog.get().open() }, () => win.sheeted, "still-transfer", 3],
            [() => { win.transferDialog.close(); win.toast("Added to queue", "remove", 0) }, null, "still-toast", 3]
        ],
        StillMore: [0, 1, 2, 3, 4, 5, 6].map(t => [() => { if (!t) freeze(); settings(t) }, null, "still-set-" + t, 5]).concat([
            [() => { win.miniOpen = true }, null, "", 5],
            [() => backend.grab(mini, "still-mini"), null, "", 2],
            [() => { mini.width = 460; mini.height = 560 }, null, "", 3],
            [() => backend.grab(mini, "still-mini-tall"), null, "", 2],
            [() => { mini.height = 112; win.miniOpen = false; win.go("Visual") }, null, "still-visual", 4],
            [() => { win.go("Home"); saver.on = true }, null, "", 1]
        ]),
        Listen: [
            [() => { prefs.record = false; prefs.words = true; mock(52.2); win.openNow(null, 0) }, null, "words", 6],
            [() => prefs.record = true, null, "record", 6],
            [() => win.screenItem.tab = 2, null, "bookmarks-empty", 4],
            [() => { win.library = Object.assign({}, win.library, { marks: [{ song: win.now, at: 48 }, { song: win.now, at: 201 }, { song: win.library.likes[3], at: 77 }] }); mock(52, { section: { from: 95, to: 160 }, sleep: { left: 1500 } }) }, null, "bookmarks", 4],
            [() => playerMenu.get().under(transport), () => playerMenu.opened && win.popped, "player-menu", 3],
            [() => playerMenu.close(), () => !win.openPop, "", 2],
            [() => { win.go("Home"); songMenu.get().openAt(win.now, 300, 300) }, () => win.popped, "song-menu", 3],
            [() => songMenu.close(), () => !win.popped, "", 3]
        ],
        Discover: [
            [() => { win.go("Recap"); Qt.callLater(() => win.screenItem.span = 2) }, () => win.recap?.plays > 0, "recap", 6],
            [() => win.screenItem.view.contentY = 420, null, "recap-more", 3],
            [() => win.go("Map"), () => win.screenItem.ready, "map", 50],
            [() => win.screenItem.hot = 0, null, "map-hot", 3]
        ],
        Online: [
            [() => { settings(1); prefs.sceneMode = 2; weather.kind = -1; weather.find("Oslo") }, () => prefs.city.startsWith("Oslo") && weather.kind >= 0 && win.sceneKind === weather.kind, "set-oslo", 20],
            [() => { prefs.sceneMode = 0; prefs.city = prefs.spot = ""; win.send("volume", 0.03); win.send("mix", { kind: "daily", name: "Daily mix", day: 20000 }) }, () => win.queue.length > 20 && win.playback.status === "Playing", "", 60],
            [() => win.radio(win.library.likes[0]), () => win.queue.length > 10 && win.queue[0].id === win.library.likes[0].id, "", 50],
            [() => { review.probe = win.library.likes.length; win.send("backup", "captures/backup.json"); win.send("like", win.library.likes[0]) }, () => win.library.likes.length === review.probe - 1, "", 5],
            [() => win.send("restore", "captures/backup.json"), () => win.library.likes.length === review.probe, "restored", 5]
        ],
        // Features outside the window. A script answers each READY line the way Windows would.
        Desk: [
            [() => { win.extras = true; prefs.tray = prefs.trayClose = prefs.shortcuts = true; win.send("volume", 0.03); win.send("queue", win.library.likes.slice(0, 3)) }, () => tray.item?.available && !desktop.taken.length && win.playback.status === "Playing", "", 45],
            [() => { review.probe = win.playback.volume; backend.report("READY hotkey") }, () => win.playback.volume > review.probe, "", 12],
            [() => backend.report("READY taskbar"), () => win.playback.status === "Paused", "", 12],
            [() => backend.report("READY media"), () => win.playback.status === "Playing", "", 24],
            [() => win.close(), () => !win.visible && win.playback.status === "Playing", "", 6],
            [() => win.bringMain(), () => win.visible, "", 5],
            [() => win.leave(), () => false, "", 20]
        ],
        // A song nobody carries is skipped, unless the listener chose it.
        Missing: [
            [() => { win.send("volume", 0.03); win.send("queue", [review.missing, win.library.likes[0]]) }, () => win.now.id === win.library.likes[0].id && win.playback.status === "Playing", "", 50],
            [() => win.send("play", review.missing), () => win.now.title === review.missing.title && win.playback.status === "Failed", "missing", 40]
        ],
        // Real songs through the real player, quietly.
        Sound: [
            [() => { win.send("volume", 0.03); prefs.crossfade = 6; win.send("queue", win.library.likes.slice(0, 4)) }, () => win.playback.status === "Playing" && win.position > 1, "sound-play", 45],
            [() => {}, () => win.spectrum.some(v => v > 0.02), "", 2],
            [() => { review.probe = [win.now.id]; win.send("seek", win.playback.duration - 9) }, () => win.now.id !== review.probe[0] && win.playback.status === "Playing", "sound-next", 45],
            [() => win.send("section", { from: 20, to: 23 }), () => win.playback.section?.to === 23, "", 2],
            [() => win.send("seek", 21), () => win.position < 23.6 && win.position > 19, "", 24],
            [() => { win.send("section", {}); win.send("toggle") }, () => win.playback.status === "Paused", "", 5],
            [() => win.send("toggle"), () => win.playback.status === "Playing", "", 6]
        ],
        // The song has to move at the chosen speed, and the next one at its own.
        Tune: [
            [() => { prefs.linked = prefs.keepTune = true; prefs.rate = 1; win.send("volume", 0.03); win.send("queue", win.library.likes.slice(0, 4)) }, () => win.playback.status === "Playing" && win.position > 1, "", 45],
            [() => { prefs.rate = 0.8; find(transport, i => i.glyph === "gauge").clicked() }, () => tuneMenu.opened && Math.abs(win.look.pitch + 3.9) < 0.05, "tune-slow", 3],
            [() => find(tuneMenu.item.contentItem, i => i.hint === "Raise speed").clicked(), () => Math.abs(prefs.rate - 0.85) < 0.001, "", 2],
            [() => find(tuneMenu.item.contentItem, i => i.hint === "Reset pitch").clicked(), () => prefs.rate === 1, "", 2],
            [() => { prefs.linked = false; prefs.pitch = 2; prefs.reverb = 0.6; prefs.rate = 2; review.probe = [win.position, Date.now()] }, () => { const speed = (win.position - review.probe[0]) / (Date.now() - review.probe[1]) * 1000; backend.report("speed " + speed.toFixed(2)); return Math.abs(speed - 2) < 0.15 }, "tune-fast", 9],
            [() => { tuneMenu.close(); prefs.keepTune = false; win.send("next") }, () => prefs.rate === 1 && !prefs.reverb && win.look.pitch === 0 && win.playback.status === "Playing", "tune-back", 45]
        ],
        // A song keeps its own sound, practice gets faster and files of this computer play like any other song.
        OwnFiles: [
            [() => { win.transferDialog.get().open(); win.transferDialog.item.add(["file:///" + args("music")[0].replace(/\\/g, "/")]) }, () => win.transfer?.done?.[0]?.count === 5 && win.transferDialog.item.finished, "own-done", 12],
            [() => { review.probe = win.library.lists.findIndex(l => l.name === "My files"); win.transferDialog.close(); win.openPlaylist(review.probe) }, () => win.screenItem.items.length === 5, "own-list", 6],
            [() => { prefs.keepTune = true; prefs.rate = 1; win.send("volume", 0.02); win.send("queue", win.playlist.songs) }, () => win.playback.status === "Playing" && win.position > 1 && win.now.title === win.playlist.songs[0].title, "own-play", 10],
            [() => { win.rememberTune(true); win.shape({ rate: 1.5 }) }, () => win.look.rate === 1.5 && prefs.rate === 1, "", 5],
            [() => win.send("next"), () => win.look.rate === 1 && !win.ownTune, "", 6],
            [() => win.send("previous"), () => win.look.rate === 1.5 && !!win.ownTune, "", 8],
            [() => { win.rememberTune(false); win.send("section", { from: 5, to: 6, practice: true }); win.send("seek", 5) }, () => win.playback.section?.pace > 0.6 && win.playback.section.pace < 1, "", 18],
            [() => { win.send("section"); prefs.even = prefs.dj = true; win.sing(); review.probe = win.now.id; win.send("seek", 48) }, () => win.now.id !== review.probe && win.playback.status === "Playing", "", 40],
            [() => { win.sing(); prefs.even = prefs.dj = false }, () => !win.karaoke && win.playback.status === "Playing", "", 3]
        ],
        Extras: [
            [() => { mock(52.2); prefs.linked = true; prefs.looks = "[]"; prefs.rate = 1; prefs.pitch = prefs.reverb = 0; prefs.vinyl = false; win.go("Home"); find(transport, i => i.glyph === "gauge").clicked() }, () => tuneMenu.item.chosen.name === "Normal", "tune-normal", 3],
            [() => tuneMenu.item.use(tuneMenu.item.looks[1]), () => win.look.reverb === 0.55 && prefs.linked && tuneMenu.item.chosen?.name === "Slowed + reverb" && win.shaped, "tune-slowed", 3],
            [() => { win.shape({ rate: 0.7, vinyl: true }); tuneMenu.item.naming = true }, () => !tuneMenu.item.chosen, "tune-name", 3],
            [() => { tuneMenu.item.keep("Rainy"); win.rememberTune(true) }, () => tuneMenu.item.chosen?.name === "Rainy" && !!win.ownTune, "tune-own", 3],
            [() => { win.rememberTune(false); tuneMenu.item.use(tuneMenu.item.looks[0]); prefs.looks = "[]"; tuneMenu.close() }, () => !win.shaped, "", 3],
            [() => win.sing(), () => win.karaoke && win.page === "Now", "karaoke", 6],
            [() => { win.sing(); mock(52, { section: { from: 95, to: 160, pace: 0.65 } }); playerMenu.get().under(transport) }, () => playerMenu.opened, "practice", 3],
            [() => { playerMenu.close(); shareSheet.get().lyric(5) }, () => shareSheet.item.verse[shareSheet.item.line].includes("raise the bar"), "share-lyric", 8],
            [() => { review.probe = null; shareSheet.item.take(shot => review.probe = shot.saveToFile("captures/card-lyric-" + size + ".png") && shot.image) }, () => !!review.probe, "", 5],
            [() => { shareSheet.close(); win.held = false; win.go("Recap"); Qt.callLater(() => win.screenItem.span = 2) }, () => win.recap?.badges?.length === 12, "recap-share", 6],
            [() => { const v = win.screenItem.view; v.contentY = v.contentHeight - v.height - 260 }, null, "badges", 5],
            [() => shareSheet.get().recap(win.recap, "All time"), () => shareSheet.opened, "share-recap", 8],
            [() => { review.probe = null; shareSheet.item.take(shot => review.probe = shot.saveToFile("captures/card-recap-" + size + ".png")) }, () => review.probe === true, "", 5]
        ],
        ArtScene: [
            [() => { mock(); prefs.sceneMode = 3; win.go("Home") }, () => win.artScene, "art-home", 24],
            [() => win.go("Library"), null, "art-library", 5],
            [() => { win.go("Now"); win.screenItem.tab = 0 }, null, "art-now", 6],
            [() => settings(1), null, "art-settings", 22],
            [() => settings(5), null, "set-desktop", 5],
            [() => settings(4), null, "set-sound", 5],
            [() => { prefs.sceneMode = 0; win.transferDialog.get().open() }, null, "transfer-files", 5]
        ],
        Minis: [].concat(...[1, 2, 3].map(s => [].concat(...[[460, 112], [360, 112], [380, 460]].map((b, i) => [
            [() => { mock(52); prefs.miniStyle = s; win.miniOpen = true }, null, "", 3],
            [() => { mini.width = b[0]; mini.height = b[1] }, null, "", 2],
            [() => backend.grab(mini, "mini-" + s + "-" + i), null, "", 2]
        ])))).concat([[() => { prefs.miniStyle = 0; win.miniOpen = false }, () => !win.miniOpen, "", 3]]),
        // The page a phone would open, asked for from here.
        Phone: [
            [() => { win.send("volume", 0.4); remoteSheet.get().start() }, () => win.remote?.rows.length > 20, "remote", 5],
            [() => backend.report("QR " + win.remote.url), null, "", 1],
            [() => { const r = new XMLHttpRequest(); r.onreadystatechange = () => { if (r.readyState === 4) review.probe = r.responseText }; r.open("GET", win.remote.url + "state"); r.send() }, () => JSON.parse(review.probe).volume !== undefined, "", 3],
            [() => { const r = new XMLHttpRequest(); r.open("POST", win.remote.url + "do"); r.send('{"action":"volume","value":0.25}') }, () => Math.abs(win.playback.volume - 0.25) < 0.01, "", 4],
            [() => { win.send("remote"); remoteSheet.close(); roomSheet.get().open() }, () => win.remote === null && roomSheet.opened, "together", 4],
            [() => { review.probe = win.library.likes[0]; win.send("together", { net: desktop.network() }) }, () => win.together?.code?.length === 8, "together-code", 5],
            [() => win.send("together"), () => win.together === null, "", 4],
            [() => { roomSheet.item.code = "ABCD2345"; roomSheet.item.join() }, () => !!win.together?.error, "together-error", 45]
        ],
        Styles: [0, 1, 2, 3, 4].map(n => [() => { mock(); prefs.visual = n; win.go("Visual"); win.wake() }, null, "visual-" + n, 5]).concat([
            [() => { win.beat(1) }, null, "visual-beat", 1], [() => {}, () => win.quiet, "visual-quiet", 12], [() => win.go("Home"), () => !win.quiet, "", 3]]),
        Lists: [
            [() => { win.openPlaylist(bigList()) }, () => win.screenItem.items.length > 8, "list", 4],
            [() => { const e = win.screenItem.entry; listMenu.get().openFor(e, transport) }, () => listMenu.opened, "list-menu", 3],
            [() => { listMenu.close(); win.edit("folder", win.listIndex) }, null, "folder", 3],
            [() => { dialog.close(); win.edit("create") }, null, "create", 3],
            [() => { dialog.close(); win.chooseCover(win.listIndex) }, () => coverSheet.opened, "cover-sheet", 4],
            [() => { coverSheet.close(); win.options(win.library.likes.slice(0, 3)) }, null, "add-many", 3],
            [() => { dialog.close(); const s = win.screenItem; s.picks.tap(1, false); s.picks.tap(4, true) }, () => win.screenItem.picks.count === 4, "select", 3],
            [() => win.screenItem.picks.clear(), () => !win.screenItem.picks.on, "", 2],
            [() => { const v = win.screenItem.view; v.contentY = v.originY + 240; v.lift(3, 100, 64); v.pointer = 100 + 130 }, () => win.screenItem.view.to === 5, "drag", 2],
            [() => { review.probe = [win.playlist.songs[3].id, win.screenItem.view.contentY]; win.screenItem.view.drop() }, () => win.playlist.songs[5].id === review.probe[0] && Math.abs(win.screenItem.view.contentY - review.probe[1]) < 2, "dropped", 5],
            [() => win.screenItem.view.step(5, -2), () => win.playlist.songs[3].id === review.probe[0], "", 4],
            [() => { twins.get().look() }, () => win.duplicates !== null, "twins", 4],
            [() => { twins.close(); win.go("Library"); find(win.screenItem, i => i.needle !== undefined && i.clear !== undefined).text = "daft" }, null, "library-find", 4]
        ],
        // The heart of Liked Songs beats, and rests when motion is reduced.
        Heart: [
            [() => win.go("Home"), () => !!heart(), "", 4],
            [() => { const v = win.screenItem.item.view; v.contentY = heart().mapToItem(v.contentItem, 0, 0).y - 200 }, () => { review.probe = heart().phase; return review.probe > 0 }, "", 3],
            [() => {}, () => heart().phase !== review.probe, "heart-home", 1],
            [() => win.go("Liked Songs"), () => { review.probe = heart()?.phase; return review.probe > 0 }, "heart-a", 5],
            [() => {}, () => heart().phase !== review.probe, "heart-b", 1], [() => {}, null, "heart-c", 1], [() => {}, null, "heart-d", 1], [() => {}, null, "heart-e", 1],
            [() => { prefs.reduce = true }, () => heart().phase === 0, "heart-rest", 3],
            [() => { prefs.reduce = false }, () => heart().phase > 0, "", 3],
            // A library that has only just begun, and one without any likes.
            [() => { review.probe = win.library; win.library = Object.assign({}, win.library, { likes: win.library.likes.slice(0, 5) }) }, () => win.screenItem.items.length === 5, "heart-few", 4],
            [() => { win.library = Object.assign({}, win.library, { likes: [] }) }, () => win.screenItem.items.length === 0, "heart-none", 4],
            [() => { win.library = review.probe }, () => win.screenItem.items.length > 5, "", 3]
        ],
        Tabs: [
            [() => settings(2), null, "set-motion", 4],
            [() => settings(3), null, "set-playback", 4],
            [() => { settings(4); prefs.gains = "6,5.5,4,2,0,0,0,0,0,0"; prefs.eq = true }, null, "set-sound", 5],
            [() => { settings(5); prefs.discordOn = true }, null, "set-desktop", 4],
            [() => { prefs.discordOn = false; settings(6) }, null, "set-library", 4],
            [() => { settings(1); prefs.sceneMode = 0; prefs.kind = 15 }, null, "set-editor", 6],
            [() => { prefs.kind = 5; prefs.sceneMode = 1 }, () => win.sceneKind !== 5, "set-time", 5],
            [() => { prefs.sceneMode = 2; prefs.city = ""; prefs.spot = ""; weather.kind = -1 }, () => win.sceneKind === 5, "set-weather", 4],
            [() => { weather.read(75, true); weather.kind = 12 }, () => win.snowing && win.sceneKind === 12, "set-snow", 5],
            [() => { prefs.sceneMode = 0; prefs.eq = false }, null, "", 1]
        ],
        Windows: [
            [() => { mock(); prefs.floatLyrics = true }, () => floatLyrics?.visible, "", 4],
            [() => backend.grab(floatLyrics, "float-lyrics"), null, "", 2],
            [() => { prefs.floatLyrics = false; prefs.songPopup = true; songPopup.last = "x"; songPopup.song = win.now; songPopup.visible = true; find(songPopup.contentItem, i => i.shown !== undefined).shown = 1 }, () => songPopup.visible, "", 3],
            [() => backend.grab(songPopup, "song-popup"), null, "", 2],
            [() => { prefs.songPopup = false; songPopup.visible = false; saver.on = true }, () => win.popped, "saver", 8],
            [() => saver.ended(), () => !saver.on, "", 3]
        ],
        Opening: [
            [() => { win.go("Home"); introLoader.active = true }, () => introLoader.active, "intro-a", 3],
            [() => {}, null, "intro-b", 1], [() => {}, null, "intro-c", 1], [() => {}, null, "intro-d", 2], [() => {}, null, "intro-e", 2],
            [() => {}, () => !introLoader.active && titlebar.mark.opacity === 1, "intro-end", 5]
        ]
    })
    property int tourStep: 0
    property bool tourActed: false
    function tour(steps) {
        const [act, test, shot, ticks] = steps[tourStep]
        if (!tourActed) { act(); tourActed = true; waits = 0; return false }
        if (waits < ticks) return false
        if (test) backend.report((test() ? "PASS " : "FAIL ") + scene + " " + tourStep + " " + shot + (["Sound", "Online", "Missing", "Tune", "OwnFiles"].includes(scene) ? " " + win.queue.length + " " + win.playback.status + " " + win.position.toFixed(1) + " " + win.now?.title + " " + (win.playback.error || "") : ""))
        if (shot) win.shot(shot + "-" + size)
        tourActed = false
        waits = 0
        if (++tourStep < steps.length) return false
        tourStep = 0
        return true
    }
    // Saves consecutive frames of one transition, named by elapsed time.
    FrameAnimation {
        id: strip
        property int shots: 0
        property real since: 0
        onRunningChanged: if (running) { shots = 0; since = Date.now() }
        onTriggered: {
            const at = Date.now() - since
            if (at < shots * 55) return
            win.shot(review.scene + "-" + String(shots).padStart(2, "0") + "-" + at + "ms")
            if (++shots === 12) stop()
        }
    }
    // Times real frames while a scene scrolls or plays.
    FrameAnimation {
        id: pace
        property int count: 0
        property int late: 0
        property real worst: 0
        property real spent: 0
        property bool scroll: false
        onRunningChanged: if (running) { count = late = 0; worst = spent = 0 }
        onTriggered: {
            if (currentFrame < 12) return
            count++
            spent += frameTime
            worst = Math.max(worst, frameTime)
            if (frameTime > 0.025) late++
            const view = scroll ? win.screenItem?.item?.view : null
            if (view) view.contentY = (0.5 - 0.5 * Math.cos(spent * 0.9)) * Math.max(0, view.contentHeight - view.height)
        }
    }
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
            if (review.tours[review.scene]) {
                if (!review.ready && !win.library.likes.length) return
                if (!review.ready) {
                    win.width = Number(review.size.split("x")[0])
                    win.height = Number(review.size.split("x")[1])
                    win.held = false
                    review.ready = true
                    return
                }
                if (!review.tour(review.tours[review.scene])) return
                review.ready = false
                review.step++
                return
            }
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
            const constLines = (p === "PaceNow" || p === "MockMini" || p === "MockNow" || p === "MockGap" || p === "MockManual" || p === "MockFocus" || p === "MockQuiet") ? [
                { time: 1, text: "Like the legend of the phoenix, huh" },
                { time: 8, text: "Our ends were beginnings" },
                { time: 15, text: "What keeps the planet spinning? Ah" },
                { time: 22, text: "The force from the beginning" },
                { time: 28, text: "Look" },
                { time: 34, text: "We've come too far" },
                { time: 42, text: "To give up who we are" },
                { time: 50, text: "So let's raise the bar" },
                { time: 55, text: "And our cups to the stars" },
                { time: 62, text: "She's all night 'til the sun" },
                { time: 68, text: "I'm up all night to get some" },
                { time: 74, text: "She's up all night for good fun" }
            ] : null
            if (constLines) {
                {
                    win.held = true
                    const song = win.library.likes.find(s => s.title.includes("Lucky")) || win.library.likes[0]
                    win.now = song
                    win.position = p === "MockGap" ? 1.2 : 51
                    win.spectrum = Array.from({ length: 32 }, (_, i) => 0.25 + 0.2 * Math.sin(i * 0.4))
                    win.playback = {
                        status: "Playing",
                        duration: (song.duration || 370000) / 1000,
                        line: p === "MockGap" ? -1 : 6,
                        volume: 0.04,
                        index: 0
                    }
                    if (win.lyrics.lines?.length !== constLines.length) win.lyrics = { lines: constLines, message: "" }
                    if (!win.queue.length)
                        win.queue = win.library.likes.slice(0, 12)
                }
                if (win.screenItem?.tab !== undefined) win.screenItem.tab = 0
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
            if (p.startsWith("Pace")) {
                if (review.waits < 8) return
                pace.scroll = p === "PaceHome"
                pace.running = review.waits < 32
                if (pace.running) return
                backend.report("PASS " + p + " status=" + win.width + "x" + win.height + " " + (pace.count / pace.spent).toFixed(1) + " fps, worst " + (pace.worst * 1000).toFixed(1) + " ms, late " + pace.late + " of " + pace.count)
            }
            if (p === "FlightAlbum" || p === "FlightNow" || p === "PageTurn") {
                if (review.waits < 8) return
                if (review.waits === 8) {
                    strip.start()
                    if (p === "FlightAlbum") {
                        const album = win.library.albums.find(a => a.all.length > 1)
                        win.openAlbum(album, find(win.screenItem, i => i.loaded === true && i.width > 100 && i.url === album.songs[0].cover))
                    } else if (p === "FlightNow") win.openNow(find(transport, i => i.url !== undefined && i.width > 40), 0)
                    else win.go("Home")
                }
                if (strip.running || review.waits < 14) return
                backend.report("PASS " + p + " flying=" + win.coverFlying)
                review.ready = false
                review.waits = 0
                review.step++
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
                if (seekTarget >= 0 && playing && win.lyrics.lines?.length && win.position < seekTarget) {
                    if (win.position < seekTarget - 4 && review.waits > 1)
                        win.send("seek", seekTarget)
                    return
                }
                if (p === "Manual" && win.screenItem.lyricView && !win.screenItem.lyricView.manual && win.position >= 54) {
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
            if (p === "Settings" || p === "SettingsMotion" || p === "SettingsPlayback") {
                if (review.waits === 3) moveSliders()
                if (review.waits === 6) checkSliders()
                if (review.waits < 8) return
            }
            if (p === "Dialog") {
                if (review.waits === 3) win.edit("create")
                if (review.waits < 6) return
            }
            if (p === "Transfer") {
                if (review.waits === 3) {
                    win.transferDialog.get().links = "https://open.spotify.com/playlist/37i9dQZF1DXcBWIGoYBM5M\nhttps://soundcloud.com/flume/likes"
                    win.transferDialog.get().open()
                }
                if (review.waits < 6) return
                Qt.callLater(win.transferDialog.close)
            }
            // Two copies of the app: one sends, the other reads the code from its report and receives twice.
            // Needs QML_XHR_ALLOW_FILE_READ=1 and the two scenes as the first and second group.
            if (p === "WifiSend") {
                const sheet = win.transferDialog.get()
                if (review.probeStep % 2 === 0) {
                    win.transfer = null
                    sheet.share()
                    review.probeStep++
                    return
                }
                if (sheet.sharing && review.probe !== win.transfer.code) {
                    review.probe = win.transfer.code
                    win.shot("wifi-code-" + review.size)
                    backend.report("CODE " + review.probe)
                }
                if (win.transfer?.sent === undefined) return
                win.shot("wifi-sent-" + review.size)
                if (++review.probeStep < 4) return
                backend.report("PASS sent twice to " + win.transfer.sent)
            }
            // Two copies of the app play one song. Each reports where it is, and the reports are compared.
            if (p === "RoomHost" || p === "RoomGuest") {
                const host = p === "RoomHost"
                if (review.probeStep === 0) {
                    if (host) { win.send("volume", 0.02); win.send("queue", win.library.likes.slice(0, 4)); win.send("together", { net: desktop.network() }) }
                    else win.send("volume", 0)
                } else if (review.probeStep === 1) {
                    if (host) {
                        if (!win.together?.code) return
                        backend.report("CODE " + win.together.code)
                    } else {
                        const file = new XMLHttpRequest()
                        file.open("GET", "file:../1/captures/report.txt", false)
                        file.send()
                        const code = file.responseText.match(/CODE (\w+)/)
                        if (!code) return
                        win.send("together", { code: code[1], net: desktop.network() })
                    }
                } else {
                    if (review.waits % 3 === 0) backend.report("AT " + Date.now() + " " + win.position.toFixed(3) + " " + win.playback.status + " " + win.now?.title)
                    if (review.probeStep === 60 && host) win.send("seek", 100)
                    if (review.probeStep === 110 && host) win.send("next")
                    if (review.probeStep === 160) win.shot(p)
                    if (review.probeStep > 170 && !host && win.together === null) return
                }
                review.waits = 2 + review.probeStep % 3
                if (++review.probeStep < (host ? 175 : 165)) return
                backend.report("PASS " + p + " " + JSON.stringify(win.together))
            }
            if (p === "WifiReceive") {
                const sheet = win.transferDialog.get(), step = review.probeStep
                if (step === 0 && !sheet.receiving) {
                    win.send("create", { name: "Only here", songs: [] })
                    sheet.open()
                    sheet.receiving = true
                    sheet.code = "00000000"
                    review.waits = 0
                    return
                }
                if (step === 0) {
                    if (review.waits < 8) return
                    win.shot("wifi-receive-" + review.size)
                    sheet.begin()
                } else if (step === 1) {
                    if (!sheet.finished) return
                    win.shot("wifi-wrong-" + review.size)
                    if (!/does not match|No computer/.test(win.transfer.failed[0])) { backend.report("FAIL wrong code"); Qt.quit() }
                    win.transfer = null
                } else if (step === 2 || step === 4) {
                    const file = new XMLHttpRequest()
                    file.open("GET", "file:../run1/captures/report.txt", false)
                    file.send()
                    const codes = file.responseText.match(/CODE \w+/g) || []
                    if (codes.length < step / 2) return
                    win.transfer = null
                    sheet.receiving = true
                    sheet.code = codes[step / 2 - 1].slice(5)
                    sheet.begin()
                } else {
                    if (!sheet.finished) return
                    const now = JSON.stringify([win.library.likes.length, win.library.lists.map(l => [l.name, l.songs.length]), win.library.albums.length])
                    backend.report("done " + win.transfer.done.length + " failed " + win.transfer.failed + " " + now)
                    win.shot("wifi-done-" + review.size)
                    if (!win.transfer.done.length || !win.library.lists.some(l => l.name === "Only here") || (step === 5 && now !== review.probe)) { backend.report("FAIL received"); Qt.quit() }
                    review.probe = now
                }
                review.waits = 2
                if (++review.probeStep < 6) return
                backend.report("PASS received twice")
            }
            if (p === "TransferCopy") {
                // Copies every app on this computer twice. The second time must change nothing.
                const step = review.probeStep, app = win.apps[Math.floor(step / 4)]
                if (step === 0 && !win.transferDialog.opened) win.transferDialog.get().open()
                if (!app) return
                if (step % 2 === 0) {
                    win.transfer = null
                    win.send("transfer", { app: app.name })
                } else {
                    if (!win.transferDialog.item.finished) return
                    const now = JSON.stringify([win.library.likes.length, win.library.lists.map(l => [l.key, l.name, l.songs.length])])
                    if (step % 4 === 1) {
                        review.probe = now
                        win.shot("copy-" + app.name)
                        backend.report(JSON.stringify(win.transfer) + " " + now)
                    } else if (now !== review.probe) {
                        backend.report("FAIL copy again " + app.name + " " + now)
                        Qt.quit()
                    }
                }
                review.waits = 2
                if (++review.probeStep < win.apps.length * 4) return
                backend.report("PASS copy")
            }
            if (p === "TransferRun") {
                // A real transfer from five services, then playback of a song that arrived without a source.
                if (review.probeStep === 0) {
                    review.beforeCount = win.library.lists.length
                    win.transferDialog.get().links = "https://open.spotify.com/playlist/37i9dQZF1DXcBWIGoYBM5M https://open.spotify.com/album/4aawyAB9vmqN3uQ7FjRGTy https://www.deezer.com/album/302127 https://music.apple.com/us/playlist/a-list-pop/pl.5ee8333dbe944d9f9151e97d92d1ead9 https://soundcloud.com/soundcloud-hustle/sets/drippin-best-rap-right-now https://link.tryliner.fun/album?id=MPREb_4pL8gzRtw1p https://www.deezer.com/playlist/999999999999"
                    win.transferDialog.get().open()
                    win.transferDialog.item.begin()
                } else if (review.probeStep === 1) {
                    if (win.transfer?.step !== "Finding covers" || win.transfer.at < 9) return
                    win.shot("transfer-busy")
                } else if (review.probeStep === 2) {
                    if (!win.transferDialog.item.finished) return
                    win.shot("transfer-done")
                    review.probe = win.transfer.done
                    backend.report(JSON.stringify(win.transfer))
                } else if (review.probeStep === 3) {
                    const list = win.library.lists[review.beforeCount]
                    if (!list || list.songs.length < 40 || win.transfer.failed.length !== 1 || !win.library.albums.some(a => a.key === "deezer:302127" && a.all.length === 14)) {
                        backend.report("FAIL transfer lists")
                        Qt.quit()
                    }
                    win.transferDialog.item.show(review.probe.find(d => d.kind === "playlist"))
                    win.send("volume", 0)
                    win.send("queue", list.songs)
                } else if (win.playback.status !== "Playing" || win.position < 1) return
                else {
                    backend.report("PASS transfer, playing " + win.now.title + " from " + JSON.stringify(win.now.sources))
                    win.send("clearQueue")
                    review.probeStep = 9
                }
                review.waits = 2
                if (++review.probeStep < 10) return
            }
            if (p === "MockMini") {
                win.miniOpen = true
                if (review.waits < 8) return
                const shapes = [[460, 112], [360, 112], [520, 200], [360, 380], [560, 640]]
                if (review.waits % 3 === 2) backend.grab(mini, "Mini-" + mini.width + "x" + mini.height)
                else if (review.waits % 3 === 0 && review.probeStep < shapes.length) {
                    mini.width = shapes[review.probeStep][0]
                    mini.height = shapes[review.probeStep++][1]
                }
                if (review.probeStep < shapes.length || review.waits < 26) return
                review.probeStep = 0
                win.miniOpen = false
            }
            if (p === "LoadHomeEnd" && review.waits === 3) page.item.view.contentY = page.item.view.contentHeight - page.item.view.height
            if (p.startsWith("Load")) {
                if (review.waits === 3) strip.restart()
                if (review.waits < 7) return
            }
            if (p === "Update") {
                // Needs --update-feed. Ends by starting the downloaded package.
                if (!updateSheet.opened && updater.state !== "found") return
                if (review.waits < 6) return
                if (review.probeStep === 0) { win.shot("update-ask"); updateSheet.item.reading = true }
                else if (review.probeStep === 1) { win.shot("update-news"); updater.install() }
                else if (updater.state === "failed") {
                    win.shot("update-failed")
                    backend.report("FAIL update")
                    Qt.callLater(Qt.quit)
                    return
                } else if (updater.progress > 0.2 && review.probeStep === 2) win.shot("update-loading")
                else return
                review.probeStep++
                review.waits = 2
                return
            }
            if (p === "MiniWindow") {
                // Each line acts, then the next tick checks what the windows did.
                const small = win.visibility === Window.Minimized
                const steps = [
                    [() => win.showMinimized(), () => small && mini?.visible && mini.visibility !== Window.Minimized && !mini.active],
                    [() => win.bringMain(), () => !small && !mini?.visible],
                    [() => { win.miniOpen = true; win.showMinimized() }, () => small && mini?.visible],
                    [() => win.showNormal(), () => !small && mini?.visible],
                    [() => { win.miniOpen = false; win.showMaximized() }, () => win.maximized && !mini?.visible],
                    [() => win.showMinimized(), () => small && mini?.visible],
                    // The bubble with hints is shared, so it has to move into this window and back.
                    [() => win.bubble.show(mini.contentItem, "Hint"), () => win.bubble.opened && win.bubble.parent.Window.window === mini],
                    [() => { win.bubble.hide(mini.contentItem); mini.width = 500; mini.height = 420 }, () => prefs.miniWidth === 500 && prefs.miniHeight === 420],
                    [() => mini.close(), () => small && !mini?.visible && !win.miniOpen],
                    [() => win.bringMain(), () => win.maximized && !mini?.visible],
                    [() => win.showNormal(), () => !win.maximized],
                    [() => win.showMinimized(), () => small && mini?.visible]
                ]
                if (review.waits % 3 === 0) { steps[review.probeStep][0](); return }
                if (review.waits % 3 !== 2 || review.waits < 3) return
                if (!steps[review.probeStep][1]()) {
                    backend.report("FAIL mini window step " + review.probeStep + " main=" + win.visibility + " mini=" + mini?.visibility + " active=" + mini?.active)
                    Qt.quit()
                    return
                }
                if (++review.probeStep < steps.length) return
                // Closing the main window must end the app even with the mini player up.
                backend.report("PASS mini window")
                review.probeStep = -1
                win.close()
                return
            }
            if (p === "Picker") {
                if (review.waits === 3) find(win.screenItem, i => i.custom === true)?.choose()
                if (review.waits < 6) return
            }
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
                    backend.report("AlbDrop remaining=" + (win.tossed ? win.tossed.title : "done"));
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
                backend.report(p + " status=" + win.playback.status + " pos=" + win.position.toFixed(1) + " line=" + win.screenItem.lyricView.current + " quiet=" + win.quiet + " error=" + (win.playback.error || ""))
            win.shot(p + "-" + review.size)
            review.ready = false
            review.waits = 0
            review.step++
        }
    }
}
