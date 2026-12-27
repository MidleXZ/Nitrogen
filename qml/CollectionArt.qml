import QtQuick
import QtQuick.Effects

Item {
    id: collection
    property bool likes: false
    property var songs: []
    property real rounding: width > 88 ? Theme.rCard : Theme.rSmall
    readonly property var covers: (songs || []).filter(s => !!s.cover).slice(0, 4).map(s => s.cover)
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
    // An empty playlist gets a picture of its own.
    Rectangle {
        anchors.fill: parent
        visible: !collection.likes && !collection.covers.length
        color: Theme.night
        DotGlyph { anchors.fill: parent; glyph: "list-music"; inset: 0.24 }
    }
    Grid {
        visible: !collection.likes && collection.covers.length > 0
        columns: 2
        Repeater {
            model: collection.likes || !collection.covers.length ? 0 : 4
            Item {
                required property int index
                width: Math.ceil(collection.width / 2)
                height: width
                readonly property bool full: index < collection.covers.length
                Rectangle { anchors.fill: parent; color: (parent.index + (parent.index > 1 ? 1 : 0)) % 2 ? Theme.surface : Theme.night }
                Image {
                    id: tile
                    anchors.fill: parent
                    visible: parent.full
                    source: collection.covers[parent.index % collection.covers.length] || ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize: Qt.size(Math.ceil(width * Screen.devicePixelRatio), Math.ceil(height * Screen.devicePixelRatio))
                }
                Loading { busy: tile.status === Image.Loading }
                // Short lists finish the mosaic with their own covers seen in dots.
                Echo {
                    anchors.fill: parent
                    visible: !parent.full
                    url: visible ? collection.covers[parent.index % collection.covers.length] : ""
                    shape: 2
                    pitch: Math.max(3, Math.round(width * dpr / 22))
                    phase: 0
                    sound: 0
                }
            }
        }
    }
}
