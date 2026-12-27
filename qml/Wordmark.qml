import QtQuick

// Text in round dots, from blue through light jade to jade. The name of the app by default.
ShaderEffect {
    id: mark
    property string text: "Nitrogen"
    property real size: 26
    readonly property real dpr: Screen.devicePixelRatio
    property real pitch: Math.max(2, Math.round(size / 15 * dpr))
    property vector2d resolution: Qt.vector2d(Math.max(1, Math.round(width * dpr)), Math.max(1, Math.round(height * dpr)))
    property color blue: Theme.blue
    property color mint: Theme.mint
    property color jade: Theme.jade
    property color ink: Theme.ink
    property real glint: -1
    property var source: word
    implicitWidth: Math.ceil(word.implicitWidth)
    implicitHeight: Math.ceil(word.implicitHeight)
    Accessible.role: Accessible.StaticText
    Accessible.name: text
    fragmentShader: "qrc:/shaders/wordmark.frag.qsb"
    Text {
        id: word
        visible: false
        layer.enabled: true
        layer.smooth: true
        layer.textureSize: Qt.size(Math.max(1, Math.round(width * mark.dpr * 1.5)), Math.max(1, Math.round(height * mark.dpr * 1.5)))
        text: mark.text
        color: "white"
        font.family: Theme.family
        font.weight: Font.Bold
        font.pixelSize: mark.size
        font.letterSpacing: -mark.size * 0.05
        font.features: ({ "tnum": 1 })
    }
}
