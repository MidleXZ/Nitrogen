import QtQuick

// Rounds the corners of a layer. Use it as layer.effect.
ShaderEffect {
    property var source
    property real corner: Theme.rCard
    property real radius: corner * Screen.devicePixelRatio
    property vector2d resolution: Qt.vector2d(width, height).times(Screen.devicePixelRatio)
    property vector2d crop: Qt.vector2d(1, 1)
    property real pitch: 1
    property real progress: 1
    fragmentShader: "qrc:/shaders/sleeve.frag.qsb"
}
