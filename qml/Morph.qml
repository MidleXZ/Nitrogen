import QtQuick

// Play and pause trade places in dots. At rest it is the plain icon.
ShaderEffect {
    id: morph
    property bool playing: false
    property real turn: playing ? 1 : 0
    Behavior on turn { enabled: win.moving; NumberAnimation { duration: Theme.pageMs; easing.type: Easing.InOutSine } }
    property real pitch: Math.max(2, Math.round(width / 9 * Screen.devicePixelRatio))
    property vector2d resolution: Qt.vector2d(width * Screen.devicePixelRatio, height * Screen.devicePixelRatio)
    property var before: Image { source: "qrc:/icons/play-on.svg"; sourceSize: Qt.size(48, 48) }
    property var after: Image { source: "qrc:/icons/pause-on.svg"; sourceSize: Qt.size(48, 48) }
    Accessible.ignored: true
    fragmentShader: "qrc:/shaders/morph.frag.qsb"
}
