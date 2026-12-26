import QtQuick

// Small dotted pictures: 1 seek fill, 2 heart, 4 record.
ShaderEffect {
    property int mode: 1
    property color blue: Theme.blue
    property color mint: Theme.mint
    property real pitch: Math.max(3, Math.round((mode === 2 ? width / 38 : mode === 4 ? Math.max(2.5, width / 44) : 6) * Screen.devicePixelRatio))
    property real radius: mode === 1 ? resolution.y / 2 : 1
    property vector2d resolution: Qt.vector2d(Math.round(width * Screen.devicePixelRatio), Math.round(height * Screen.devicePixelRatio))
    fragmentShader: "qrc:/shaders/matrix.frag.qsb"
}
