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
            if (win.moving && oldPicture.source.toString() !== "")
                fade.restart();
            else
                oldPicture.source = source;
        }
        NumberAnimation {
            id: fade
            target: picture
            property: "opacity"
            from: 0
            to: 1
            duration: win.pageMs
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
