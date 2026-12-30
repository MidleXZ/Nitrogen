import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

FocusScope {
    id: row
    required property var song
    required property int position
    property bool queued: false
    property bool playlist: false
    property bool numbered: false
    property bool quiet: false
    property bool dense: false
    property bool entrance: false
    property int entranceIndex: 0
    readonly property bool current: queued ? win.playback.index === position : win.now?.id === song.id
    readonly property bool playing: current && win.playback.status === "Playing"
    readonly property bool hot: pointer.hovered || activeFocus
    // Album pages already name the artist, so a numbered row needs one line.
    property string knownArtist
    property bool marked: false
    // Rows of a SortList can be dragged, and rows of a page with Picks can be selected.
    property bool sortable: false
    property var picks: null
    readonly property bool picking: !!picks?.on
    readonly property bool picked: !!picks?.set[position]
    readonly property var sorter: sortable ? ListView.view : null
    readonly property bool lifted: !!sorter && sorter.from === position
    property real slide: !sorter || sorter.from < 0 ? 0 : lifted ? sorter.held ? sorter.pull : (sorter.to - sorter.from) * height
        : position > sorter.from && position <= sorter.to ? -height : position < sorter.from && position >= sorter.to ? height : 0
    Behavior on slide { enabled: win.moving && !!row.sorter && row.sorter.from >= 0 && !(row.lifted && row.sorter.held); NumberAnimation { duration: Theme.hoverMs; easing.type: Easing.OutCubic } }
    transform: Translate { y: row.slide }
    z: lifted ? 5 : 0
    readonly property bool wide: width > 740
    readonly property bool credit: !numbered || song.artist !== knownArtist
    implicitHeight: numbered ? 52 : dense ? 56 : Theme.s16
    property bool keyControl: true
    activeFocusOnTab: true
    Accessible.role: Accessible.ListItem
    Accessible.name: song.title + ", " + song.artist
    Accessible.onPressAction: play()
    function choose(extend) { if (picks) picks.tap(position, extend) }
    function press() { picking ? choose(false) : play() }
    function play() {
        if (current) win.send("toggle")
        else if (queued) win.send("at", position)
        else win.send("play", song)
    }
    function menu() {
        const p = more.mapToItem(Overlay.overlay, more.width, more.height)
        win.showSongMenu(song, p.x, p.y)
    }
    Keys.onReturnPressed: press()
    Keys.onEnterPressed: press()
    Keys.onSpacePressed: press()
    Keys.onPressed: event => {
        if (sorter && event.modifiers & Qt.AltModifier && (event.key === Qt.Key_Up || event.key === Qt.Key_Down)) {
            sorter.step(position, event.key === Qt.Key_Up ? -1 : 1)
            event.accepted = true
        } else if (event.key === Qt.Key_Menu || (event.key === Qt.Key_F10 && event.modifiers & Qt.ShiftModifier)) {
            menu()
            event.accepted = true
        }
    }
    Component.onCompleted: if (entrance && win.moving) {
        opacity = 0;
        arrival.restart();
    }
    SequentialAnimation {
        id: arrival
        PauseAnimation { duration: Math.min(8, Math.max(0, row.entranceIndex)) * Theme.staggerMs }
        NumberAnimation { target: row; property: "opacity"; from: 0; to: 1; duration: Theme.transitionMs; easing.type: Easing.OutCubic }
    }
    Connections {
        target: win
        function onMovingChanged() {
            if (!win.moving && arrival.running) {
                arrival.stop();
                row.opacity = 1;
            }
        }
    }
    Rectangle {
        anchors.fill: parent
        radius: Theme.rButton
        color: row.lifted ? Theme.raisedSolid : row.picked || row.current ? Theme.selected : row.hot ? Theme.inset : Theme.clear
        border.width: row.activeFocus ? 2 : row.lifted ? 1 : 0
        border.color: row.activeFocus ? Theme.mint : Theme.edgeStrong
        Behavior on color { ColorAnimation { duration: win.shortMs } }
        HoverLight {
            anchors.fill: parent
            visible: opacity > 0.01
            corner: Theme.rButton
            strength: row.current ? 0.26 : 0.38
            opacity: pointer.hovered ? 1 : 0
            pointer: Qt.vector2d(pointer.point.position.x / Math.max(1, row.width), pointer.point.position.y / Math.max(1, row.height))
            Behavior on opacity { NumberAnimation { duration: win.shortMs } }
        }
        TapHandler { acceptedModifiers: Qt.NoModifier; onTapped: row.press() }
        TapHandler { enabled: !!row.picks; acceptedModifiers: Qt.ControlModifier; onTapped: row.choose(false) }
        TapHandler { enabled: !!row.picks; acceptedModifiers: Qt.ShiftModifier; onTapped: row.choose(true) }
    }
    HoverHandler { id: pointer; cursorShape: Qt.PointingHandCursor }
    TapHandler {
        acceptedButtons: Qt.RightButton
        onTapped: point => win.showSongMenu(row.song, point.scenePosition.x, point.scenePosition.y)
    }
    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Theme.s2
        anchors.rightMargin: Theme.s3
        spacing: Theme.s3
        Item {
            // Saved tracks carry a lit dot in the margin of a full track list.
            Rectangle { visible: row.marked; x: -2; anchors.verticalCenter: parent.verticalCenter; width: Theme.s1 + 1; height: width; radius: width / 2; color: Theme.mint }
            Layout.preferredHeight: row.dense || row.numbered ? 40 : 44
            Layout.preferredWidth: height
            Art {
                anchors.fill: parent
                visible: !row.numbered && !row.picking && !row.hot && !row.current
                url: visible ? row.song.cover || "" : ""
                rounding: Theme.rSmall
            }
            Ink {
                anchors.centerIn: parent
                visible: row.numbered && !row.picking && !row.hot && !row.current
                numeric: true
                color: row.marked ? Theme.mint : Theme.muted
                text: String(row.position + 1).padStart(2, "0")
            }
            Rectangle {
                anchors.centerIn: parent
                visible: row.picking
                width: 22
                height: 22
                radius: 11
                color: row.picked ? Theme.jade : Theme.clear
                border.width: row.picked ? 0 : 2
                border.color: Theme.edgeStrong
                Image { anchors.centerIn: parent; visible: row.picked; width: 14; height: 14; sourceSize: Qt.size(28, 28); source: "qrc:/icons/check.svg" }
            }
            Act {
                anchors.centerIn: parent
                visible: !row.picking && (row.hot || row.current)
                glyph: row.playing ? "pause" : "play"
                solid: row.current
                hint: row.playing ? "Pause" : "Play"
                onClicked: row.play()
            }
        }
        NowBars { active: row.current; playing: row.playing }
        Column {
            Layout.fillWidth: true
            Layout.preferredWidth: 580
            spacing: 2
            Ink {
                width: parent.width
                text: row.song.title
                font.pixelSize: Theme.cardPx
                font.bold: true
                color: row.current ? Theme.mint : row.quiet && !row.hot ? Theme.muted : Theme.ink
            }
            Ink {
                visible: !row.numbered || (row.credit && !row.wide)
                width: Math.min(implicitWidth, parent.width)
                text: row.song.artist
                color: artistHover.hovered ? Theme.ink : Theme.muted
                font.pixelSize: Theme.smallPx + 1
                TapHandler { onTapped: win.artistPage(row.song.artist, row.song.artist) }
                HoverHandler { id: artistHover; cursorShape: Qt.PointingHandCursor }
            }
        }
        Ink {
            Layout.fillWidth: true
            Layout.preferredWidth: 420
            visible: row.wide
            text: row.numbered ? (row.credit ? row.song.artist : "") : row.song.album || ""
            color: Theme.muted
        }
        MouseArea {
            id: grip
            visible: !!row.sorter && !row.picking
            opacity: row.hot || pressed ? 1 : 0
            implicitWidth: Theme.target
            implicitHeight: Theme.control
            hoverEnabled: true
            // Without this the list would scroll instead.
            preventStealing: true
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            Accessible.role: Accessible.Grip
            Accessible.name: "Drag to reorder, or press Alt with Up or Down"
            function reach(mouse) { return mapToItem(row.sorter, mouse.x, mouse.y).y }
            onPressed: mouse => row.sorter.lift(row.position, reach(mouse), row.height)
            onPositionChanged: mouse => { if (pressed) row.sorter.pointer = reach(mouse) }
            onReleased: row.sorter.drop()
            onCanceled: row.sorter.drop()
            Image { anchors.centerIn: parent; width: 18; height: 18; sourceSize: Qt.size(36, 36); source: "qrc:/icons/grip-vertical.svg"; opacity: grip.containsMouse || grip.pressed ? 1 : 0.7 }
            Tip { target: grip; label: "Drag to reorder (Alt+Up, Alt+Down)"; wanted: grip.containsMouse && !grip.pressed }
        }
        TrackActions { song: row.song; revealed: row.hot; persist: true }
        Act {
            id: more
            glyph: "ellipsis"
            hint: "More actions"
            opacity: row.hot ? 1 : 0
            onClicked: row.menu()
        }
        Act {
            visible: row.playlist || row.queued
            opacity: row.hot ? 1 : 0
            glyph: "x"
            hint: row.queued ? "Remove from queue" : "Remove from playlist"
            onClicked: row.queued ? win.send("remove", row.position) : win.send("add", {index: win.listIndex, song: row.song})
        }
        Ink {
            Layout.preferredWidth: 44
            horizontalAlignment: Text.AlignRight
            text: row.song.duration ? win.time(row.song.duration / 1000) : ""
            numeric: true
            color: Theme.muted
            font.pixelSize: Theme.smallPx
        }
    }
}
