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
    readonly property var names: ["Sunrise", "Horizon", "Beam", "Band", "Sun", "Aurora", "Tide", "Dunes", "Orbit", "Ripple", "Constellation", "Rain", "Ridgeline", "Nebula", "Bloom"]
    property var library: ({
            likes: [],
            albums: [],
            lists: [],
            recent: []
        })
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
    property string undoAction
    property var undoData
    function toast(msg, action = "", data = null) {
        win.notice = msg;
        win.undoAction = action;
        win.undoData = data;
        toastTimer.restart();
    }
    function undo() {
        if (!undoAction)
            return;
        const action = undoAction;
        const data = undoData;
        undoAction = "";
        undoData = null;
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
    function wake() {
        quiet = false
        if (focusMode) idle.restart()
        else idle.stop()
    }
    onFocusModeChanged: wake()
    onActiveFocusItemChanged: if (focusMode) wake()
    HoverHandler { onPointChanged: if (win.focusMode) win.wake() }
    TapHandler { onPressedChanged: if (win.focusMode) win.wake() }
    WheelHandler { target: null; blocking: false; onWheel: if (win.focusMode) win.wake() }
    Timer { id: idle; interval: 3000; onTriggered: win.quiet = win.focusMode && win.page === "Now" }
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
    // The mini player is its own window, so it would keep the app running.
    onClosing: miniOpen = false
    property Item nowCover: null
    property rect coverTo: Qt.rect(0, 0, 0, 0)
    property bool coverFlying: false
    property int flightToken: 0
    property int landToken: 0
    property int landTries: 0
    property var albDropSong: null
    property point albDropTo: Qt.point(0, 0)
    function stopFlights() {
        flightToken++;
        landToken++;
        landTimer.stop();
        coverFlight.stop();
        albDropAnim.stop();
        coverFlying = false;
        albDropSong = null;
    }
    function bringMain() {
        if (visibility === Window.Minimized) {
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
    function dropAlb(song, source) {
        if (!song || !source || !moving)
            return;
        const p = source.mapToItem(win.contentItem, source.width / 2, source.height / 2);
        const r = rail.mapToItem(win.contentItem, rail.width / 2, rail.height - 42);
        albDropAnim.stop();
        albDropSong = song;
        albFlying.width = 56;
        albFlying.height = 56;
        albFlying.opacity = 1;
        albFlying.x = p.x - 28;
        albFlying.y = p.y - 28;
        albDropTo = Qt.point(r.x, r.y);
        albDropAnim.start();
    }
    property var playlist: library.lists[listIndex] || null
    property var selectedTrack: null
    property string mode
    property string backgroundName: names[prefs.kind]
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
    property var recommendations: feed.picks.filter(s => !has(owned, s.id))
    property var gems: feed.gems.filter(s => !has(owned, s.id))
    Component.onCompleted: {
        try {
            const list = JSON.parse(prefs.recent || "[]");
            recentSearches = Array.isArray(list) ? list.filter(x => typeof x === "string" && x.trim().length > 0).slice(0, 8) : [];
        } catch (e) {
            recentSearches = [];
        }
        send("volume", prefs.volume);
        if (prefs.askUpdates)
            updater.check();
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
    function enqueue(song) {
        if (!song)
            return;
        const index = (win.queue || []).length;
        send("enqueue", song);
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
        id: albFlying
        z: 104
        width: 56
        height: width
        rounding: Theme.rSmall
        visible: albDropAnim.running
        url: win.albDropSong?.cover || ""
    }
    ParallelAnimation {
        id: albDropAnim
        onFinished: win.albDropSong = null
        NumberAnimation {
            target: albFlying
            property: "x"
            to: win.albDropTo.x - 9
            duration: Theme.dropMs + 50
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: albFlying
            property: "y"
            to: win.albDropTo.y - 9
            duration: Theme.dropMs
            easing.type: Easing.InCubic
        }
        NumberAnimation {
            target: albFlying
            property: "width"
            from: 56
            to: 18
            duration: Theme.dropMs
            easing.type: Easing.InCubic
        }
        SequentialAnimation {
            NumberAnimation {
                target: albFlying
                property: "opacity"
                from: 1
                to: 1
                duration: Theme.dropMs - 170
            }
            NumberAnimation {
                target: albFlying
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
    function options(s) {
        selectedTrack = s;
        mode = "add";
        dialog.open();
    }
    function edit(action, i = -1) {
        mode = action;
        listIndex = i;
        if (action !== "createWithSong")
            selectedTrack = null;
        input.text = action === "rename" ? playlist.name : "";
        dialog.open();
        input.forceActiveFocus();
    }
    function submit() {
        if (mode !== "delete" && !input.text.trim())
            return;
        send(mode === "createWithSong" ? "create" : mode, {
            name: input.text,
            index: listIndex,
            song: selectedTrack
        });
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
                else if (k === "notice") {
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
        function onMedia(action) {
            if (action === "playpause") {
                if (win.now)
                    win.send("toggle");
            } else if (action === "next") {
                if (win.queue.length > 1)
                    win.send("next");
            } else if (action === "previous") {
                if (win.now)
                    win.send("previous");
            } else if (action === "stop") {
                if (win.playback.status === "Playing")
                    win.send("toggle");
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
        sequence: "Escape"
        enabled: !dialog.opened && !songMenu.opened
        onActivated: {
            if (win.focusMode) { win.focusMode = false; return }
            if (win.suggestOpen) {
                win.suggestOpen = false;
                return;
            }
            win.page === "Home" ? body.forceActiveFocus() : win.back();
        }
    }
    readonly property bool blocked: win.typing || dialog.opened || transferSheet.opened || updateSheet.opened || songMenu.opened || !!activeFocusItem?.horizontal
    FrameAnimation {
        running: win.moving
        onTriggered: win.clock += Math.min(frameTime, 0.05) * prefs.speed
    }
    Field {
        id: field
        anchors.fill: parent
        kind: prefs.kind
        tint: prefs.tint
        animated: prefs.animateBackground && win.moving
        // Scenes step back wherever a cover already lights the page.
        light: win.quiet ? 0.5 : win.page === "Library" ? 0.30 : win.page === "Settings" ? 0.13 : win.page === "Now" && !win.now ? 0.30 : 0.16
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
                source: win.page === "Settings" ? "Appearance.qml" : win.page === "Now" ? "NowPlaying.qml" : win.page === "Search" ? "SearchPage.qml" : win.page === "Home" || win.page === "Library" ? "Browse.qml" : "Tracks.qml"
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
                text: win.mode === "add" ? win.selectedTrack?.title || "" : win.mode === "delete" ? "Delete \u201c" + (win.playlist?.name || "") + "\u201d?" : win.mode === "rename" ? "Rename playlist" : "New playlist"
            }
            TextField {
                id: input
                width: parent.width
                height: 40
                visible: !["add", "delete"].includes(win.mode)
                placeholderText: "Playlist name"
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
            Act {
                visible: win.mode === "add"
                glyph: "list-end"
                text: "Add to queue"
                onClicked: {
                    win.enqueue(win.selectedTrack);
                    dialog.close();
                }
            }
            ListView {
                width: parent.width
                height: Math.min(240, count * 40)
                clip: true
                visible: win.mode === "add" && count > 0
                model: win.library.lists
                delegate: Act {
                    required property var modelData
                    required property int index
                    width: parent.width
                    glyph: win.selectedTrack && win.has(modelData.songs, win.selectedTrack.id) ? "check" : "plus"
                    text: fontMetrics.elidedText(modelData.name, Qt.ElideRight, width - 60)
                    FontMetrics {
                        id: fontMetrics
                        font.pixelSize: 16
                    }
                    onClicked: {
                        win.send("add", {
                            index: index,
                            song: win.selectedTrack
                        });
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
                    enabled: win.mode === "add" || win.mode === "delete" || input.text.trim().length > 0
                    onClicked: win.mode === "add" ? win.edit("createWithSong") : win.submit()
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
                text: "Undo"
                glyph: "rotate-ccw"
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
