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
    readonly property bool checking: collection && !win.album && !missing
    readonly property bool saved: !!win.album?.songs.length
    readonly property bool canExpand: collection && saved && !!win.album?.all.length
    readonly property bool smart: list && !!win.playlist?.rule
    // What the pin and playlist menu works on.
    readonly property var entry: list ? { kind: "playlist", index: win.listIndex, title: pageTitle, data: win.playlist } : liked ? { kind: "liked", title: "Liked Songs" }
        : collection && saved && !win.album.key.startsWith("found:") ? { kind: "album", title: win.album.name, data: win.album } : null
    readonly property alias picks: picks
    readonly property bool findable: (list || liked || queued) && items.length > 0
    readonly property string needle: findable ? find.needle : ""
    // Positions of the rows that match, or null when every row shows.
    readonly property var places: needle ? items.map((s, i) => i).filter(i => find.matches(items[i])) : null
    onItemsChanged: picks.clear()
    Picks { id: picks; places: tracks.places }
    readonly property string subject: win.page + "|" + win.albumKey + "|" + win.selectedSong + "|" + win.listIndex + "|" + win.artistQuery
    onSubjectChanged: { find.clear(); picks.clear() }
    readonly property var items: collection ? (win.expanded && win.album?.all.length ? win.album.all : win.album?.songs || []) :
                                 list ? win.playlist?.songs || [] : queued ? win.queue : performer ? win.artist.songs || [] : win.library.likes
    readonly property string pageTitle: collection ? (win.album?.name || (missing ? "Album unavailable" : "Checking the album…")) :
                                        list ? win.playlist?.name || "Playlist" : performer ? win.artistName : win.page
    readonly property string kind: smart ? "Smart playlist" : collection ? "Album" : list || liked ? "Playlist" : performer ? (win.artistQuery.includes("|") ? "Genre" : "Artist") : "Queue"
    readonly property string countText: items.length + (items.length === 1 ? " track" : " tracks")
    readonly property string artist: collection ? win.album?.songs[0]?.artist || win.album?.all[0]?.artist || "" : ""
    readonly property string note: loading ? "Finding songs…" : !collection ? countText : !win.album ? (missing ? "This track’s release couldn’t be verified." : "Looking up this release…") :
        win.album.all.length ? (saved ? win.savedCount(win.album) : countText) :
        win.pending.includes(win.album.songs[0]?.id || "") ? "Checking the album…" : "Show all songs is unavailable because this release couldn’t be verified."
    readonly property string length: {
        const known = items.filter(s => s.duration > 0)
        if (!known.length || known.length !== items.length) return ""
        const minutes = Math.round(known.reduce((sum, s) => sum + s.duration, 0) / 60000)
        return minutes < 60 ? minutes + " min" : Math.floor(minutes / 60) + " hr " + minutes % 60 + " min"
    }
    readonly property string cover: (collection ? win.album?.songs[0]?.cover || win.album?.all[0]?.cover : items.find(s => !!s.cover)?.cover) || ""
    // Rows keep a readable measure. The cover's light takes the open side.
    readonly property real measure: Math.min(rows.width - Theme.s3, 1180)
    readonly property real collapsed: Math.min(1, Math.max(0, (rows.contentY - rows.originY - Theme.s12) / 100))
    // One heartbeat for the covers and the dots behind them.
    property real beat: 0
    NumberAnimation on beat {
        id: pulse
        from: 0
        to: 1
        duration: 2600
        loops: Animation.Infinite
        running: tracks.liked && tracks.collapsed < 1 && win.moving && win.seen
        onRunningChanged: if (!running) tracks.beat = 0
    }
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
            Layout.rightMargin: Theme.s3
        Layout.preferredHeight: Theme.titleLine
        spacing: Theme.s3
        Act { Layout.leftMargin: -Theme.s2; glyph: "arrow-left"; hint: "Back"; onClicked: win.back() }
        Ink {
            Layout.fillWidth: true
            font.pixelSize: tracks.queued ? Theme.titlePx : Theme.sectionPx
            font.bold: true
            text: tracks.pageTitle
            opacity: tracks.queued ? 1 : Math.max(0, (tracks.collapsed - 0.55) / 0.45)
        }
        Find { id: find; visible: tracks.findable; Layout.preferredWidth: win.width < 1200 ? 180 : 240; placeholderText: tracks.queued ? "Find in queue" : tracks.liked ? "Find in Liked Songs" : "Find in playlist" }
        Act { visible: tracks.queued && tracks.items.length > 0; glyph: "list-checks"; hint: "Select songs"; chosen: picks.on; onClicked: picks.on ? picks.clear() : picks.open = true }
        Act { visible: tracks.queued && tracks.items.length > 0; glyph: "save"; hint: "Save queue as playlist"; onClicked: win.saveQueue() }
        ShowSongs { visible: tracks.canExpand && tracks.collapsed > 0.8 }
        PlayAll { visible: !tracks.queued && tracks.collapsed > 0.8 && tracks.items.length > 0 }
        Ink { visible: tracks.queued; text: tracks.countText; numeric: true; color: Theme.muted }
        Act { visible: tracks.queued && tracks.items.length; text: "Clear queue"; glyph: "trash-2"; outlined: true; pill: true; onClicked: win.clearQueue() }
    }
    Item {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Echo {
            readonly property real scrolled: Math.round(rows.contentY - rows.originY)
            readonly property real start: Math.round(parent.width * (parent.width > 1300 ? 0.40 : 0.46))
            readonly property real above: win.bodyTop + parent.y
            readonly property real tail: parent.width > 1300 ? parent.height * 0.86 : rows.headerItem ? rows.headerItem.height : 0
            visible: url !== "" && scrolled < tail
            x: start
            y: -above - scrolled
            width: win.width - win.gap - start
            height: above + tail
            url: tracks.queued ? win.now?.cover || "" : tracks.liked ? "" : tracks.cover
            place: Qt.point(win.gap + start, -scrolled)
            reach: Math.max(width, height) * 1.04
            light: 0.85 * (1 - 0.6 * tracks.collapsed)
        }
        Matrix {
            readonly property Item heart: rows.headerItem?.heartItem || null
            readonly property real above: win.bodyTop + parent.y
            readonly property real scrolled: Math.round(rows.contentY - rows.originY)
            readonly property real dpr: Screen.devicePixelRatio
            mode: 6
            visible: tracks.liked && !!heart?.width && scrolled < heart.height + Theme.s16
            x: -win.gap
            y: -above - scrolled
            width: win.width
            height: heart ? above + heart.height * 1.5 : 0
            pitch: win.pitch
            phase: tracks.beat
            opacity: 1 - 0.7 * tracks.collapsed
            spot: heart ? Qt.vector4d((win.gap + heart.x + heart.width / 2) * dpr, (above + heart.y + heart.height / 2) * dpr, heart.width / 2 * dpr, heart.height / 2 * dpr) : Qt.vector4d(0, 0, 1, 1)
        }
        SortList {
            id: rows
            anchors.fill: parent
            collection: tracks.subject
            rows: tracks.places ? tracks.places.map(i => tracks.items[i]) : tracks.items
            onSorted: (from, to) => win.send(tracks.queued ? "moveQueue" : "moveSong", tracks.queued ? { from, to } : { index: win.listIndex, from, to })
            header: Item {
                id: head
                property alias coverItem: release
                property alias heartItem: hearts
                width: rows.width - Theme.s3
                height: tracks.queued ? 0 : Math.max(tracks.liked ? hearts.height : box.height, info.height) + Theme.s6
                visible: !tracks.queued
                Loader {
                    id: hearts
                    active: tracks.liked
                    x: Math.round(tracks.measure - width - Theme.s6)
                    opacity: 1 - tracks.collapsed * 0.65
                    sourceComponent: HeartCovers {
                        step: Math.round(Math.max(44, Math.min(66, win.height * 0.056)))
                        songs: tracks.items
                        beat: tracks.beat
                    }
                }
                Item {
                    id: box
                    visible: !tracks.liked
                    width: tracks.liked ? 0 : Math.round(Math.max(184, Math.min(320, win.height * 0.28)))
                    height: width
                    opacity: 1 - tracks.collapsed * 0.65
                    RectangularShadow {
                        anchors.fill: parent
                        radius: tracks.performer ? width / 2 : Theme.rCard
                        blur: Theme.s12
                        offset: Qt.vector2d(0, Theme.s3)
                        color: Theme.shadowDeep
                        opacity: win.coverFlying ? 0 : 1
                    }
                    Art {
                        id: release
                        anchors.fill: parent
                        visible: tracks.collection || tracks.performer
                        opacity: win.coverFlying ? 0 : 1
                        rounding: tracks.performer ? width / 2 : Theme.rCard
                        url: tracks.cover
                        busy: tracks.loading || tracks.checking
                    }
                    Loader {
                        anchors.fill: parent
                        active: tracks.list
                        sourceComponent: CollectionArt { songs: tracks.items; cover: win.playlist?.cover || "" }
                    }
                }
                Column {
                    id: info
                    anchors.left: box.right
                    anchors.leftMargin: tracks.liked ? 0 : win.width > 1500 ? Theme.s12 : Theme.s8
                    width: tracks.liked ? hearts.x - Theme.s6 : Math.min(700, (head.width - box.width) * 0.74)
                    y: Math.max(0, (head.height - Theme.s6 - height) / 2)
                    spacing: Theme.s2
                    Ink { text: tracks.kind; color: Theme.mint; font.bold: true }
                    Ink {
                        width: parent.width
                        text: tracks.pageTitle
                        font.pixelSize: tracks.liked ? 64 : Theme.heroPx
                        font.bold: true
                        font.letterSpacing: tracks.liked ? -2 : -1
                        lineHeightMode: Text.FixedHeight
                        lineHeight: tracks.liked ? 72 : Theme.displayLine
                        maximumLineCount: 2
                        wrapMode: Text.Wrap
                    }
                    Ink {
                        width: parent.width
                        font.pixelSize: Theme.cardPx
                        text: [tracks.artist, tracks.note, tracks.length].filter(Boolean).join("  ·  ")
                        numeric: true
                        color: Theme.muted
                        wrapMode: Text.Wrap
                    }
                    Item { width: 1; height: Theme.s2 }
                    Row {
                        spacing: Theme.s2
                        PlayAll { visible: tracks.items.length > 0; height: 44 }
                        ShowSongs { visible: tracks.canExpand; height: 44 }
                        Act { visible: tracks.items.length > 0 && !tracks.performer; height: 44; pill: true; glyph: "list-checks"; hint: "Select songs"; chosen: picks.on; onClicked: picks.on ? picks.clear() : picks.open = true }
                        Act { id: more; visible: !!tracks.entry; height: 44; pill: true; glyph: "ellipsis"; hint: "More actions"; onClicked: listMenu.get().openFor(tracks.entry, more) }
                    }
                }
            }
            delegate: SongRow {
                id: track
                required property var modelData
                required property int index
                width: tracks.measure
                position: tracks.places ? tracks.places[index] ?? index : index
                song: modelData
                numbered: tracks.collection
                queued: tracks.queued
                playlist: tracks.list && !tracks.smart
                sortable: (playlist || queued) && !tracks.places
                picks: tracks.performer ? null : tracks.picks
                knownArtist: tracks.artist
                marked: tracks.collection && win.expanded && win.albed(modelData)
                quiet: tracks.canExpand && win.expanded && !win.albed(modelData)
                entrance: tracks.collection
                entranceIndex: index
            }
            footer: Column {
                width: tracks.measure
                Repeater {
                    model: tracks.loading || tracks.checking ? 6 : 0
                    SkeletonRow { width: parent.width; numbered: tracks.collection }
                }
                StateMessage {
                    width: parent.width
                    visible: (!tracks.items.length || !!tracks.places && !tracks.places.length) && !tracks.loading && (!tracks.collection || tracks.missing)
                    height: implicitHeight
                    centered: tracks.queued
                    art: tracks.performer ? "audio-lines" : tracks.queued ? "list-music" : tracks.list || tracks.liked ? "music" : "disc-3"
                    title: tracks.places ? "Nothing here matches “" + find.text.trim() + "”" : tracks.smart ? "Nothing here yet" : tracks.performer ? "No songs found" : tracks.queued ? "Your queue is empty" : tracks.liked ? "No liked songs yet" : tracks.list ? "This playlist is empty" : "This album couldn’t be found"
                    message: tracks.places ? "Search everywhere instead, or clear the field above." : tracks.smart ? "This playlist fills itself as you listen and like songs." : tracks.performer ? "Check your connection and try again." : tracks.queued ? "Songs you play or add next wait here." : tracks.liked ? "Press the heart on a song to keep it here." :
                             tracks.list ? "Open the menu on a song and choose this playlist." : "Search for a different recording of the song."
                    action: tracks.performer ? "Retry" : "Find songs"
                    glyph: tracks.performer ? "refresh-cw" : "search"
                    onTriggered: tracks.performer ? win.artistPage(win.artistQuery, win.artistName) : tracks.places ? win.previewSearch(find.text.trim()) : win.focusSearch()
                }
                Item { width: 1; height: Theme.s16 }
            }
        }
        SelectBar {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Theme.s6
            picks: tracks.picks
            songs: tracks.items
            queued: tracks.queued
            likes: tracks.liked
            list: tracks.list && !tracks.smart ? win.listIndex : -1
        }
    }
}
