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
    color: night
    flags: Qt.Window | Qt.FramelessWindowHint | Qt.WindowMinimizeButtonHint | Qt.WindowMaximizeButtonHint | Qt.WindowSystemMenuHint
    readonly property bool maximized: visibility === Window.Maximized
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
    readonly property color night: "#0B1B3A"
    readonly property color panel: "#b30a1830"
    readonly property color inset: "#7d1a304e"
    readonly property color edge: "#26eaf4ff"
    readonly property color shadow: "#36010b19"
    readonly property color ice: "#EAF4FF"
    readonly property color muted: "#b7cbe1"
    readonly property color mint: "#5EEAD4"
    readonly property color jade: "#00A86B"
    readonly property color blue: "#2563cf"
    readonly property color selected: "#804783de"
    readonly property color hover: "#303b82f6"
    readonly property color track: "#50637e"
    readonly property color veil: "#6605142e"
    readonly property color clear: "transparent"
    readonly property var colors: ["#3B82F6", "#00A86B", "#5EEAD4", "#0B1B3A", "#9976dd", "#e27087", "#f39e54", "#edf5fc"]
    readonly property int rounding: 18
    readonly property int shortMs: prefs.reduce ? 0 : 145
    readonly property bool moving: !prefs.reduce && visibility !== Window.Minimized && visible
    readonly property int gap: width > 1400 ? 20 : 12
    readonly property int pad: Math.max(18, gap)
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
    property var genres: []
    property var artist: ({})
    property Item backdrop: field
    readonly property Item screenItem: screen.item
    readonly property real screenOpacity: screen.opacity
    readonly property real screenShift: shift.x
    signal shot(string name)
    Loader {
        active: capturing
        source: "Capture.qml"
    }
    property string notice
    property string page: "Home"
    readonly property string railPage: page === "Home" ? "Home" : ["Library", "Playlist", "Liked Songs", "Album"].includes(page) ? "Library" : ""
    property var history: []
    property string query
    property string artistQuery
    property string artistName
    property string albumKey
    property string selectedSong
    property int listIndex: -1
    property bool expanded: false
    property var foundAlbum: null
    property var album: library.albums.find(a => a.key === albumKey) || library.albums.find(a => has(a.songs, selectedSong)) || (foundAlbum && foundAlbum.songId === selectedSong ? foundAlbum.album : null)
    property bool typing: false
    property color coverTone: "#5EEAD4"
    property color coverDeep: "#2563cf"
    property var playlist: library.lists[listIndex] || null
    property var selectedTrack: null
    property string mode
    property string backgroundName: names[prefs.kind]
    property real energy: playback.status === "Playing" && !playback.embed ? (playback.spectrum || []).reduce((a, b) => a + b, 0) / 32 : 0
    property real clock: 0
    property color accent: !now ? mint : win.coverTone
    Behavior on accent {
        ColorAnimation {
            duration: win.moving ? 420 : 0
        }
    }
    Behavior on coverTone {
        ColorAnimation {
            duration: win.moving ? 480 : 0
        }
    }
    onNowChanged: {
        if (!now) {
            coverTone = "#5EEAD4";
            coverDeep = "#2563cf";
        } else if (!now.cover) {
            coverTone = "#5EEAD4";
            coverDeep = "#2563cf";
        } else {
            Qt.callLater(() => sampler.requestPaint());
        }
    }
    property var owned: [...library.likes, ...library.recent, ...library.albums.reduce((r, a) => r.concat(a.songs), []), ...library.lists.reduce((r, a) => r.concat(a.songs), [])]
    property var recommendations: feed.picks.filter(s => !has(owned, s.id))
    property var gems: feed.gems.filter(s => !has(owned, s.id))
    Settings {
        id: prefs
        category: capturing ? "Capture" : "Appearance"
        property int kind: 5
        property color tint: "#3B82F6"
        property real dots: 4
        property real strength: 0.55
        property real speed: 1
        property bool reduce: false
    }
    function send(action, data = null) {
        backend.send(action, JSON.stringify(data));
    }
    function toast(msg) {
        win.notice = msg;
        toastTimer.restart();
    }
    function albumFor(s) {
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
    function has(items, id) {
        return items.some(x => x.id === id);
    }
    function liked(s) {
        return !!s && has(library.likes, s.id);
    }
    function albed(s) {
        return !!s && library.albums.some(a => has(a.songs, s.id));
    }
    function time(n) {
        n = Math.max(0, Math.floor(n || 0));
        return Math.floor(n / 60) + ":" + String(n % 60).padStart(2, "0");
    }
    function go(target) {
        if (page === target)
            return;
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
    }
    function runSearch() {
        if (!search.text.trim())
            return;
        query = search.text.trim();
        send("search", query);
        go("Search");
    }
    function artistPage(key, title) {
        artistQuery = key;
        artistName = title;
        artist = {};
        send("artist", key);
        go("Artist");
    }
    function openAlbum(a, cover) {
        if (cover && moving) {
            const pt = cover.mapToItem(contentItem, 0, 0);
            flying.x = pt.x;
            flying.y = pt.y;
            flying.width = cover.width;
            flying.url = cover.url;
            flight.restart();
        }
        albumKey = a.key;
        selectedSong = a.songs[0].id;
        expanded = false;
        go("Album");
    }
    Art {
        id: flying
        z: 100
        height: width
        visible: flight.running
        ParallelAnimation {
            id: flight
            NumberAnimation {
                target: flying
                property: "x"
                to: frame.x + body.x + screen.x + win.pad + 40
                duration: 310
                easing.type: Easing.OutCubic
            }
            NumberAnimation {
                target: flying
                property: "y"
                to: frame.y + body.y + screen.y + win.pad
                duration: 310
                easing.type: Easing.OutCubic
            }
            NumberAnimation {
                target: flying
                property: "width"
                to: 112
                duration: 310
                easing.type: Easing.OutCubic
            }
        }
    }
    onPageChanged: if (moving)
        changePage.restart()
    ParallelAnimation {
        id: changePage
        NumberAnimation {
            target: shift
            property: "x"
            from: 24
            to: 0
            duration: 300
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: screen
            property: "opacity"
            from: 0
            to: 1
            duration: 280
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
    Connections {
        target: backend
        function onChanged(patch) {
            for (const k in patch) {
                if (k === "state")
                    win.playback = patch[k];
                else if (k === "notice") {
                    win.toast(patch[k]);
                } else if (k === "foundAlbum") {
                    win.foundAlbum = patch[k];
                    if (win.page === "Album")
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
        sequence: "Space"
        enabled: !win.blocked
        onActivated: if (win.now)
            win.send("toggle");
    }
    Shortcut {
        sequence: "Right"
        enabled: !win.blocked && !!win.now && win.playback.duration > 0
        onActivated: win.send("seek", Math.min(win.playback.duration, (win.playback.position || 0) + 5))
    }
    Shortcut {
        sequence: "Left"
        enabled: !win.blocked && !!win.now && win.playback.duration > 0
        onActivated: win.send("seek", Math.max(0, (win.playback.position || 0) - 5))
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
        onActivated: win.send("volume", Math.min(1, (win.playback.volume || 0) + 0.05))
    }
    Shortcut {
        sequence: "Down"
        enabled: !win.blocked
        onActivated: win.send("volume", Math.max(0, (win.playback.volume || 0) - 0.05))
    }
    Shortcut {
        sequence: "Escape"
        enabled: !dialog.opened && !songMenu.opened
        onActivated: win.page === "Home" ? body.forceActiveFocus() : win.back()
    }
    readonly property bool blocked: win.typing || dialog.opened || songMenu.opened
    FrameAnimation {
        running: win.moving
        onTriggered: win.clock += Math.min(frameTime, 0.05) * prefs.speed
    }
    Field {
        id: field
        anchors.fill: parent
        kind: prefs.kind
        tint: win.page === "Now" ? Qt.darker(win.coverTone, 1.7) : prefs.tint
    }
    Image {
        id: toneArt
        visible: false
        source: win.now?.cover || ""
        asynchronous: true
        cache: true
        sourceSize: Qt.size(64, 64)
        onStatusChanged: if (status === Image.Ready)
            sampler.requestPaint();
    }
    Canvas {
        id: sampler
        width: 24
        height: 24
        opacity: 0.001
        onPaint: {
            if (toneArt.status !== Image.Ready)
                return;
            const ctx = getContext("2d");
            try {
                ctx.clearRect(0, 0, 24, 24);
                ctx.drawImage(toneArt, 0, 0, 24, 24);
                const d = ctx.getImageData(0, 0, 24, 24).data;
                const avg = (startRow, endRow) => {
                    let r = 0, g = 0, b = 0, wsum = 0;
                    for (let y = startRow; y < endRow; y++) {
                        for (let x = 0; x < 24; x++) {
                            const i = (y * 24 + x) * 4;
                            if (d[i + 3] < 128)
                                continue;
                            const rr = d[i] / 255, gg = d[i + 1] / 255, bb = d[i + 2] / 255;
                            const mx = Math.max(rr, gg, bb), mn = Math.min(rr, gg, bb);
                            const weight = 0.08 + (mx - mn) * 1.6 + mx * 0.2;
                            r += rr * weight;
                            g += gg * weight;
                            b += bb * weight;
                            wsum += weight;
                        }
                    }
                    return wsum < 0.001 ? null : [r / wsum, g / wsum, b / wsum];
                };
                const top = avg(0, 12);
                const bottom = avg(12, 24);
                if (top && bottom) {
                    win.coverTone = Qt.rgba(Math.min(1, top[0] * 1.15 + 0.03), Math.min(1, top[1] * 1.15 + 0.03), Math.min(1, top[2] * 1.15 + 0.03), 1);
                    win.coverDeep = Qt.rgba(bottom[0] * 0.8, bottom[1] * 0.8, bottom[2] * 0.8, 1);
                }
            } catch (e) {
                // keep the previous palette when the cover cannot be sampled
            }
        }
    }
    TitleBar {
        id: titlebar
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        z: 60
    }
    Item {
        id: frame
        anchors.top: titlebar.bottom
        anchors.bottom: parent.bottom
        anchors.bottomMargin: win.gap
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(parent.width - 2 * win.gap, 2048)
        height: parent.height - titlebar.height - win.gap
        RowLayout {
            id: header
            width: parent.width
            height: 54
            spacing: 12
            Row {
                spacing: 10
                Layout.rightMargin: win.gap
                Rectangle {
                    width: 42
                    height: 42
                    radius: 14
                    color: win.blue
                    Image {
                        anchors.centerIn: parent
                        width: 28
                        height: 28
                        sourceSize: Qt.size(56, 56)
                        source: "qrc:/icons/audio-lines.svg"
                    }
                }
                Ink {
                    text: "Nitrogen"
                    font.pixelSize: 25
                    font.bold: true
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
            Panel {
                Layout.fillWidth: true
                Layout.fillHeight: true
                borderColor: search.activeFocus ? win.mint : win.edge
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 18
                    anchors.rightMargin: 10
                    spacing: 12
                    Image {
                        source: "qrc:/icons/search.svg"
                        sourceSize: Qt.size(40, 40)
                        Layout.preferredWidth: 20
                        Layout.preferredHeight: 20
                    }
                    TextField {
                        id: search
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        font.family: "Manrope"
                        font.pixelSize: 16
                        color: win.ice
                        placeholderTextColor: win.muted
                        placeholderText: "Search songs, artists or albums"
                        Accessible.name: placeholderText
                        background: null
                        selectByMouse: true
                        onAccepted: win.runSearch()
                        onTextEdited: debounce.restart()
                        onActiveFocusChanged: win.typing = activeFocus
                        Timer {
                            id: debounce
                            interval: 450
                            onTriggered: if (search.activeFocus && search.text.trim().length > 1) {
                                win.query = search.text.trim();
                                win.send("search", win.query);
                                if (win.page !== "Search") {
                                    win.go("Search");
                                    search.forceActiveFocus();
                                }
                            }
                        }
                    }
                    Act {
                        visible: search.text.length > 0
                        glyph: "x"
                        hint: "Clear search"
                        onClicked: {
                            search.clear();
                            win.go("Home");
                        }
                    }
                }
            }
            Panel {
                Layout.preferredWidth: 54
                Layout.fillHeight: true
                Act {
                    anchors.fill: parent
                    glyph: "settings-2"
                    size: 23
                    hint: "Settings"
                    chosen: win.page === "Settings"
                    onClicked: chosen ? win.back() : win.go("Settings")
                }
            }
        }
        Transport {
            id: transport
            anchors.top: header.bottom
            anchors.topMargin: win.gap
            width: parent.width
        }
        Panel {
            id: rail
            anchors.right: parent.right
            anchors.top: transport.bottom
            anchors.topMargin: win.gap
            width: 74
            height: 152
            Rectangle {
                id: indicator
                Behavior on y {
                    enabled: win.moving
                    NumberAnimation {
                        duration: 280
                        easing.type: Easing.OutCubic
                    }
                }
                x: 7
                width: 60
                height: 66
                radius: 14
                color: win.selected
                visible: win.railPage !== ""
                opacity: visible ? 1 : 0
                y: win.railPage === "Library" ? 79 : 7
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
                        hint: modelData
                        onClicked: win.go(modelData)
                        Column {
                            anchors.centerIn: parent
                            spacing: 5
                            Image {
                                anchors.horizontalCenter: parent.horizontalCenter
                                source: "qrc:/icons/" + (modelData === "Home" ? "house" : "library") + ".svg"
                                width: 22
                                height: 22
                                sourceSize: Qt.size(44, 44)
                            }
                            Ink {
                                text: modelData
                                font.pixelSize: 12
                                font.bold: true
                            }
                        }
                    }
                }
            }
        }
        Panel {
            id: body
            anchors.left: parent.left
            anchors.right: rail.left
            anchors.rightMargin: win.gap
            anchors.top: rail.top
            anchors.bottom: parent.bottom
            Loader {
                id: screen
                transform: Translate {
                    id: shift
                }
                anchors.fill: parent
                anchors.margins: win.pad
                source: win.page === "Settings" ? "Appearance.qml" : win.page === "Lyrics" ? "Lyrics.qml" : win.page === "Now" ? "NowPlaying.qml" : win.page === "Home" || win.page === "Library" ? "Browse.qml" : "Tracks.qml"
            }
        }
    }
    Dialog {
        id: dialog
        modal: true
        focus: true
        anchors.centerIn: parent
        width: 410
        padding: 22
        background: Panel {
            color: "#d90b1b3a"
            borderColor: win.track
            blurAmount: 0.8
        }
        contentItem: Column {
            spacing: 14
            Ink {
                width: parent.width
                font.bold: true
                font.pixelSize: 20
                text: win.mode === "add" ? win.selectedTrack?.title || "" : win.mode === "delete" ? "Delete “" + (win.playlist?.name || "") + "”?" : win.mode === "rename" ? "Rename playlist" : "New playlist"
            }
            TextField {
                id: input
                width: parent.width
                visible: !["add", "delete"].includes(win.mode)
                placeholderText: "Playlist name"
                placeholderTextColor: win.muted
                color: win.ice
                maximumLength: 100
                background: Rectangle {
                    radius: 10
                    color: win.inset
                    border.color: win.mint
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
                    win.send("enqueue", win.selectedTrack);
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
                spacing: 8
                Act {
                    text: "Cancel"
                    onClicked: dialog.close()
                }
                Act {
                    text: win.mode === "add" ? "New playlist" : win.mode === "delete" ? "Delete playlist" : "Save"
                    primary: true
                    enabled: win.mode === "add" || win.mode === "delete" || input.text.trim().length > 0
                    onClicked: win.mode === "add" ? win.edit("createWithSong") : win.submit()
                }
            }
        }
    }
    Panel {
        visible: win.notice !== ""
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 32
        width: Math.min(parent.width - 60, toast.implicitWidth + 36)
        height: 52
        color: "#e60b1b3a"
        z: 950
        SongMenu {
            id: songMenu
        }
        Ink {
            id: toast
            anchors.centerIn: parent
            text: win.notice
        }
        Timer {
            id: toastTimer
            interval: 5000
            onTriggered: win.notice = ""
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
            onPressed: backend.resize(win, Qt.LeftEdge)
        }
        MouseArea {
            x: parent.width - 4
            y: 6
            width: 4
            height: parent.height - 12
            cursorShape: Qt.SizeHorCursor
            onPressed: backend.resize(win, Qt.RightEdge)
        }
        MouseArea {
            x: 6
            y: parent.height - 4
            width: parent.width - 12
            height: 4
            cursorShape: Qt.SizeVerCursor
            onPressed: backend.resize(win, Qt.BottomEdge)
        }
        MouseArea {
            x: 6
            y: 0
            width: parent.width - 12
            height: 4
            cursorShape: Qt.SizeVerCursor
            onPressed: backend.resize(win, Qt.TopEdge)
        }
        MouseArea {
            x: 0
            y: 0
            width: 10
            height: 10
            cursorShape: Qt.SizeFDiagCursor
            onPressed: backend.resize(win, Qt.TopEdge | Qt.LeftEdge)
        }
        MouseArea {
            x: parent.width - 10
            y: 0
            width: 10
            height: 10
            cursorShape: Qt.SizeBDiagCursor
            onPressed: backend.resize(win, Qt.TopEdge | Qt.RightEdge)
        }
        MouseArea {
            x: 0
            y: parent.height - 10
            width: 10
            height: 10
            cursorShape: Qt.SizeBDiagCursor
            onPressed: backend.resize(win, Qt.BottomEdge | Qt.LeftEdge)
        }
        MouseArea {
            x: parent.width - 10
            y: parent.height - 10
            width: 10
            height: 10
            cursorShape: Qt.SizeFDiagCursor
            onPressed: backend.resize(win, Qt.BottomEdge | Qt.RightEdge)
        }
    }
}
