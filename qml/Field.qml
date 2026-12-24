import QtQuick

ShaderEffect {
    property int kind: 0
    property bool animated: true
    property color tint: prefs.tint
    Behavior on tint {
        ColorAnimation {
            duration: win.moving ? 500 : 0
        }
    }
    property real phase: animated ? win.clock : 3.1 + kind * 0.2
    property real strength: prefs.strength
    property real dots: prefs.dots
    property real sound: animated && win.moving ? win.energy : 0
    property vector2d resolution: Qt.vector2d(width, height)
    fragmentShader: "qrc:/shaders/field.frag.qsb"
}
