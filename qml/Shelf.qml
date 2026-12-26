import QtQuick
import QtQuick.Layouts

Column {
    id: shelf
    required property string title
    property var items: []
    property bool albums: false
    property bool loading: false
    spacing: Theme.s1
    width: parent.width
    visible: items.length > 0 || loading
    readonly property int columns: Theme.columns(width)
    readonly property real tile: (width + Theme.s4) / columns - Theme.s4
    RowLayout {
        width: parent.width
        SectionTitle { Layout.fillWidth: true; text: shelf.title }
        Act {
            visible: !shelf.albums
            glyph: "refresh-cw"
            hint: "Refresh recommendations"
            enabled: !win.feed.busy
            onClicked: win.send("discover")
        }
        Act {
            glyph: "chevron-left"
            visible: strip.count > shelf.columns
            enabled: !strip.atXBeginning
            hint: "Scroll left"
            onClicked: strip.move(-1)
        }
        Act {
            glyph: "chevron-right"
            visible: strip.count > shelf.columns
            enabled: !strip.atXEnd
            hint: "Scroll right"
            onClicked: strip.move(1)
        }
    }
    Row {
        visible: shelf.loading && !strip.count
        spacing: Theme.s4
        Repeater {
            model: parent.visible ? shelf.columns : 0
            Skeleton { width: shelf.tile; height: width; radius: Theme.rCard }
        }
    }
    ListView {
        id: strip
        width: parent.width
        visible: count > 0
        height: shelf.tile + (shelf.albums ? 108 : 76)
        model: shelf.items
        orientation: ListView.Horizontal
        boundsBehavior: Flickable.StopAtBounds
        snapMode: ListView.SnapToItem
        clip: true
        spacing: Theme.s4
        readonly property real stride: shelf.tile + spacing
        function move(delta) {
            cancelFlick()
            slide.stop()
            slide.to = Math.max(0, Math.min(contentWidth - width, (Math.round(contentX / stride) + delta) * stride))
            slide.start()
        }
        NumberAnimation { id: slide; target: strip; property: "contentX"; duration: win.moving ? Theme.transitionMs : 0; easing.type: Easing.OutCubic }
        onMovementStarted: slide.stop()
        Timer { id: settle; interval: Theme.hoverMs; onTriggered: strip.move(0) }
        WheelHandler {
            enabled: strip.contentWidth > strip.width + 1
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => {
                const delta = event.pixelDelta.x || event.pixelDelta.y || event.angleDelta.x || event.angleDelta.y
                if ((strip.atXBeginning && delta > 0) || (strip.atXEnd && delta < 0)) {
                    event.accepted = false
                    return
                }
                slide.stop()
                strip.cancelFlick()
                strip.contentX = Math.max(0, Math.min(strip.contentWidth - strip.width, strip.contentX - delta))
                settle.restart()
                event.accepted = true
            }
        }
        delegate: ReleaseCard {
            id: tile
            required property var modelData
            required property int index
            width: shelf.tile
            stacked: shelf.albums
            song: stacked ? modelData.songs[0] : modelData
            title: stacked ? modelData.name : song.title
            subtitle: song.artist
            detail: stacked ? win.savedCount(modelData) : ""
            cover: song.cover || ""
            onOpened: stacked ? win.openAlbum(modelData, art) : win.send("play", song)
            onPlay: stacked ? win.send("queue", modelData.songs) : win.send("play", song)
            onActiveFocusChanged: if (activeFocus) strip.positionViewAtIndex(index, ListView.Contain)
            hasTools: !stacked
            tools: TrackActions { song: tile.song }
        }
    }
}
