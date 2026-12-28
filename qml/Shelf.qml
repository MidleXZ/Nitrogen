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
    // The cards stay when the list changes. Building them again would stall the page while recommendations arrive.
    property var shown: []
    onItemsChanged: {
        while (rows.count > items.length) rows.remove(rows.count - 1)
        shown = items
        while (rows.count < items.length) rows.append({})
    }
    ListModel { id: rows }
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
            // As tall as the cards that replace it.
            Item {
                width: shelf.tile
                height: width + (shelf.albums ? 108 : 76)
                Skeleton { width: parent.width; height: width; rounding: Theme.rCard; shape: Skeleton.Record }
                Skeleton { y: shelf.tile + Theme.s3; width: parent.width * 0.7; height: 14 }
                Skeleton { y: shelf.tile + Theme.s8; width: parent.width * 0.42; height: 11 }
            }
        }
    }
    ListView {
        id: strip
        width: parent.width
        visible: count > 0
        height: shelf.tile + (shelf.albums ? 108 : 76)
        model: rows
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
            required property int index
            readonly property var entry: shelf.shown[index]
            width: shelf.tile
            stacked: shelf.albums
            song: stacked ? entry.songs[0] : entry
            title: stacked ? entry.name : song.title
            subtitle: song.artist
            detail: stacked ? win.savedCount(entry) : ""
            cover: song.cover || ""
            onOpened: stacked ? win.openAlbum(entry, art) : win.send("play", song)
            onPlay: stacked ? win.send("queue", entry.songs) : win.send("play", song)
            onActiveFocusChanged: if (activeFocus) strip.positionViewAtIndex(index, ListView.Contain)
            tools: stacked ? null : actions
            Component { id: actions; TrackActions { song: tile.song } }
        }
    }
}
