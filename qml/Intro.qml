import QtQuick

// Opening animation: scattered dots gather into the wordmark, which then settles in the title bar.
Item {
    id: intro
    required property Item target
    signal finished()
    readonly property real dpr: Screen.devicePixelRatio
    readonly property real wide: Math.min(820, width * 0.6)
    readonly property real tall: word.implicitHeight * wide / Math.max(1, word.implicitWidth)
    readonly property rect home: Qt.rect(Math.round((width - wide) / 2), Math.round((height - tall) / 2), wide, tall)
    property real dock: 0
    property bool leaving: false
    // Any key or click goes straight to the app.
    function leave() {
        if (leaving) return
        leaving = true
        play.stop()
        out.start()
    }
    focus: true
    Component.onCompleted: forceActiveFocus()
    Keys.onPressed: event => { leave(); event.accepted = false }
    // Starts with the first frame on screen, so a slow start never eats the animation.
    FrameAnimation { running: !play.running && !intro.leaving; onTriggered: if (currentFrame > 1) play.start() }
    Connections { target: win; function onMovingChanged() { if (!win.moving) intro.finished() } }
    Rectangle { anchors.fill: parent; color: Theme.night; opacity: 1 - intro.dock }
    MouseArea { anchors.fill: parent; hoverEnabled: true; onPressed: intro.leave(); onWheel: wheel => wheel.accepted = true }
    Text {
        id: word
        visible: false
        layer.enabled: true
        layer.smooth: true
        text: "Nitrogen"
        color: "white"
        font.family: Theme.family
        font.weight: Font.Bold
        font.pixelSize: 240
        font.letterSpacing: -12
    }
    ShaderEffect {
        id: dots
        anchors.fill: parent
        property var source: word
        property real pitch: Math.max(4, Math.round(intro.wide * intro.dpr / 132))
        property vector2d resolution: Qt.vector2d(Math.round(width * intro.dpr), Math.round(height * intro.dpr))
        property vector4d home: Qt.vector4d(intro.home.x * intro.dpr, intro.home.y * intro.dpr, intro.home.width * intro.dpr, intro.home.height * intro.dpr)
        property color blue: Theme.blue
        property color mint: Theme.mint
        property color jade: Theme.jade
        property color ink: Theme.ink
        property real time: 0
        property real glint: -0.4
        fragmentShader: "qrc:/shaders/intro.frag.qsb"
        opacity: 1 - Math.max(0, (intro.dock - 0.72) / 0.28)
        readonly property point end: intro.target.mapToItem(intro, intro.target.width / 2, intro.target.height / 2)
        readonly property real small: 1 + (intro.target.width / intro.home.width - 1) * intro.dock
        transform: [
            Scale { origin.x: intro.width / 2; origin.y: intro.height / 2; xScale: dots.small; yScale: dots.small },
            Translate { x: (dots.end.x - intro.width / 2) * intro.dock; y: (dots.end.y - intro.height / 2) * intro.dock }
        ]
    }
    Binding { target: intro.target; property: "opacity"; value: Math.max(0, (intro.dock - 0.72) / 0.28) }
    SequentialAnimation {
        id: play
        NumberAnimation { target: dots; property: "time"; from: 0; to: 1; duration: 1150 }
        NumberAnimation { target: dots; property: "glint"; from: -0.3; to: 1.5; duration: 480; easing.type: Easing.InOutSine }
        ScriptAction { script: intro.leave() }
    }
    SequentialAnimation {
        id: out
        NumberAnimation { target: intro; property: "dock"; to: 1; duration: 520; easing.type: Easing.InOutCubic }
        ScriptAction { script: intro.finished() }
    }
}
