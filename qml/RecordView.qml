import QtQuick
import QtQuick.Effects

// A turntable for the playing song. Drag the record to seek.
Item {
    id: deck
    property string url
    readonly property bool playing: win.playback.status === "Playing"
    readonly property real length: win.playback.duration || 0
    // One full turn by hand moves the song this many seconds.
    readonly property real perTurn: 12
    property real turn: 0
    property real wanted: -1
    readonly property real at: wanted >= 0 ? wanted : win.playback.position || 0
    readonly property point hub: Qt.point(width * 0.455, height * 0.53)
    Accessible.role: Accessible.Slider
    Accessible.name: "Record. Drag to seek"
    ShaderEffect {
        anchors.fill: parent
        readonly property real dpr: Screen.devicePixelRatio
        property real pitch: Math.max(3, Math.round(Math.min(win.pitch, width / 74 * dpr)))
        property vector2d resolution: Qt.vector2d(Math.round(width * dpr), Math.round(height * dpr))
        property real turn: deck.turn
        property real progress: deck.length ? Math.min(1, deck.at / deck.length) : 0
        property real arm: win.now ? 1 : 0
        property real sound: win.moving ? win.energy : 0
        property color deep: Theme.blueDeep
        property color blue: Theme.blue
        property color mint: Theme.mint
        property color ink: Theme.ink
        property color base: Theme.base
        Behavior on arm { enabled: win.moving; NumberAnimation { duration: 900; easing.type: Easing.InOutCubic } }
        fragmentShader: "qrc:/shaders/record.frag.qsb"
    }
    Art {
        width: Math.round(parent.width * 0.31)
        height: width
        x: deck.hub.x - width / 2
        y: deck.hub.y - height / 2
        rounding: width / 2
        url: deck.url
        rotation: deck.turn * 180 / Math.PI
        Rectangle { anchors.centerIn: parent; width: Math.max(8, parent.width * 0.075); height: width; radius: width / 2; color: Theme.base; border.width: 1; border.color: Theme.edgeStrong }
    }
    FrameAnimation {
        running: deck.visible && win.moving && deck.playing && !hand.pressed
        onTriggered: deck.turn = (deck.turn + Math.min(frameTime, 0.05) * 2.1) % (Math.PI * 2)
    }
    MouseArea {
        id: hand
        anchors.fill: parent
        enabled: deck.length > 0
        cursorShape: enabled && onDisc(mouseX, mouseY) ? pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor : Qt.ArrowCursor
        hoverEnabled: true
        property real last: 0
        function onDisc(x, y) { return Math.hypot(x - deck.hub.x, y - deck.hub.y) < deck.width * 0.445 }
        function angle(m) { return Math.atan2(m.y - deck.hub.y, m.x - deck.hub.x) }
        onPressed: mouse => {
            if (!onDisc(mouse.x, mouse.y)) { mouse.accepted = false; return }
            last = angle(mouse)
            deck.wanted = win.playback.position || 0
        }
        onPositionChanged: mouse => {
            if (!pressed) return
            let step = angle(mouse) - last
            step -= Math.round(step / (Math.PI * 2)) * Math.PI * 2
            last = angle(mouse)
            deck.turn += step
            deck.wanted = Math.max(0, Math.min(deck.length - 0.5, deck.wanted + step / (Math.PI * 2) * deck.perTurn))
        }
        onReleased: { win.send("seek", deck.wanted); settle.restart() }
        onCanceled: deck.wanted = -1
    }
    Timer { id: settle; interval: 200; onTriggered: if (!hand.pressed) deck.wanted = -1 }
    Rectangle {
        visible: hand.pressed
        width: clock.implicitWidth + Theme.s6
        height: Theme.s8
        radius: height / 2
        color: Theme.bubble
        border.width: 1
        border.color: Theme.edgeStrong
        x: deck.hub.x - width / 2
        y: deck.hub.y - height / 2
        Ink { id: clock; anchors.centerIn: parent; numeric: true; font.bold: true; text: win.time(deck.at) + " / " + win.time(deck.length) }
    }
}
