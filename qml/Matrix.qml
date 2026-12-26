import QtQuick

ShaderEffect {
    property int mode: 0
    property color blue: Theme.blue
    property color mint: Theme.mint
    property real phase: mode === 0 && visible && win.moving ? win.clock : 0
    property real pitch: Math.max(3, Math.round((mode === 2 ? width / 38 : 5) * Screen.devicePixelRatio))
    property real radius: mode === 1 ? resolution.y / 2 : 1
    property vector2d pointer: Qt.vector2d(0.5, 0.5)
    property vector2d resolution: Qt.vector2d(Math.round(width * Screen.devicePixelRatio), Math.round(height * Screen.devicePixelRatio))
    fragmentShader: "qrc:/shaders/matrix.frag.qsb"
}
