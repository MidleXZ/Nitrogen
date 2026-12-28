import QtQuick

// Fades the edges of a scrolling view where more content follows. Use it as layer.effect.
ShaderEffect {
    required property Flickable view
    property var source
    property real edge: Theme.s6
    property real reach: Math.min(0.5, edge / Math.max(height, 1))
    property vector2d ends: Qt.vector2d(view.atYBeginning ? 0 : 1, view.atYEnd ? 0 : 1)
    property vector2d ramp: Qt.vector2d(0, 1)
    fragmentShader: "qrc:/shaders/fade.frag.qsb"
}
