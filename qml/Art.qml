import QtQuick
import QtQuick.Effects

Item {
    id: art
    property string url
    property real rounding: width >= 88 ? Theme.rCard : Theme.rButton
    property int pattern: 0
    readonly property int pixels: Math.max(32, Math.min(1024, Math.ceil(width * Screen.devicePixelRatio / 32) * 32))
    property bool loaded: picture.status === Image.Ready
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
    Field {
        anchors.fill: parent
        visible: !art.loaded
        kind: (art.pattern + 4) % 15
        animated: false
        tint: Theme.blueJade[art.pattern % Theme.blueJade.length][1]
    }
    Image {
        anchors.centerIn: parent
        width: parent.width * 0.39
        height: width
        sourceSize: Qt.size(128, 128)
        source: "qrc:/icons/disc-3.svg"
        visible: !art.loaded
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
}
