import QtQuick

// Projects cover art onto the window's dot lattice. The sleeve itself stays untouched.
ShaderEffect {
    id: echo
    property string url
    property int shape: 0
    property point place: Qt.point(0, 0)
    property real reach: width
    property real light: 0.9
    property real tall: 0
    property real blend: 1
    property int formMs: Theme.pageMs * 2
    readonly property real dpr: Screen.devicePixelRatio
    property real pitch: win.pitch
    property real phase: visible && win.moving && prefs.animateBackground ? win.clock : 12
    property real sound: win.moving ? win.energy : 0
    property vector2d resolution: Qt.vector2d(Math.max(1, Math.round(width * dpr)), Math.max(1, Math.round(height * dpr)))
    property vector2d origin: Qt.vector2d(Math.round(place.x * dpr), Math.round(place.y * dpr))
    property vector2d centre: Qt.vector2d(width / 2 * dpr, height / 2 * dpr)
    property real span: Math.max(1, reach * dpr)
    property color deep: Theme.blueDeep
    property color blue: Theme.blue
    property color mint: Theme.mint
    property var before: past
    property var after: current
    Accessible.ignored: true
    opacity: current.status === Image.Ready || past.status === Image.Ready ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: win.moving ? Theme.pageMs : 0 } }
    fragmentShader: "qrc:/shaders/echo.frag.qsb"
    Image { id: past; visible: false; sourceSize: Qt.size(192, 192); asynchronous: true }
    Image {
        id: current
        visible: false
        source: Theme.picture(echo.url)
        sourceSize: Qt.size(192, 192)
        asynchronous: true
        retainWhileLoading: true
        onStatusChanged: if (status === Image.Ready) {
            if (win.moving && past.status === Image.Ready) turn.restart()
            else { echo.blend = 1; past.source = source }
        }
    }
    NumberAnimation {
        id: turn
        target: echo
        property: "blend"
        from: 0
        to: 1
        duration: echo.formMs
        easing.type: Easing.InOutSine
        onFinished: past.source = current.source
    }
}
