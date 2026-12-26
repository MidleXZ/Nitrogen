import QtQuick

// Ordered dot light that follows the pointer across a control's own surface.
ShaderEffect {
    id: light
    property color tint: Theme.mint
    property real strength: 0.42
    property real corner: Theme.rButton
    property vector2d pointer: Qt.vector2d(0.5, 0.5)
    property vector2d resolution: Qt.vector2d(Math.round(width * Screen.devicePixelRatio), Math.round(height * Screen.devicePixelRatio))
    property real radius: corner * Screen.devicePixelRatio
    property real pitch: win.pitch
    property real reach: 150 * Screen.devicePixelRatio
    Accessible.ignored: true
    fragmentShader: "qrc:/shaders/hover.frag.qsb"
}
