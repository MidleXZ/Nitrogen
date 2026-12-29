import QtQuick

Item {
    id: collection
    property bool likes: false
    property bool beating: true
    property var songs: []
    // The listener's own choice: a dotted scene or a picture. Empty shows the songs' covers.
    property string cover
    readonly property int scene: cover.startsWith("scene:") ? Math.max(0, Math.min(14, Number(cover.slice(6)) || 0)) : -1
    property real rounding: width > 88 ? Theme.rCard : Theme.rSmall
    readonly property var covers: (songs || []).filter(s => !!s.cover).slice(0, 4).map(s => s.cover)
    layer.enabled: true
    layer.effect: Round { corner: collection.rounding }
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: Theme.blueDeep }
            GradientStop { position: 1; color: collection.likes ? Theme.jade : Theme.selectedSolid }
        }
        Matrix {
            id: heart
            anchors.fill: parent
            mode: 2
            visible: collection.likes
            blue: Theme.ink
            NumberAnimation on phase {
                from: 0
                to: 1
                duration: 2600
                loops: Animation.Infinite
                running: heart.visible && collection.beating && win.moving && win.seen
                onRunningChanged: if (!running) heart.phase = 0
            }
        }
    }
    Loader {
        anchors.fill: parent
        active: collection.scene >= 0
        sourceComponent: Field {
            kind: collection.scene
            tint: Theme.blueJade[collection.scene][1]
            animated: false
            pitch: Math.max(3, Math.round(Math.max(3, collection.width / 46) * dpr))
        }
    }
    Image {
        anchors.fill: parent
        visible: collection.cover !== "" && collection.scene < 0
        source: visible ? Theme.picture(collection.cover) : ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        sourceSize: Qt.size(Math.ceil(width * Screen.devicePixelRatio), Math.ceil(height * Screen.devicePixelRatio))
    }
    // An empty playlist gets a picture of its own.
    Rectangle {
        anchors.fill: parent
        visible: !collection.likes && !collection.cover && !collection.covers.length
        color: Theme.night
        DotGlyph { anchors.fill: parent; glyph: "list-music"; inset: 0.24 }
    }
    Grid {
        visible: !collection.likes && !collection.cover && collection.covers.length > 0
        columns: 2
        Repeater {
            model: collection.likes || collection.cover || !collection.covers.length ? 0 : 4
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
                    source: Theme.picture(collection.covers[parent.index % collection.covers.length])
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
