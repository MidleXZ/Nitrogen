import QtQuick
import QtQuick.Effects

Item {
    id: collection
    property bool likes: false
    property var songs: []
    property real rounding: width > 88 ? Theme.rCard : Theme.rSmall
    readonly property var covers: songs.filter(s => !!s.cover).slice(0, 4).map(s => s.cover)
    layer.enabled: true
    layer.effect: MultiEffect {
        maskEnabled: true
        maskSource: clipper
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1
    }
    Rectangle { id: clipper; anchors.fill: parent; visible: false; layer.enabled: true; radius: collection.rounding }
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: Theme.blueDeep }
            GradientStop { position: 1; color: collection.likes ? Theme.jade : Theme.selectedSolid }
        }
        Matrix { anchors.fill: parent; mode: 2; visible: collection.likes; blue: Theme.ink }
    }
    Grid {
        visible: !collection.likes
        columns: 2
        Repeater {
            model: collection.likes ? 0 : 4
            Item {
                required property int index
                width: Math.ceil(collection.width / 2)
                height: width
                Image {
                    anchors.fill: parent
                    source: collection.covers[index] || ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize: Qt.size(width * Screen.devicePixelRatio, height * Screen.devicePixelRatio)
                }
                Field { anchors.fill: parent; visible: !collection.covers[index]; kind: 3 + index; animated: false }
            }
        }
    }
}
