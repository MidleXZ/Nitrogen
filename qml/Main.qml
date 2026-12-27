import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtCore

ApplicationWindow {
    id: win
    width: 1280
    height: 860
    minimumWidth: 1000
    minimumHeight: 700
    visible: true
    title: "Nitrogen"
    color: Theme.night
    flags: Qt.Window | Qt.FramelessWindowHint | Qt.WindowMinimizeButtonHint | Qt.WindowMaximizeButtonHint | Qt.WindowSystemMenuHint
    // Windows can report a maximized frameless window as full screen.
    readonly property bool maximized: visibility === Window.Maximized || visibility === Window.FullScreen
    function toggleMaximize() {
        if (maximized)
            showNormal();
        else
            showMaximized();
    }
    function openPlaylist(index) {
        listIndex = index;
        go("Playlist");
    }
    readonly property int shortMs: prefs.reduce ? 0 : Theme.hoverMs
    readonly property int pageMs: prefs.reduce ? 0 : Theme.pageMs
    readonly property int slowMs: prefs.reduce ? 0 : Theme.slowMs
    readonly property bool moving: !prefs.reduce && visible && visibility !== Window.Minimized && visibility !== Window.Hidden
    // One dot lattice, in device pixels, for scenes, cover echoes and hover light.
    readonly property int pitch: Math.max(4, Math.round((prefs.dots + 2) * Screen.devicePixelRatio))
    readonly property int gap: width >= 1800 ? Theme.s12 : width >= 1200 ? Theme.s8 : Theme.s4
    readonly property int pad: Theme.s4
    readonly property var names: ["Sunrise", "Horizon", "Beam", "Band", "Sun", "Aurora", "Tide", "Dunes", "Orbit", "Ripple", "Constellation", "Rain", "Ridgeline", "Nebula", "Bloom", "Yours"]
    // The scene on screen: the chosen one, one for the time of day or one for the weather.
    property int hour: new Date().getHours()
    readonly property int sceneKind: prefs.sceneMode === 1 ? hour < 5 ? 10 : hour < 8 ? 0 : hour < 11 ? 2 : hour < 16 ? 4 : hour < 18 ? 7 : hour < 21 ? 1 : 5
        : prefs.sceneMode === 2 && weather.kind >= 0 ? weather.kind : prefs.kind
    readonly property bool snowing: prefs.sceneMode === 2 && weather.snow
    readonly property var recipe: numbers(prefs.recipe, 8)
    Timer { interval: 60000; repeat: true; running: true; onTriggered: win.hour = new Date().getHours() }
    Weather { id: weather }
    // Reads a stored list of numbers. Anything unreadable counts as zero.
    function numbers(text, count) {
        const parts = String(text).split(",");
        return Array.from({ length: count }, (_, i) => Number(parts[i]) || 0);
    }
    property var library: ({
            likes: [],
            albums: [],
            lists: [],
            recent: []
        })
    // Answers from the backend, each set by an event of the same name.
    property var mix: ({})
    property var map: null
    property var recap: null
    property var duplicates: null
    property string discord
    onMixChanged: {
        if (mix.busy) {
            toast("Building " + mix.name + "…");
            toastTimer.interval = 60000;
            toastTimer.restart();
        } else if (mix.name)
            toast(mix.failed ? "This mix couldn’t be built. Check your connection and try again." : "Playing " + mix.name + ", " + mix.count + (mix.count === 1 ? " song" : " songs"));
    }
    property var playback: ({})
    property var now: playback.song || null
    property var results: ({
            songs: []
        })
    property var queue: []
    property var lyrics: ({})
    property var feed: ({
            busy: true,
            picks: [],
            gems: [],
            failed: false
        })
    property var pending: []
    property var transfer: null
    property var apps: []
    readonly property alias transferDialog: transferSheet
    readonly property alias queueButton: transport.queueButton
    // The small menu that is open now, if any.
    property var openPop: null
    readonly property bool sheeted: dialog.opened || transferSheet.opened || updateSheet.opened || coverSheet.opened || twins.opened
    readonly property bool popped: !!openPop || sheeted || suggestPop.visible || saver.on || introLoader.active
    // The review runs turn these on one at a time.
    property bool extras: !capturing
    property var genres: []
    property var artist: ({})
    readonly property real playerBottom: frame.y + transport.y + transport.height
    property Item backdrop: field
    readonly property real bodyTop: body.start
    readonly property Item screenItem: screen.item
    readonly property real screenOpacity: screen.opacity
    readonly property real screenShift: shift.x
    signal shot(string name)
    Loader {
        active: capturing
        source: Qt.application.arguments.some(a => a.startsWith("--review=")) ? "Review.qml" : "Capture.qml"
    }
    property string notice
    property var undoAction: ""
    property var undoData
    // The action is a command for the backend or a function of its own.
    property string undoLabel
    function toast(msg, action = "", data = null, label = "Undo") {
        win.notice = msg;
        win.undoAction = action;
        win.undoData = data;
        win.undoLabel = label;
        toastTimer.interval = label === "Undo" ? 5000 : 20000;
        toastTimer.restart();
    }
    function undo() {
        if (!undoAction)
            return;
        const action = undoAction;
        const data = undoData;
        undoAction = "";
        undoData = null;
        if (typeof action === "function") {
            win.notice = "";
            action();
            return;
        }
        win.send(action, data);
        win.toast("Undone");
    }
    property string page: "Home"
    readonly property string railPage: page === "Home" ? "Home" : ["Library", "Playlist", "Liked Songs", "Album"].includes(page) ? "Library" : ""
    property var history: []
    property string query
    property var recentSearches: []
    property bool suggestOpen: false
    property string artistQuery
    property string artistName
    property string albumKey
    property string selectedSong
    property int listIndex: -1
    property bool expanded: false
    property var foundAlbum: null
    property var album: library.albums.find(a => a.key === albumKey) || library.albums.find(a => has(a.songs, selectedSong)) || (foundAlbum && foundAlbum.songId === selectedSong ? foundAlbum.album : null)
    property bool typing: false
    property bool focusMode: false
    property bool quiet: false
    readonly property bool resting: focusMode || page === "Visual"
    function wake() {
        quiet = false
        if (resting) idle.restart()
        else idle.stop()
    }
    onRestingChanged: wake()
    onActiveFocusItemChanged: if (resting) wake()
    HoverHandler {
        // A pointer at rest is reported again whenever something moves under it.
        property point last
        onPointChanged: {
            const at = point.scenePosition;
            if (Math.abs(at.x - last.x) + Math.abs(at.y - last.y) < 2) return;
            last = at;
            if (win.resting) win.wake();
        }
    }
    TapHandler { onPressedChanged: if (win.resting) win.wake() }
    WheelHandler { target: null; blocking: false; onWheel: if (win.resting) win.wake() }
    Timer { id: idle; interval: 3000; onTriggered: win.quiet = win.resting && !win.openPop }
    // The idle screen waits until nobody has touched Nitrogen for a while.
    Timer {
        interval: 5000
        repeat: true
        running: prefs.idle > 0 && win.active && win.extras && !saver.on
        onTriggered: if (desktop.idleFor() > prefs.idle * 60 && !win.resting && !win.popped && !win.playback.embed) saver.on = true
    }
    property bool miniOpen: false
    // Set while the mini player is only up because this window is minimized.
    property bool miniAuto: false
    property bool wasMaximized: false
    onMiniOpenChanged: if (!miniOpen) miniAuto = false
    onVisibilityChanged: {
        if (win.visibility === Window.Minimized) {
            if (!miniOpen) {
                miniAuto = true;
                miniOpen = true;
            }
        } else if (win.visibility !== Window.Hidden) {
            wasMaximized = maximized;
            if (miniAuto)
                miniOpen = false;
        }
    }
    // Quitting from the tray, for an update or with the system always closes the app.
    property bool leaving: false
    readonly property bool staysOpen: prefs.trayClose && !!tray.item?.available && !leaving && !desktop.leaving && updater.state !== "ready"
    function leave() {
        leaving = true;
        close();
    }
    onClosing: close => {
        if (staysOpen) {
            close.accepted = false;
            hide();
            return;
        }
        // Other windows of the app would keep it running.
        miniOpen = false;
        Qt.callLater(Qt.quit);
    }
    property Item nowCover: null
    property rect coverTo: Qt.rect(0, 0, 0, 0)
    property bool coverFlying: false
    property int flightToken: 0
    property int landToken: 0
    property int landTries: 0
    property var tossed: null
    property point tossTo: Qt.point(0, 0)
    function stopFlights() {
        flightToken++;
        landToken++;
        landTimer.stop();
        coverFlight.stop();
        tossAnim.stop();
        coverFlying = false;
        tossed = null;
    }
    function bringMain() {
        if (visibility === Window.Minimized || visibility === Window.Hidden) {
            if (wasMaximized)
                showMaximized();
            else
                showNormal();
        }
        raise();
        requestActivate();
    }
    function openNow(source, tab = -1) {
        if (page === "Now") {
            if (tab >= 0 && screen.item)
                screen.item.tab = tab;
            return;
        }
        const from = source && moving ? source.mapToItem(contentItem, 0, 0) : null;
        go("Now");
        if (tab >= 0)
            Qt.callLater(() => {
                if (page === "Now" && screen.item)
                    screen.item.tab = tab;
            });
        if (!from)
            return;
        const token = ++flightToken;
        flying.url = source.url;
        flying.x = from.x;
        flying.y = from.y;
        flying.width = source.width;
        coverFlying = true;
        Qt.callLater(() => {
            if (token !== flightToken || page !== "Now" || !nowCover || !moving) {
                if (token === flightToken)
                    coverFlying = false;
                return;
            }
            const to = nowCover.mapToItem(contentItem, 0, 0);
            coverTo = Qt.rect(to.x, to.y, nowCover.width, nowCover.width);
            coverFlight.restart();
        });
    }
    // The song's cover flies from the control that was used to the place it went to.
    function toss(song, source, target) {
        if (!song || !source || !target || !moving)
            return;
        const p = source.mapToItem(win.contentItem, source.width / 2, source.height / 2);
        const r = target.mapToItem(win.contentItem, target.width / 2, target.height / 2);
        tossAnim.stop();
        tossed = song;
        tossing.width = 56;
        tossing.opacity = 1;
        tossing.x = p.x - 28;
        tossing.y = p.y - 28;
        tossTo = Qt.point(r.x, r.y);
        tossAnim.start();
    }
    function dropAlb(song, source) {
        toss(song, source, libraryDrop);
    }
    property var playlist: library.lists[listIndex] || null
    // What the shared dialog works on.
    property var chosenSongs: []
    property string smartRule
    property string smartName
    property string mode
    property real energy: playback.status === "Playing" && !playback.embed ? (playback.spectrum || []).reduce((a, b) => a + b, 0) / 32 : 0
    property real clock: 0
    Binding { target: Theme; property: "tint"; value: prefs.tint }
    property color accent: Theme.accent
    Behavior on accent {
        ColorAnimation {
            duration: win.moving ? 420 : 0
        }
    }
    property var owned: [...library.likes, ...library.recent, ...library.albums.reduce((r, a) => r.concat(a.songs), []), ...library.lists.reduce((r, a) => r.concat(a.songs), [])]
    function fresh(s) { return !has(owned, s.id) && !has(library.hidden || [], s.id) }
    property var recommendations: feed.picks.filter(fresh)
    property var gems: feed.gems.filter(fresh)
    Component.onCompleted: {
        try {
            const list = JSON.parse(prefs.recent || "[]");
            recentSearches = Array.isArray(list) ? list.filter(x => typeof x === "string" && x.trim().length > 0).slice(0, 8) : [];
        } catch (e) {
            recentSearches = [];
        }
        send("volume", prefs.volume);
        setup();
        if (!capturing)
            desktop.setShortcuts(prefs.shortcuts);
        if (prefs.askUpdates)
            updater.check();
    }
    readonly property var tuning: ({
            soft: prefs.softPause,
            spread: prefs.spread,
            endless: prefs.endless,
            crossfade: prefs.crossfade,
            eq: prefs.eq,
            gains: numbers(prefs.gains, 10),
            discord: prefs.discordOn ? prefs.discordId : ""
        })
    onTuningChanged: Qt.callLater(setup)
    function setup() {
        send("setup", tuning);
    }
    // Strong low notes, compared with how loud they have been lately.
    signal beat(real strength)
    property real lowLevel: 0
    property real lastBeat: 0
    function listen() {
        const bands = playback.spectrum;
        if (!moving || playback.status !== "Playing" || playback.embed || !bands || bands.length < 4)
            return;
        const low = (bands[0] + bands[1] + bands[2] + bands[3]) / 4;
        const now = Date.now();
        if (low > 0.1 && low > lowLevel * 1.22 && now - lastBeat > 240) {
            lastBeat = now;
            beat(Math.min(1, 0.35 + (low - lowLevel) * 2.2));
        }
        lowLevel += (low - lowLevel) * (low > lowLevel ? 0.22 : 0.08);
    }
    // Where to go in a song that is still loading.
    property var landing: null
    onPlaybackChanged: {
        listen();
        desktop.follow(!!playback.song, playback.status === "Playing");
        if (landing && Date.now() > landing.until)
            landing = null;
        if (landing && playback.song?.id === landing.id && playback.status === "Playing") {
            send("seek", landing.at);
            landing = null;
        }
    }
    function playAt(song, at) {
        if (song.id === now?.id) {
            send("seek", at);
            if (playback.status !== "Playing")
                send("toggle");
            return;
        }
        landing = { id: song.id, at: at, until: Date.now() + 20000 };
        send("play", song);
    }
    function bookmark() {
        if (!now)
            return;
        const mark = { song: now, at: Math.round((playback.position || 0) * 10) / 10 };
        const gone = (library.marks || []).some(m => m.song.id === now.id && Math.abs(m.at - mark.at) < 1.5);
        send("mark", mark);
        toast(gone ? "Bookmark removed" : "Bookmarked at " + time(mark.at), "mark", mark);
    }
    function radio(song) {
        if (song)
            send("mix", { name: song.title + " Radio", song: song });
    }
    // The key a playlist or album is pinned under.
    function pinKey(entry) {
        return !entry ? "" : entry.kind === "liked" ? "liked" : (entry.kind === "playlist" ? "list:" : "alb:") + entry.data?.key;
    }
    function chooseCover(index) {
        coverSheet.index = index;
        coverSheet.open();
    }
    // One action from a global shortcut, a taskbar button or the tray.
    function press(action) {
        if (action === "next") {
            if (queue.length > 1)
                send("next");
        } else if (action === "louder" || action === "quieter")
            send("volume", Math.max(0, Math.min(1, (playback.volume || 0) + (action === "louder" ? 1 : -1) * prefs.volumeStep)));
        else if (now)
            send(action === "playpause" ? "toggle" : action, action === "like" ? now : null);
    }
    Connections {
        target: desktop
        function onPressed(action) { win.press(action) }
    }
    Connections {
        target: prefs
        function onShortcutsChanged() { desktop.setShortcuts(prefs.shortcuts) }
    }
    Settings {
        id: prefs
        category: capturing ? "Capture" : "Appearance"
        property int kind: 5
        property color tint: Theme.blue
        property real dots: 4
        property real strength: 0.55
        property real speed: 1
        property bool reduce: false
        property bool animateBackground: true
        property real volume: 0.6
        property real volumeStep: 0.05
        property int seekStep: 5
        property string recent: "[]"
        property string libFilter: "all"
        property string libSort: "custom"
        property string libView: "grid"
        property bool askUpdates: true
        property int miniWidth: 460
        property int miniHeight: 112
        property bool softPause: true
        property bool spread: true
        property bool endless: false
        property int crossfade: 0
        property bool eq: false
        property string gains
        property bool discordOn: false
        property string discordId
        property bool shortcuts: false
        property bool songPopup: false
        property bool floatLyrics: false
        property string lyricsAt
        property bool tray: true
        property bool trayClose: false
        // 0 keeps the chosen scene, 1 follows the time of day, 2 follows the weather.
        property int sceneMode: 0
        property string city
        property string spot
        property string recipe: "1,0.55,0.35,0.6,0,-0.1,0.55,0.55"
        property bool seasons: true
        property int idle: 10
        property bool intro: true
        property bool ripples: true
        property bool words: true
        property bool record: false
        property int visual: 0
    }
    function send(action, data = null) {
        backend.send(action, JSON.stringify(data));
    }
    function albumFor(s) {
        const saved = library.albums.find(a => has(a.songs, s.id) || has(a.all, s.id))
        if (saved) { openAlbum(saved, null); return }
        selectedSong = s.id;
        albumKey = "";
        expanded = false;
        foundAlbum = null;
        send("albumFor", s);
        go("Album");
    }
    function showSongMenu(s, x, y) {
        if (!s)
            return;
        songMenu.openAt(s, x, y);
    }
    function enqueue(song, source = null) {
        if (!song)
            return;
        const index = (win.queue || []).length;
        send("enqueue", song);
        toss(song, source, queueButton);
        win.toast("Added to queue · " + song.title, "remove", index);
    }
    function clearQueue() {
        if (!win.queue.length)
            return;
        const snapshot = {
            songs: win.queue,
            index: Math.max(0, win.playback.index || 0),
            position: win.playback.position || 0,
            playing: win.playback.status === "Playing"
        };
        win.send("clearQueue");
        win.toast("Queue cleared", "restoreQueue", snapshot);
    }
    function has(items, id) {
        return items.some(x => x.id === id);
    }
    function liked(s) {
        return !!s && has(library.likes, s.id);
    }
    function savedCount(album) {
        const total = album.all?.length || 0;
        return album.songs.length + (total ? " of " + total : "") + " saved";
    }
    function toggleAlb(song, source) {
        if (!song) return
        const adding = !albed(song)
        send("alb", song)
        if (adding)
            dropAlb(song, source)
        win.toast(adding ? "Added to your Alb's" : "Removed from your Alb's", "alb", song)
    }
    function albed(s) {
        return !!s && library.albums.some(a => has(a.songs, s.id));
    }
    function time(n) {
        n = Math.max(0, Math.floor(n || 0));
        return Math.floor(n / 60) + ":" + String(n % 60).padStart(2, "0");
    }
    function go(target) {
        if (target === "Lyrics") {
            openNow(transport.cover, 0)
            return
        }
        if (target !== "Now") focusMode = false
        if (page === target)
            return;
        stopFlights();
        if (target === "Home" || target === "Library")
            history = [];
        else if (history[history.length - 1] === target)
            history = history.slice(0, -1);
        else
            history = history.concat([page]);
        page = target;
        body.forceActiveFocus();
        if (target === "Home" && !feed.busy)
            send("discover");
    }
    function back() {
        let last = history[history.length - 1] || "Home";
        go(last === "Album" && !album ? "Library" : last);
    }
    function focusSearch() {
        search.forceActiveFocus();
        search.selectAll();
        suggestOpen = true;
    }
    function rememberSearch(q) {
        q = (q || "").trim();
        if (!q)
            return;
        recentSearches = [q, ...recentSearches.filter(x => x.toLowerCase() !== q.toLowerCase())].slice(0, 8);
        prefs.recent = JSON.stringify(recentSearches);
    }
    function clearRecent() {
        recentSearches = [];
        prefs.recent = "[]";
    }
    function previewSearch(q) {
        search.text = q;
        search.forceActiveFocus();
        query = q;
        suggestOpen = true;
        send("search", q);
    }
    function runSearch() {
        const q = search.text.trim();
        if (!q)
            return;
        rememberSearch(q);
        suggestOpen = false;
        if (q !== query || results.query !== q || results.failed) {
            query = q;
            send("search", q);
        }
        go("Search");
        body.forceActiveFocus();
    }
    function openSearchAlbum(song, name) {
        const saved = library.albums.find(a => has(a.songs, song.id) || has(a.all, song.id));
        if (saved)
            openAlbum(saved, null);
        else
            albumFor(song);
    }
    function pickSuggestion(item) {
        if (!item)
            return;
        suggestOpen = false;
        if (item.kind === "recent") {
            search.text = item.title;
            runSearch();
        } else if (item.kind === "song") {
            rememberSearch(search.text.trim());
            send("play", item.song);
            body.forceActiveFocus();
        } else if (item.kind === "artist") {
            search.text = item.title;
            rememberSearch(item.title);
            artistPage(item.title, item.title);
        } else if (item.kind === "album") {
            search.text = item.title;
            rememberSearch(item.title);
            openSearchAlbum(item.song, item.title);
        }
    }
    function artistPage(key, title) {
        artistQuery = key;
        artistName = title;
        artist = {};
        send("artist", key);
        go("Artist");
    }
    function openAlbum(a, cover) {
        const pt = cover && moving ? cover.mapToItem(contentItem, 0, 0) : null;
        const from = pt ? {
            x: pt.x,
            y: pt.y,
            width: cover.width,
            url: cover.url
        } : null;
        stopFlights();
        foundAlbum = null
        albumKey = a.key;
        selectedSong = a.songs[0].id;
        expanded = false;
        go("Album");
        if (!from || page !== "Album" || !moving)
            return;
        const token = ++flightToken;
        flying.url = from.url;
        flying.x = from.x;
        flying.y = from.y;
        flying.width = from.width;
        coverFlying = true;
        landTries = 0;
        landToken = token;
        landTimer.restart();
    }
    Art {
        id: flying
        z: 100
        height: width
        visible: win.coverFlying
        ParallelAnimation {
            id: coverFlight
            onFinished: win.coverFlying = false
            NumberAnimation {
                target: flying
                property: "x"
                to: win.coverTo.x
                duration: Theme.flightMs
                easing.type: Easing.OutCubic
            }
            NumberAnimation {
                target: flying
                property: "y"
                to: win.coverTo.y
                duration: Theme.flightMs
                easing.type: Easing.OutCubic
            }
            NumberAnimation {
                target: flying
                property: "width"
                to: win.coverTo.width
                duration: Theme.flightMs
                easing.type: Easing.OutCubic
            }
        }
    }
    Timer {
        id: landTimer
        interval: 24
        repeat: true
        onTriggered: {
            if (landToken !== flightToken || win.page !== "Album" || !win.moving) {
                stop();
                if (landToken === flightToken)
                    win.coverFlying = false;
                return;
            }
            const target = win.screenItem?.coverItem;
            win.landTries++;
            if (target && target.width > 0) {
                const to = target.mapToItem(win.contentItem, 0, 0);
                win.coverTo = Qt.rect(to.x, to.y, target.width, target.width);
                stop();
                coverFlight.restart();
            } else if (win.landTries > 24) {
                stop();
                win.coverFlying = false;
            }
        }
    }
    Art {
        id: tossing
        z: 104
        width: 56
        height: width
        rounding: Theme.rSmall
        visible: tossAnim.running
        url: win.tossed?.cover || ""
    }
    ParallelAnimation {
        id: tossAnim
        onFinished: win.tossed = null
        NumberAnimation {
            target: tossing
            property: "x"
            to: win.tossTo.x - 9
            duration: Theme.dropMs + 50
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: tossing
            property: "y"
            to: win.tossTo.y - 9
            duration: Theme.dropMs
            easing.type: Easing.InCubic
        }
        NumberAnimation {
            target: tossing
            property: "width"
            from: 56
            to: 18
            duration: Theme.dropMs
            easing.type: Easing.InCubic
        }
        SequentialAnimation {
            NumberAnimation {
                target: tossing
                property: "opacity"
                from: 1
                to: 1
                duration: Theme.dropMs - 170
            }
            NumberAnimation {
                target: tossing
                property: "opacity"
                from: 1
                to: 0
                duration: 190
            }
        }
    }
    onPageChanged: {
        if (moving)
            changePage.restart();
        else {
            changePage.stop();
            shift.x = 0;
            screen.opacity = 1;
        }
    }
    onMovingChanged: if (!moving) {
        stopFlights();
        changePage.stop();
        shift.x = 0;
        screen.opacity = 1;
    }
    ParallelAnimation {
        id: changePage
        NumberAnimation {
            target: wave
            property: "progress"
            from: 0
            to: 1
            duration: win.pageMs * 2
            easing.type: Easing.OutQuad
        }
        NumberAnimation {
            target: shift
            property: "x"
            from: Theme.slidePx
            to: 0
            duration: win.pageMs
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: screen
            property: "opacity"
            from: 0
            to: 1
            duration: win.moving ? Theme.pageMs - 60 : 0
            easing.type: Easing.OutCubic
        }
    }
    // Takes one song or several.
    function options(songs) {
        if (!songs)
            return;
        chosenSongs = songs.length === undefined ? [songs] : songs;
        mode = "add";
        dialog.open();
    }
    function edit(action, i = -1) {
        mode = action;
        if (i >= 0)
            listIndex = i;
        smartRule = "";
        if (action !== "createWith")
            chosenSongs = [];
        input.text = action === "rename" ? playlist.name : action === "folder" ? playlist.folder || "" : "";
        dialog.open();
        input.forceActiveFocus();
    }
    function saveQueue() {
        chosenSongs = queue;
        edit("createWith");
    }
    // A folder without a name takes the playlist out of its folder.
    readonly property bool canSubmit: mode === "delete" || mode === "folder" || input.text.trim().length > 0
    function submit() {
        if (!canSubmit)
            return;
        if (mode.startsWith("create"))
            send("create", { name: input.text, songs: chosenSongs, rule: smartRule });
        else
            send(mode, { name: input.text, index: listIndex });
        // The page of a deleted playlist would show the next one.
        if (mode === "delete" && page === "Playlist")
            go("Library");
        dialog.close();
    }
    // The review driver sets this to hold one playback state for repeatable captures.
    property bool held: false
    Connections {
        target: backend
        enabled: !win.held
        function onChanged(patch) {
            for (const k in patch) {
                if (k === "state")
                    win.playback = patch[k];
                else if (k === "page") {
                    // Only the listener opens a browser.
                    const page = patch[k];
                    win.toast("This song only plays in YouTube’s player, which couldn’t open here.", () => Qt.openUrlExternally(page), null, "Open in browser");
                } else if (k === "notice") {
                    win.toast(patch[k]);
                } else if (k === "foundAlbum") {
                    if (patch[k].songId !== win.selectedSong || win.albumKey) continue
                    win.foundAlbum = patch[k];
                    if (win.page === "Album" && !win.album?.songs.length)
                        win.expanded = !!patch[k].album;
                } else if (k !== "artist" || patch[k].query === win.artistQuery)
                    win[k] = patch[k];
            }
        }
    }
    Shortcut {
        sequence: StandardKey.Find
        onActivated: win.focusSearch()
    }
    Shortcut {
        sequence: "Ctrl+K"
        onActivated: win.focusSearch()
    }
    Shortcut {
        sequence: "Space"
        enabled: !win.blocked && !(win.activeFocusItem && win.activeFocusItem.keyControl === true)
        onActivated: if (win.now)
            win.send("toggle");
    }
    Shortcut {
        sequence: "Right"
        enabled: !win.blocked && !!win.now && win.playback.duration > 0
        onActivated: win.send("seek", Math.min(win.playback.duration, (win.playback.position || 0) + prefs.seekStep))
    }
    Shortcut {
        sequence: "Left"
        enabled: !win.blocked && !!win.now && win.playback.duration > 0
        onActivated: win.send("seek", Math.max(0, (win.playback.position || 0) - prefs.seekStep))
    }
    Shortcut {
        sequence: "Shift+Right"
        enabled: !win.blocked && win.queue.length > 1
        onActivated: win.send("next")
    }
    Shortcut {
        sequence: "Shift+Left"
        enabled: !win.blocked && !!win.now
        onActivated: win.send("previous")
    }
    Shortcut {
        sequence: "Up"
        enabled: !win.blocked
        onActivated: win.send("volume", Math.min(1, (win.playback.volume || 0) + prefs.volumeStep))
    }
    Shortcut {
        sequence: "Down"
        enabled: !win.blocked
        onActivated: win.send("volume", Math.max(0, (win.playback.volume || 0) - prefs.volumeStep))
    }
    Shortcut {
        sequence: "Ctrl+B"
        enabled: !!win.now
        onActivated: win.bookmark()
    }
    Shortcut {
        sequence: "Escape"
        enabled: !win.sheeted && !win.openPop && !saver.on
        onActivated: {
            if (win.focusMode) { win.focusMode = false; return }
            if (screen.item?.picks?.on) { screen.item.picks.clear(); return }
            if (win.suggestOpen) {
                win.suggestOpen = false;
                return;
            }
            win.page === "Home" ? body.forceActiveFocus() : win.back();
        }
    }
    readonly property bool blocked: win.typing || win.sheeted || !!win.openPop || saver.on || !!activeFocusItem?.horizontal
    FrameAnimation {
        running: win.moving
        onTriggered: win.clock += Math.min(frameTime, 0.05) * prefs.speed
    }
    Field {
        id: field
        anchors.fill: parent
        kind: win.sceneKind
        tint: prefs.tint
        animated: prefs.animateBackground && win.moving
        // Scenes step back wherever a cover already lights the page.
        light: win.quiet ? 0.5 : win.page === "Library" ? 0.30 : win.page === "Settings" ? 0.13 : win.page === "Now" && !win.now ? 0.30 : 0.16
    }
    Season {
        anchors.fill: parent
        opacity: win.page === "Visual" ? 0 : win.page === "Home" || win.page === "Library" ? 0.6 : 0.4
        Behavior on opacity { NumberAnimation { duration: win.moving ? Theme.pageMs : 0 } }
    }
    TitleBar {
        id: titlebar
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        z: 60
    }
    // Search sits at the true window centre; the settings button follows to its right.
    Panel {
        id: searchPanel
        z: 61
        width: Math.min(titlebar.maxSearchWidth, search.activeFocus ? 580 : Math.min(440, win.width * 0.4))
        Behavior on width { enabled: win.moving; NumberAnimation { duration: win.moving ? Theme.transitionMs : 0; easing.type: Easing.OutCubic } }
        height: titlebar.searchHeight
        anchors.horizontalCenter: parent.horizontalCenter
        y: (titlebar.height - height) / 2
        borderRadius: height / 2
        shadowLift: 6
        borderColor: search.activeFocus ? Theme.mint : Theme.clear
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onPressed: (mouse) => mouse.accepted = true
            onDoubleClicked: (mouse) => mouse.accepted = true
            onWheel: (wheel) => wheel.accepted = true
        }
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Theme.s3
            anchors.rightMargin: 0
            spacing: Theme.s2
            Image {
                source: "qrc:/icons/search.svg"
                sourceSize: Qt.size(32, 32)
                Layout.preferredWidth: 16
                Layout.preferredHeight: 16
            }
            TextField {
                id: search
                Layout.fillWidth: true
                Layout.fillHeight: true
                font.family: Theme.family
                font.pixelSize: Theme.bodyPx
                color: Theme.ink
                placeholderTextColor: Theme.muted
                placeholderText: "Search songs, artists or albums"
                Accessible.name: placeholderText
                background: null
                topPadding: 0
                bottomPadding: 0
                leftPadding: 0
                rightPadding: 0
                selectByMouse: true
                onAccepted: {
                    if (suggestPop.visible && suggestPop.current >= 0) {
                        suggestPop.activate(suggestPop.current);
                        return;
                    }
                    win.runSearch();
                }
                onTextEdited: {
                    win.suggestOpen = true;
                    debounce.restart();
                }
                onActiveFocusChanged: {
                    win.typing = activeFocus;
                    if (activeFocus)
                        win.suggestOpen = true;
                }
                Keys.onDownPressed: (event) => {
                    if (suggestPop.visible) {
                        suggestPop.move(1);
                        event.accepted = true;
                    }
                }
                Keys.onUpPressed: (event) => {
                    if (suggestPop.visible) {
                        suggestPop.move(-1);
                        event.accepted = true;
                    }
                }
                Keys.onEscapePressed: (event) => {
                    if (win.suggestOpen) {
                        win.suggestOpen = false;
                        event.accepted = true;
                    }
                }
                Timer {
                    id: debounce
                    interval: Theme.transitionMs
                    onTriggered: if (search.activeFocus && search.text.trim().length > 0) {
                        const q = search.text.trim();
                        if (q !== win.query || win.results.query !== q) {
                            win.query = q;
                            win.send("search", q);
                        }
                    }
                }
            }
            Ink {
                visible: !search.activeFocus && !search.text.length
                text: "Ctrl K"
                color: Theme.muted
                font.pixelSize: Theme.smallPx
                Layout.rightMargin: Theme.s4
            }
            Act {
                visible: search.text.length > 0
                glyph: "x"
                hint: "Clear search"
                implicitWidth: titlebar.searchHeight
                implicitHeight: titlebar.searchHeight
                pill: true
                size: 15
                onClicked: {
                    search.clear();
                    win.query = "";
                    win.suggestOpen = false;
                    if (win.page === "Search")
                        win.go("Home");
                }
            }
        }
    }
    Panel {
        id: settingsPanel
        z: 61
        width: titlebar.settingsSize
        height: titlebar.settingsSize
        anchors.left: searchPanel.right
        anchors.leftMargin: titlebar.controlGap
        y: (titlebar.height - height) / 2
        borderRadius: height / 2
        shadowLift: 6
        Act {
            anchors.fill: parent
            glyph: "settings-2"
            circle: true
            size: 17
            hint: "Settings"
            chosen: win.page === "Settings"
            onClicked: chosen ? win.back() : win.go("Settings")
        }
    }
    Item {
        id: frame
        anchors.top: titlebar.bottom
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        width: parent.width - 2 * win.gap
        Transport {
            id: transport
            z: 3
            opacity: win.quiet ? 0 : 1
            enabled: !win.quiet
            Behavior on opacity { NumberAnimation { duration: win.moving ? Theme.transitionMs : 0 } }
            anchors.top: parent.top
            anchors.topMargin: Theme.s2
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width
        }
        Panel {
            id: rail
            // Covers of saved albums land on the Library button.
            Item { id: libraryDrop; x: rail.width / 2; y: rail.height - 42 }
            z: 3
            opacity: win.quiet ? 0 : 1
            enabled: !win.quiet
            Behavior on opacity { NumberAnimation { duration: win.moving ? Theme.transitionMs : 0 } }
            anchors.right: parent.right
            anchors.verticalCenter: body.verticalCenter
            width: 76
            height: 156
            Rectangle {
                id: indicator
                Behavior on y {
                    enabled: win.moving
                    NumberAnimation {
                        duration: Theme.pageMs
                        easing.type: Easing.OutCubic
                    }
                }
                x: 8
                width: 60
                height: 66
                radius: Theme.rCard
                color: Theme.selectedSolid
                visible: win.railPage !== ""
                opacity: visible ? 1 : 0
                y: win.railPage === "Library" ? 81 : 9
                Behavior on opacity {
                    NumberAnimation {
                        duration: win.shortMs
                    }
                }
            }
            Column {
                anchors.centerIn: parent
                spacing: 6
                Repeater {
                    model: ["Home", "Library"]
                    Act {
                        required property string modelData
                        width: 60
                        height: 66
                        hint: ""
                        Accessible.name: modelData
                        onClicked: win.go(modelData)
                        Column {
                            anchors.centerIn: parent
                            spacing: Theme.s1 + 1
                            Image {
                                anchors.horizontalCenter: parent.horizontalCenter
                                source: "qrc:/icons/" + (modelData === "Home" ? "house" : "library") + ".svg"
                                width: 22
                                height: 22
                                sourceSize: Qt.size(44, 44)
                            }
                            Ink {
                                text: modelData
                                font.pixelSize: Theme.smallPx
                                font.bold: true
                            }
                        }
                    }
                }
            }
        }
        // One crest of dots crosses the page as it changes.
        ShaderEffect {
            id: wave
            readonly property real dpr: Screen.devicePixelRatio
            x: -frame.x
            y: -frame.y
            width: win.width
            height: win.height
            visible: changePage.running && progress < 1
            property real pitch: win.pitch
            property vector2d resolution: Qt.vector2d(Math.round(width * dpr), Math.round(height * dpr))
            property vector2d origin: Qt.vector2d(0, 0)
            property real progress: 0
            property color blue: Theme.blue
            property color mint: Theme.mint
            fragmentShader: "qrc:/shaders/wave.frag.qsb"
        }
        Item {
            id: body
            // Where page content starts, in window coordinates. Cover echoes bleed from here.
            readonly property real start: frame.y + y
            anchors.left: parent.left
            anchors.right: rail.left
            anchors.rightMargin: win.gap
            anchors.top: transport.bottom
            anchors.topMargin: win.quiet ? -transport.height : Theme.s6
            anchors.bottom: parent.bottom
            Loader {
                id: screen
                transform: Translate {
                    id: shift
                }
                anchors.fill: parent
                anchors.margins: 0
                anchors.bottomMargin: 0
                source: win.page === "Settings" ? "Appearance.qml" : win.page === "Now" ? "NowPlaying.qml" : win.page === "Visual" ? "Visualizer.qml" : win.page === "Recap" ? "Recap.qml" : win.page === "Map" ? "ArtistMap.qml" : win.page === "Search" ? "SearchPage.qml" : win.page === "Home" || win.page === "Library" ? "Browse.qml" : "Tracks.qml"
            }
        }
        // Suggestions drop down under the search bar, above the player and pages.
        SearchSuggest {
            id: suggestPop
            z: 70
            x: searchPanel.x - frame.x
            y: searchPanel.y + searchPanel.height + 6 - frame.y
            width: searchPanel.width
            input: search.text
            songs: win.results.songs || []
            busy: !!win.results.busy
            failed: !!win.results.failed
            visible: win.suggestOpen && search.activeFocus
            onActivated: (item) => win.pickSuggestion(item)
            onSubmitted: {
                win.suggestOpen = false;
                win.runSearch();
            }
        }
    }
    MiniPlayer {
        id: mini
    }
    FloatLyrics {
        id: floatLyrics
    }
    SongPopup {
        id: songPopup
    }
    Loader {
        id: tray
        active: win.extras && prefs.tray
        source: "Tray.qml"
    }
    CoverSheet {
        id: coverSheet
    }
    Twins {
        id: twins
    }
    Transfer {
        id: transferSheet
    }
    Update {
        id: updateSheet
    }
    Sheet {
        id: dialog
        width: 420
        contentItem: Column {
            spacing: Theme.s4
            Ink {
                width: parent.width
                font.bold: true
                font.pixelSize: Theme.sectionPx
                text: win.mode === "add" ? win.chosenSongs.length === 1 ? win.chosenSongs[0].title : win.chosenSongs.length + " songs" : win.mode === "delete" ? "Delete \u201c" + (win.playlist?.name || "") + "\u201d?" : win.mode === "rename" ? "Rename playlist" : win.mode === "folder" ? "Folder for \u201c" + (win.playlist?.name || "") + "\u201d" : "New playlist"
            }
            TextField {
                id: input
                width: parent.width
                height: 40
                visible: !["add", "delete"].includes(win.mode)
                placeholderText: win.mode === "folder" ? "Folder name" : "Playlist name"
                Accessible.name: placeholderText
                placeholderTextColor: Theme.muted
                color: Theme.ink
                font.family: Theme.family
                font.pixelSize: Theme.bodyPx
                leftPadding: Theme.s3
                maximumLength: 100
                background: Rectangle {
                    radius: Theme.rButton
                    color: Theme.inset
                    border.width: input.activeFocus ? 2 : 1
                    border.color: input.activeFocus ? Theme.mint : Theme.edge
                }
                onAccepted: win.submit()
                onActiveFocusChanged: if (visible)
                    win.typing = activeFocus
            }
            // Folders that already exist.
            Flow {
                id: folders
                readonly property var names: [...new Set(win.library.lists.map(l => l.folder).filter(Boolean))]
                width: parent.width
                spacing: Theme.s2
                visible: win.mode === "folder" && names.length > 0
                Repeater {
                    model: folders.names
                    Act {
                        required property string modelData
                        text: modelData
                        glyph: "folder"
                        pill: true
                        outlined: true
                        chosen: input.text === modelData
                        onClicked: input.text = chosen ? "" : modelData
                    }
                }
            }
            Ink {
                visible: win.mode === "folder"
                width: parent.width
                color: Theme.muted
                text: "Leave the name empty to keep the playlist outside every folder."
                wrapMode: Text.Wrap
            }
            // A smart playlist fills itself.
            Column {
                width: parent.width
                visible: win.mode === "create"
                spacing: Theme.s2
                Ink { text: "Or let it fill itself"; color: Theme.muted }
                Flow {
                    width: parent.width
                    spacing: Theme.s2
                    Repeater {
                        model: [["month", "Liked this month"], ["most", "Most played"], ["week", "Top of the week"], ["forgotten", "Forgotten favourites"]]
                        Act {
                            required property var modelData
                            text: modelData[1]
                            glyph: chosen ? "check" : "wand-sparkles"
                            pill: true
                            outlined: true
                            chosen: win.smartRule === modelData[0]
                            onClicked: {
                                const named = !input.text || input.text === win.smartName;
                                win.smartRule = chosen ? "" : modelData[0];
                                win.smartName = win.smartRule ? modelData[1] : "";
                                if (named)
                                    input.text = win.smartName;
                            }
                        }
                    }
                }
            }
            Act {
                visible: win.mode === "add"
                glyph: "list-end"
                text: "Add to queue"
                onClicked: {
                    if (win.chosenSongs.length === 1)
                        win.enqueue(win.chosenSongs[0], this);
                    else {
                        win.send("enqueueAll", win.chosenSongs);
                        win.toast("Added " + win.chosenSongs.length + " songs to the queue");
                    }
                    dialog.close();
                }
            }
            ListView {
                width: parent.width
                height: Math.min(240, count * 40)
                clip: true
                visible: win.mode === "add" && count > 0
                // Smart playlists choose their own songs.
                model: win.library.lists.map((l, i) => ({ name: l.name, songs: l.songs, at: i, smart: !!l.rule })).filter(l => !l.smart)
                ScrollBar.vertical: VBar {}
                delegate: Act {
                    id: choice
                    required property var modelData
                    readonly property bool holds: win.chosenSongs.length > 0 && win.chosenSongs.every(s => win.has(modelData.songs, s.id))
                    width: parent ? parent.width : 0
                    alignLeft: true
                    glyph: holds ? "check" : "plus"
                    text: fontMetrics.elidedText(modelData.name, Qt.ElideRight, width - 60)
                    FontMetrics {
                        id: fontMetrics
                        font.pixelSize: 16
                    }
                    onClicked: {
                        const fresh = win.chosenSongs.filter(s => !win.has(modelData.songs, s.id));
                        const data = { index: modelData.at, songs: holds ? win.chosenSongs : fresh };
                        win.send(holds ? "removeAll" : "addAll", data);
                        win.toast((holds ? "Removed from " : "Added to ") + modelData.name, holds ? "addAll" : "removeAll", data);
                        dialog.close();
                    }
                }
            }
            Row {
                anchors.right: parent.right
                spacing: Theme.s2
                Act {
                    text: "Cancel"
                    pill: true
                    onClicked: dialog.close()
                }
                Act {
                    text: win.mode === "add" ? "New playlist" : win.mode === "delete" ? "Delete playlist" : "Save"
                    primary: true
                    pill: true
                    enabled: win.mode === "add" || win.canSubmit
                    onClicked: win.mode === "add" ? win.edit("createWith") : win.submit()
                }
            }
        }
    }
    Panel {
        id: toastBar
        visible: win.notice !== "" || opacity > 0.01
        opacity: win.notice !== "" ? 1 : 0
        z: 950
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Theme.s8
        width: Math.min(parent.width - Theme.s12 - Theme.s4, toastRow.implicitWidth + Theme.s8)
        height: 52
        color: Theme.overlay
        blurAmount: 0.7
        transform: Translate {
            id: toastSlide
            y: win.notice !== "" ? 0 : 14
            Behavior on y {
                enabled: win.moving
                NumberAnimation {
                    duration: Theme.transitionMs
                    easing.type: Easing.OutCubic
                }
            }
        }
        Behavior on opacity {
            NumberAnimation {
                duration: win.moving ? Theme.transitionMs : 0
                easing.type: Easing.OutCubic
            }
        }
        Row {
            id: toastRow
            anchors.centerIn: parent
            spacing: Theme.s4
            Ink {
                id: toastText
                anchors.verticalCenter: parent.verticalCenter
                text: win.notice
            }
            Act {
                anchors.verticalCenter: parent.verticalCenter
                visible: win.undoAction !== ""
                text: win.undoLabel
                glyph: win.undoLabel === "Undo" ? "rotate-ccw" : ""
                outlined: true
                pill: true
                implicitHeight: 32
                onClicked: win.undo()
            }
        }
        Timer {
            id: toastTimer
            interval: 5000
            onTriggered: {
                win.notice = "";
                win.undoAction = "";
                win.undoData = null;
            }
        }
    }
    SongMenu {
        id: songMenu
    }
    ListMenu {
        id: listMenu
    }
    PlayerMenu {
        id: playerMenu
    }
    Screensaver {
        id: saver
        anchors.fill: parent
        z: 970
        onEnded: on = false
    }
    Loader {
        id: introLoader
        anchors.fill: parent
        z: 980
        focus: active
        active: win.extras && prefs.intro && !prefs.reduce
        sourceComponent: Intro {
            target: titlebar.mark
            onFinished: introLoader.active = false
        }
    }
    Item {
        id: resizeEdges
        anchors.fill: parent
        visible: !win.maximized
        z: 900
        MouseArea {
            x: 0
            y: 6
            width: 4
            height: parent.height - 12
            cursorShape: Qt.SizeHorCursor
            onPressed: backend.startResize(win, Qt.LeftEdge)
        }
        MouseArea {
            x: parent.width - 4
            y: 6
            width: 4
            height: parent.height - 12
            cursorShape: Qt.SizeHorCursor
            onPressed: backend.startResize(win, Qt.RightEdge)
        }
        MouseArea {
            x: 6
            y: parent.height - 4
            width: parent.width - 12
            height: 4
            cursorShape: Qt.SizeVerCursor
            onPressed: backend.startResize(win, Qt.BottomEdge)
        }
        MouseArea {
            x: 6
            y: 0
            width: parent.width - 12
            height: 4
            cursorShape: Qt.SizeVerCursor
            onPressed: backend.startResize(win, Qt.TopEdge)
        }
        MouseArea {
            x: 0
            y: 0
            width: 10
            height: 10
            cursorShape: Qt.SizeFDiagCursor
            onPressed: backend.startResize(win, Qt.TopEdge | Qt.LeftEdge)
        }
        MouseArea {
            x: parent.width - 10
            y: 0
            width: 10
            height: 10
            cursorShape: Qt.SizeBDiagCursor
            onPressed: backend.startResize(win, Qt.TopEdge | Qt.RightEdge)
        }
        MouseArea {
            x: 0
            y: parent.height - 10
            width: 10
            height: 10
            cursorShape: Qt.SizeBDiagCursor
            onPressed: backend.startResize(win, Qt.BottomEdge | Qt.LeftEdge)
        }
        MouseArea {
            x: parent.width - 10
            y: parent.height - 10
            width: 10
            height: 10
            cursorShape: Qt.SizeFDiagCursor
            onPressed: backend.startResize(win, Qt.BottomEdge | Qt.RightEdge)
        }
    }
}
