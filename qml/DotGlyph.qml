import QtQuick

// An icon from the shared set, drawn in lit dots for empty and error states.
ShaderEffect {
    id: art
    property string glyph: "music"
    readonly property real dpr: Screen.devicePixelRatio
    property real pitch: Math.max(3, Math.round(width / 34 * dpr))
    property vector2d resolution: Qt.vector2d(Math.max(1, Math.round(width * dpr)), Math.max(1, Math.round(height * dpr)))
    property real phase: visible && win.moving ? win.clock : 1.6
    property real inset: 0.14
    property color deep: Theme.blueDeep
    property color blue: Theme.blue
    property color mint: Theme.mint
    property var source: Image {
        source: "qrc:/icons/" + art.glyph + ".svg"
        sourceSize: Qt.size(96, 96)
    }
    Accessible.ignored: true
    fragmentShader: "qrc:/shaders/glyph.frag.qsb"
}
