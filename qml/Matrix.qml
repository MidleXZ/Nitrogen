import QtQuick

// Small dotted pictures: 1 seek fill, 2 heart, 4 record, 5 volume swell, 6 heart of Liked Songs.
ShaderEffect {
    property int mode: 1
    property real level: 0
    property real phase: 0
    // Middle and half size of the heart in device pixels.
    property vector4d spot: Qt.vector4d(0, 0, 1, 1)
    property color blue: Theme.blue
    property color mint: Theme.mint
    property real pitch: Math.max(3, Math.round((mode === 2 ? width / 38 : mode === 4 ? Math.max(2.5, width / 44) : mode === 5 ? 4 : 6) * Screen.devicePixelRatio))
    property real radius: mode === 1 ? resolution.y / 2 : 1
    property vector2d resolution: Qt.vector2d(Math.round(width * Screen.devicePixelRatio), Math.round(height * Screen.devicePixelRatio))
    fragmentShader: "qrc:/shaders/matrix.frag.qsb"
}
