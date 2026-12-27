import QtQuick
import QtQuick.Effects

Item {
    id: art
    property string url
    property real rounding: width >= 88 ? Theme.rCard : Theme.rButton
    readonly property int pixels: Math.max(32, Math.min(1024, Math.ceil(width * Screen.devicePixelRatio / 32) * 32))
    property bool loaded: picture.status === Image.Ready
    // Set while the page is still finding out which cover belongs here.
    property bool busy: false
    readonly property bool waiting: busy || picture.status === Image.Loading
    layer.enabled: true
    layer.effect: MultiEffect {
        maskEnabled: true
        maskSource: cutout
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1
    }
    Rectangle {
        id: cutout
        anchors.fill: parent
        radius: art.rounding
        visible: false
        layer.enabled: true
    }
    Rectangle {
        anchors.fill: parent
        visible: !art.loaded
        gradient: Gradient {
            GradientStop { position: 0; color: Theme.surface }
            GradientStop { position: 1; color: Theme.night }
        }
        Matrix { anchors.fill: parent; mode: 4; visible: !art.waiting }
    }
    Image {
        id: oldPicture
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        sourceSize: Qt.size(art.pixels, art.pixels)
    }
    Image {
        id: picture
        onStatusChanged: if (status === Image.Ready) {
            if (win.moving && oldPicture.source.toString() !== "" && oldPicture.source !== source) {
                turn = 0;
                fade.restart();
            }
            else
                oldPicture.source = source;
        }
        // The next cover grows out of dots over the one before.
        property real turn: 1
        layer.enabled: fade.running
        layer.effect: ShaderEffect {
            property real progress: picture.turn
            property real pitch: Math.max(3, Math.round(Math.min(9, art.width / 26) * Screen.devicePixelRatio))
            property vector2d resolution: Qt.vector2d(Math.max(1, Math.round(width * Screen.devicePixelRatio)), Math.max(1, Math.round(height * Screen.devicePixelRatio)))
            fragmentShader: "qrc:/shaders/dissolve.frag.qsb"
        }
        NumberAnimation {
            id: fade
            target: picture
            property: "turn"
            from: 0
            to: 1
            duration: win.moving ? Math.round(Theme.pageMs * (art.width > 160 ? 2 : 1.3)) : 0
            onFinished: oldPicture.source = picture.source
        }
        onSourceChanged: if (source.toString() === "")
            oldPicture.source = "";
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        source: art.url
        asynchronous: true
        sourceSize: Qt.size(art.pixels, art.pixels)
        retainWhileLoading: true
        cache: true
    }
    // A cover that replaces another one fades over it instead.
    Loading {
        busy: art.waiting && oldPicture.status !== Image.Ready
        shape: art.rounding * 2 >= art.width ? Skeleton.Rings : art.width >= 88 ? Skeleton.Record : Skeleton.Plain
    }
}
