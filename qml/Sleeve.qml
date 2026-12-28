import QtQuick

// One picture with round corners, cropped to its frame and drawn in a single pass.
ShaderEffect {
    id: sleeve
    property string url
    property int pixels: 64
    property real corner: 0
    // Below 1 the picture grows out of dots.
    property real progress: 1
    readonly property alias status: picture.status
    readonly property bool filled: picture.implicitWidth > 0
    readonly property real dpr: Screen.devicePixelRatio
    property var source: picture
    property real radius: corner * dpr
    property real pitch: Math.max(3, Math.round(Math.min(9, width / 26) * dpr))
    property vector2d resolution: Qt.vector2d(Math.max(1, Math.round(width * dpr)), Math.max(1, Math.round(height * dpr)))
    property vector2d crop: {
        const shape = picture.implicitWidth / Math.max(1, picture.implicitHeight), frame = width / Math.max(1, height);
        return shape > frame ? Qt.vector2d(frame / shape, 1) : Qt.vector2d(1, shape / frame);
    }
    visible: filled
    fragmentShader: "qrc:/shaders/sleeve.frag.qsb"
    Image {
        id: picture
        visible: false
        asynchronous: true
        retainWhileLoading: true
        source: Theme.picture(sleeve.url)
        sourceSize: Qt.size(sleeve.pixels, sleeve.pixels)
    }
}
