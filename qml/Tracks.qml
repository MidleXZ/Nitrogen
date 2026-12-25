import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts

// Album, playlist, queue, liked songs and artist track lists.
ColumnLayout {
    id: tracks
    spacing: Theme.s4
    property alias view: rows
    property bool collection: win.page === "Album"
    property bool list: win.page === "Playlist"
    property bool queued: win.page === "Queue"
    property bool performer: win.page === "Artist"
    property bool loading: performer ? win.artist.query !== win.artistQuery : false
    property bool albumMissing: collection && !win.album && !!win.foundAlbum && win.foundAlbum.songId === win.selectedSong && win.foundAlbum.album === null
    property var items: collection ? (win.expanded ? win.album?.all : win.album?.songs) || [] : list ? win.playlist?.songs || [] : queued ? win.queue : performer ? win.artist.songs || [] : win.library.likes
    readonly property real collapse: collection ? Math.max(0, Math.min(1, rows.contentY / 150)) : 0
    readonly property string pageTitle: collection ? (win.album?.name || (albumMissing ? "Album unavailable" : "Checking the album…")) : list ? (win.playlist?.name || "") : performer ? win.artistName : win.page
    readonly property string albumArtist: win.album ? (win.album.songs[0]?.artist || win.album.all?.[0]?.artist || "") : ""
    readonly property string albumNote: !win.album ? (albumMissing ? "This song's album couldn't be identified, so nothing was guessed or saved." : "Looking up this song's album…") : win.album.all.length ? win.savedCount(win.album) : win.pending.includes(win.album.songs[0]?.id || "") ? "Checking the album…" : "Show all songs is unavailable because the album could not be verified."

    // Keep navigation visible while the album header scrolls away.
    RowLayout {
        Layout.fillWidth: true
        spacing: Theme.s3
        Act {
            glyph: "arrow-left"
            hint: "Back"
            onClicked: win.back()
        }
        ColumnLayout {
            visible: !tracks.collection
            Layout.fillWidth: true
            spacing: 2
            Ink {
                Layout.fillWidth: true
                font.bold: true
                font.pixelSize: Theme.titlePx
                text: tracks.pageTitle
            }
            Ink {
                Layout.fillWidth: true
                visible: text.length > 0
                color: Theme.muted
                font.pixelSize: Theme.smallPx
                text: tracks.list ? tracks.items.length + (tracks.items.length === 1 ? " track" : " tracks") : tracks.queued ? tracks.items.length + (tracks.items.length === 1 ? " track in the queue" : " tracks in the queue") : tracks.performer ? "Artist  ·  " + tracks.items.length + (tracks.items.length === 1 ? " song" : " songs") : tracks.items.length + (tracks.items.length === 1 ? " song" : " songs")
            }
        }
        Ink {
            visible: tracks.collection
            Layout.fillWidth: true
            opacity: tracks.collapse
            text: tracks.pageTitle
            font.pixelSize: Theme.sectionPx
            font.bold: true
        }
        Act {
            visible: tracks.queued && tracks.items.length > 0
            text: "Clear queue"
            glyph: "trash-2"
            outlined: true
            hint: "Stop playback and clear the queue"
            onClicked: win.clearQueue()
        }
        Act {
            visible: !tracks.collection && !tracks.queued && tracks.items.length > 0
            text: "Play all"
            glyph: "play"
            primary: true
            hint: tracks.list ? "Play this playlist" : tracks.collection ? "Play these songs" : tracks.performer ? "Play these songs" : "Play liked songs"
            onClicked: win.send("queue", tracks.items)
        }
    }
    Item {
        id: rowsWrap
        Layout.fillWidth: true
        Layout.fillHeight: true
        ListView {
            id: rows
            anchors.fill: parent
            clip: true
            visible: !tracks.loading || tracks.items.length > 0
            layer.enabled: visible && contentHeight > height + 1
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: rowsMask
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1
            }
        model: tracks.items
        spacing: 4
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: VBar {}
        header: Item {
            width: rows.width
            visible: tracks.collection
            height: tracks.collection && albumLoader.item ? albumLoader.item.height : 0
            Loader {
                id: albumLoader
                active: tracks.collection
                sourceComponent: Component {
                    Item {
                        id: albumHead
                        width: rows.width - 9
                        height: Math.max(artBox.height, headText.height) + Theme.s6
                    // The large album cover shrinks and fades as the list scrolls up.
                    Item {
                        id: artBox
                        width: 176
                        height: 176
                        scale: 1 - tracks.collapse * 0.4
                        opacity: 1 - tracks.collapse * 0.55
                        transformOrigin: Item.TopLeft
                        Art {
                            id: albumArt
                            anchors.fill: parent
                            rounding: Theme.rCard
                            url: win.album?.songs[0]?.cover || win.album?.all?.[0]?.cover || ""
                            pattern: 0
                        }
                    }
                    Column {
                        id: headText
                        anchors.left: artBox.right
                        anchors.leftMargin: Theme.s6
                        anchors.right: parent.right
                        y: Math.max(0, (artBox.height - height) / 2)
                        spacing: Theme.s2
                        Row {
                            spacing: Theme.s2
                            Rectangle {
                                width: 8
                                height: 8
                                radius: 4
                                color: Theme.mint
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Ink {
                                text: "ALBUM"
                                color: Theme.mint
                                font.pixelSize: Theme.smallPx
                                font.bold: true
                                font.letterSpacing: 1.2
                            }
                        }
                        Ink {
                            width: parent.width
                            text: tracks.pageTitle
                            font.pixelSize: Theme.titlePx
                            font.bold: true
                            wrapMode: Text.Wrap
                            elide: Text.ElideNone
                            maximumLineCount: 2
                        }
                        Ink {
                            width: parent.width
                            visible: tracks.albumArtist.length > 0
                            text: tracks.albumArtist
                            color: Theme.ink
                            font.pixelSize: Theme.cardPx
                            font.bold: true
                        }
                        Ink {
                            width: parent.width
                            text: tracks.albumNote
                            color: Theme.muted
                            font.pixelSize: Theme.smallPx
                            wrapMode: Text.Wrap
                            elide: Text.ElideNone
                        }
                        Row {
                            spacing: Theme.s3
                            Act {
                                visible: tracks.collection && !!win.album?.all.length
                                text: win.expanded ? "Saved songs" : "Show all songs"
                                glyph: win.expanded ? "heart" : "list-music"
                                outlined: true
                                chosen: win.expanded
                                hint: win.expanded ? "Show only saved songs" : "Show every song on this album"
                                onClicked: win.expanded = !win.expanded
                            }
                            Act {
                                visible: tracks.items.length > 0
                                text: "Play all"
                                glyph: "play"
                                primary: true
                                onClicked: win.send("queue", tracks.items)
                            }
                        }
                    }
                }
            }
            }
        }
        footer: Item {
            width: 1
            height: Theme.s6
        }
        // Empty and error state
        Item {
            anchors.centerIn: parent
            width: Math.min(parent.width - Theme.s8, 460)
            height: emptyCard.height
            visible: rows.count === 0 && !tracks.loading
            Card {
                id: emptyCard
                width: parent.width
                height: emptyCol.height + Theme.s8
                radius: Theme.rCard
                shadowed: false
                Column {
                    id: emptyCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: Theme.s4
                    spacing: Theme.s3
                    Ink {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.Wrap
                        elide: Text.ElideNone
                        color: Theme.muted
                        text: tracks.performer ? "No songs returned. Check your connection or try another name." : tracks.queued ? "The queue is empty." : tracks.collection ? "No songs here yet." : tracks.list ? "This playlist is empty. Add songs from a song menu." : "No liked songs yet. Tap the heart on a song to keep it here."
                    }
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: Theme.s2
                        Act {
                            visible: tracks.performer
                            text: "Retry"
                            glyph: "refresh-cw"
                            outlined: true
                            onClicked: win.artistPage(win.artistQuery, win.artistName)
                        }
                        Act {
                            text: tracks.performer ? "Search" : tracks.queued ? "Search songs" : "Find songs"
                            glyph: "search"
                            primary: !tracks.performer
                            outlined: tracks.performer
                            onClicked: win.focusSearch()
                        }
                    }
                }
            }
        }
        delegate: Rectangle {
            id: line
            required property var modelData
            required property int index
            width: rows.width - 9
            height: 64
            radius: Theme.rButton
            property bool current: tracks.queued ? win.playback.index === index : win.now?.id === modelData.id
            property bool playing: win.playback.status === "Playing"
            color: current ? Theme.selected : mouse.hovered ? Theme.inset : Theme.clear
            Behavior on color {
                ColorAnimation {
                    duration: win.shortMs
                }
            }
            HoverHandler {
                id: mouse
            }
            TapHandler {
                acceptedButtons: Qt.RightButton
                onTapped: (eventPoint) => win.showSongMenu(line.modelData, eventPoint.scenePosition.x, eventPoint.scenePosition.y)
            }
            Rectangle {
                visible: line.current
                width: 3
                height: parent.height - Theme.s4
                radius: 2
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.mint
            }
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Theme.s3
                anchors.rightMargin: Theme.s2
                spacing: Theme.s3
                Art {
                    Layout.preferredWidth: 46
                    Layout.preferredHeight: 46
                    rounding: Theme.rButton
                    url: line.modelData.cover || ""
                    pattern: line.index + 1
                }
                Act {
                    glyph: tracks.queued && line.current && line.playing ? "pause" : "play"
                    hint: tracks.queued && line.current ? (line.playing ? "Pause" : "Resume") : "Play " + line.modelData.title
                    onClicked: tracks.queued ? (line.current ? win.send("toggle") : win.send("at", line.index)) : win.send("play", line.modelData)
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Theme.s2
                        NowBars {
                            visible: line.current
                            Layout.preferredWidth: 16
                            Layout.preferredHeight: 16
                            active: line.current
                            playing: line.playing
                        }
                        Ink {
                            Layout.fillWidth: true
                            text: line.modelData.title
                            font.pixelSize: Theme.cardPx
                            font.bold: true
                            color: line.current ? win.accent : Theme.ink
                            Behavior on color {
                                ColorAnimation {
                                    duration: win.shortMs
                                }
                            }
                            TapHandler {
                                onTapped: tracks.queued ? (line.current ? win.send("toggle") : win.send("at", line.index)) : win.send("play", line.modelData)
                            }
                        }
                    }
                    Ink {
                        Layout.fillWidth: true
                        text: line.modelData.artist
                        color: Theme.muted
                        font.pixelSize: Theme.smallPx
                        TapHandler {
                            onTapped: win.artistPage(line.modelData.artist, line.modelData.artist)
                        }
                    }
                }
                Ink {
                    Layout.preferredWidth: Math.min(200, rows.width * 0.18)
                    visible: !tracks.list && !tracks.collection && !tracks.queued && !tracks.performer
                    text: line.modelData.album || ""
                    color: Theme.muted
                    font.pixelSize: Theme.smallPx
                }
                Ink {
                    visible: tracks.collection && win.expanded && win.albed(line.modelData)
                    text: "In Alb's"
                    color: Theme.mint
                    font.pixelSize: 12
                    font.bold: true
                }
                Ink {
                    text: line.modelData.duration ? win.time(line.modelData.duration / 1000) : ""
                    numeric: true
                    color: Theme.muted
                    font.pixelSize: Theme.smallPx
                }
                TrackActions {
                    song: line.modelData
                }
                Act {
                    id: more
                    visible: !tracks.list
                    glyph: "ellipsis"
                    hint: "More actions"
                    onClicked: {
                        const p = more.mapToItem(Overlay.overlay, more.width, more.height);
                        win.showSongMenu(line.modelData, p.x, p.y);
                    }
                }
                Act {
                    visible: tracks.list
                    glyph: "arrow-up"
                    hint: "Move song up"
                    enabled: line.index > 0
                    onClicked: win.send("moveSong", {
                        index: win.listIndex,
                        from: line.index,
                        to: line.index - 1
                    })
                }
                Act {
                    visible: tracks.list
                    glyph: "arrow-down"
                    hint: "Move song down"
                    enabled: line.index + 1 < rows.count
                    onClicked: win.send("moveSong", {
                        index: win.listIndex,
                        from: line.index,
                        to: line.index + 1
                    })
                }
                Act {
                    visible: tracks.list || tracks.queued
                    glyph: "x"
                    hint: "Remove song"
                    onClicked: tracks.queued ? win.send("remove", line.index) : win.send("add", {
                        index: win.listIndex,
                        song: line.modelData
                    })
                }
            }
        }
        }
        Rectangle {
            id: rowsMask
            anchors.fill: parent
            visible: false
            layer.enabled: true
            gradient: Gradient {
                GradientStop {
                    position: 0
                    color: rows.atYBeginning ? "#ffffff" : "transparent"
                }
                GradientStop {
                    position: 0.08
                    color: "#ffffff"
                }
                GradientStop {
                    position: 1 - Math.min(0.5, Theme.s6 / Math.max(1, rowsMask.height))
                    color: "#ffffff"
                }
                GradientStop {
                    position: 1
                    color: rows.atYEnd ? "#ffffff" : "transparent"
                }
            }
        }
        // Loading skeleton
        Column {
            anchors.fill: parent
        visible: tracks.loading && tracks.items.length === 0
        spacing: Theme.s2
        Repeater {
            model: 6
            Rectangle {
                required property int index
                width: parent.width - 9
                height: 64
                radius: Theme.rButton
                color: Theme.inset
                Row {
                    anchors.fill: parent
                    anchors.margins: Theme.s2
                    spacing: Theme.s3
                    Skeleton {
                        width: 46
                        height: 46
                        radius: Theme.rButton
                    }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.s2
                        Skeleton {
                            width: Math.min(340, parent.parent.width * 0.42)
                            height: 14
                            radius: 7
                        }
                        Skeleton {
                            width: Math.min(220, parent.parent.width * 0.3)
                            height: 11
                            radius: 5
                        }
                    }
                }
            }
        }
    }
    }
}
