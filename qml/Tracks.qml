import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Effects

ColumnLayout {
    id: tracks
    property alias view: rows
    property Item coverItem: rows.headerItem?.coverItem || null
    readonly property bool collection: win.page === "Album"
    readonly property bool list: win.page === "Playlist"
    readonly property bool liked: win.page === "Liked Songs"
    readonly property bool queued: win.page === "Queue"
    readonly property bool performer: win.page === "Artist"
    readonly property bool loading: performer && win.artist.query !== win.artistQuery
    readonly property bool missing: collection && !win.album && win.foundAlbum?.songId === win.selectedSong
    readonly property bool saved: !!win.album?.songs.length
    readonly property bool canExpand: collection && saved && !!win.album?.all.length
    readonly property var items: collection ? (win.expanded && win.album?.all.length ? win.album.all : win.album?.songs || []) :
                                 list ? win.playlist?.songs || [] : queued ? win.queue : performer ? win.artist.songs || [] : win.library.likes
    readonly property string pageTitle: collection ? (win.album?.name || (missing ? "Album unavailable" : "Checking the album…")) :
                                        list ? win.playlist?.name || "Playlist" : performer ? win.artistName : win.page
    readonly property string kind: collection ? "Album" : list || liked ? "Playlist" : performer ? (win.artistQuery.includes("|") ? "Genre" : "Artist") : "Queue"
    readonly property string countText: items.length + (items.length === 1 ? " track" : " tracks")
    readonly property string artist: collection ? win.album?.songs[0]?.artist || win.album?.all[0]?.artist || "" : ""
    readonly property string note: !collection ? countText : !win.album ? (missing ? "This track’s release couldn’t be verified." : "Looking up this release…") :
        win.album.all.length ? (saved ? win.savedCount(win.album) : countText) :
        win.pending.includes(win.album.songs[0]?.id || "") ? "Checking the album…" : "Show all songs is unavailable because this release couldn’t be verified."
    readonly property real collapsed: Math.min(1, Math.max(0, (rows.contentY - rows.originY - Theme.s12) / 100))
    spacing: Theme.s2

    function toggleSongs() {
        win.expanded = !win.expanded
        Qt.callLater(rows.positionViewAtBeginning)
    }
    onWidthChanged: Qt.callLater(rows.positionViewAtBeginning)
    component ShowSongs: Act {
        text: win.expanded ? "Show saved only" : "Show all songs"
        glyph: win.expanded ? "disc-3" : "list-music"
        outlined: true
        pill: true
        onClicked: tracks.toggleSongs()
    }
    component PlayAll: Act {
        text: "Play all"
        glyph: "play"
        primary: true
        pill: true
        enabled: tracks.items.length > 0
        onClicked: win.send("queue", tracks.items)
    }
    RowLayout {
        Layout.fillWidth: true
        Layout.preferredHeight: Theme.titleLine
        spacing: Theme.s3
        Act { glyph: "arrow-left"; text: !tracks.queued && tracks.collapsed < 0.15 ? "Back" : ""; hint: "Back"; onClicked: win.back() }
        Ink {
            Layout.fillWidth: true
            font.pixelSize: tracks.queued ? Theme.titlePx : Theme.sectionPx
            font.bold: true
            text: tracks.pageTitle
            opacity: tracks.queued ? 1 : Math.max(0, (tracks.collapsed - 0.55) / 0.45)
        }
        ShowSongs { visible: tracks.canExpand && tracks.collapsed > 0.8 }
        PlayAll { visible: !tracks.queued && tracks.collapsed > 0.8 && tracks.items.length > 0 }
        Ink { visible: tracks.queued; text: tracks.countText; numeric: true; color: Theme.muted }
        Act { visible: tracks.queued && tracks.items.length; text: "Clear queue"; glyph: "trash-2"; outlined: true; pill: true; onClicked: win.clearQueue() }
    }
    Item {
        Layout.fillWidth: true
        Layout.fillHeight: true
        EdgeMask { id: mask; view: rows }
        ListView {
            id: rows
            anchors.fill: parent
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: VBar {}
            layer.enabled: contentHeight > height
            layer.effect: MultiEffect { maskEnabled: true; maskSource: mask; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
            model: tracks.items
            header: Item {
                id: head
                property alias coverItem: release
                width: rows.width - Theme.s3
                height: tracks.queued ? 0 : Math.max(box.height, info.height) + Theme.s6
                visible: !tracks.queued
                Item {
                    id: box
                    width: Math.round(Math.max(176, Math.min(280, win.height * 0.245)))
                    height: width
                    opacity: 1 - tracks.collapsed * 0.65
                    Art {
                        id: release
                        anchors.fill: parent
                        visible: tracks.collection || tracks.performer
                        rounding: tracks.performer ? width / 2 : Theme.rCard
                        url: (tracks.collection ? win.album?.songs[0]?.cover || win.album?.all[0]?.cover : tracks.items[0]?.cover) || ""
                    }
                    Loader {
                        anchors.fill: parent
                        active: tracks.list || tracks.liked
                        sourceComponent: CollectionArt { likes: tracks.liked; songs: tracks.items }
                    }
                }
                Column {
                    id: info
                    anchors.left: box.right
                    anchors.leftMargin: Theme.s8
                    width: Math.min(840, head.width - box.width - Theme.s8)
                    y: Math.max(0, (box.height - height) / 2)
                    spacing: Theme.s2
                    Ink { text: tracks.kind; color: Theme.mint; font.bold: true }
                    Ink {
                        width: parent.width
                        text: tracks.pageTitle
                        font.pixelSize: Theme.heroPx
                        font.bold: true
                        maximumLineCount: 2
                        wrapMode: Text.Wrap
                    }
                    Ink {
                        width: parent.width
                        text: [tracks.artist, tracks.note].filter(Boolean).join("  ·  ")
                        numeric: true
                        color: Theme.muted
                        wrapMode: Text.Wrap
                    }
                    Row {
                        spacing: Theme.s2
                        PlayAll { visible: tracks.items.length > 0 }
                        ShowSongs { visible: tracks.canExpand }
                        Act { visible: tracks.list; glyph: "pencil"; hint: "Rename playlist"; onClicked: win.edit("rename", win.listIndex) }
                    }
                }
            }
            delegate: SongRow {
                id: track
                required property var modelData
                required property int index
                width: rows.width - Theme.s3
                position: index
                song: modelData
                numbered: tracks.collection
                queued: tracks.queued
                playlist: tracks.list
                quiet: tracks.canExpand && win.expanded && !win.albed(modelData)
                Component.onCompleted: if (win.moving && tracks.collection) { opacity = 0; reveal.start() }
                SequentialAnimation {
                    id: reveal
                    PauseAnimation { duration: Math.min(8, index) * 22 }
                    ParallelAnimation {
                        NumberAnimation { target: track; property: "opacity"; from: 0; to: 1; duration: Theme.transitionMs }
                    }
                }
            }
            footer: Column {
                width: rows.width - Theme.s3
                spacing: Theme.s3
                Repeater {
                    model: tracks.loading || (tracks.collection && !win.album && !tracks.missing) ? 4 : 0
                    Skeleton { width: parent.width; height: Theme.s12 }
                }
                StateMessage {
                    width: parent.width
                    visible: !tracks.items.length && !tracks.loading && (!tracks.collection || tracks.missing)
                    message: tracks.performer ? "No songs found. Check your connection." : tracks.queued ? "Your queue is empty." :
                             tracks.liked ? "Use the heart to keep your favorite songs here." : tracks.list ? "Add songs from their playlist menu." : "Search for a different recording."
                    action: tracks.performer ? "Retry" : "Find songs"
                    glyph: tracks.performer ? "refresh-cw" : "search"
                    onTriggered: tracks.performer ? win.artistPage(win.artistQuery, win.artistName) : win.focusSearch()
                }
                Item { width: 1; height: Theme.s16 }
            }
        }
    }
}
