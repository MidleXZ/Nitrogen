import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: tracks
    spacing: 12
    property bool collection: win.page === "Album"
    property bool list: win.page === "Playlist"
    property bool queued: win.page === "Queue"
    property bool searching: win.page === "Search"
    property bool performer: win.page === "Artist"
    property bool loading: searching ? (win.results.query !== win.query || win.results.busy) : performer ? win.artist.query !== win.artistQuery : false
    property bool busy: loading
    property bool failed: searching && !loading && win.results.failed && win.results.query === win.query
    property bool albumMissing: collection && !win.album && !!win.foundAlbum && win.foundAlbum.songId === win.selectedSong && win.foundAlbum.album === null
    property var items: collection ? (win.expanded ? win.album?.all : win.album?.songs) || [] : list ? win.playlist?.songs || [] : queued ? win.queue : searching ? (win.results.query === win.query ? win.results.songs : []) : performer ? win.artist.songs || [] : win.library.likes
    RowLayout {
        Layout.fillWidth: true
        spacing: 12
        Act {
            glyph: "arrow-left"
            hint: "Back"
            onClicked: win.back()
        }
        Art {
            visible: tracks.collection
            Layout.preferredWidth: 112
            Layout.preferredHeight: 112
            url: win.album?.songs[0]?.cover || win.album?.all[0]?.cover || ""
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 4
            Ink {
                Layout.fillWidth: true
                font.bold: true
                font.pixelSize: 24
                text: tracks.collection ? win.album?.name || (tracks.albumMissing ? "Album unavailable" : "Checking the albumâ€¦") : tracks.list ? win.playlist?.name || "" : tracks.searching ? "Results for â€œ" + win.query + "â€" : tracks.performer ? win.artistName : win.page
            }
            Ink {
                Layout.fillWidth: true
                visible: tracks.collection || tracks.loading
                color: Theme.muted
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                text: tracks.loading ? "Searchingâ€¦" : !win.album ? (tracks.albumMissing ? "This song's album couldn't be identified, so nothing was guessed or saved." : "Looking up this song's albumâ€¦") : win.album.all.length ? (win.album.songs[0]?.artist || win.album.all[0]?.artist || "") + "  Â·  " + win.album.songs.length + " saved" + (win.expanded ? " of " + win.album.all.length : "") : win.pending.includes(win.album.songs[0]?.id || "") ? "Checking the albumâ€¦" : "Show all songs is unavailable because the album could not be verified."
            }
        }
        Act {
            visible: tracks.collection && !!win.album?.all.length
            text: win.expanded ? "Saved songs" : "Show all songs"
            glyph: win.expanded ? "heart" : "list-music"
            outlined: true
            chosen: win.expanded
            onClicked: win.expanded = !win.expanded
        }
        Act {
            visible: !tracks.queued && tracks.items.length > 0
            text: "Play all"
            glyph: "play"
            primary: true
            onClicked: win.send("queue", tracks.items)
        }
    }
    ListView {
        id: rows
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        visible: !tracks.loading || tracks.items.length > 0
        model: tracks.items
        spacing: 5
        boundsBehavior: Flickable.StopAtBounds
        footer: Item {
            width: 1
            height: 12
        }
        ScrollBar.vertical: VBar {}
        Column {
            anchors.centerIn: parent
            width: Math.min(parent.width - 40, 520)
            spacing: 12
            visible: rows.count === 0
            Ink {
                anchors.horizontalCenter: parent.horizontalCenter
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                color: Theme.muted
                text: tracks.failed ? "Couldn't load songs. Check your connection and try again." : tracks.searching || tracks.performer ? "No songs returned. Check your connection or try another name." : "No songs here yet."
            }
            Act {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: !tracks.loading
                text: tracks.searching || tracks.performer ? "Retry" : "Search"
                glyph: tracks.searching || tracks.performer ? "refresh-cw" : "search"
                outlined: tracks.searching || tracks.performer
                onClicked: tracks.searching ? win.send("search", win.query) : tracks.performer ? win.artistPage(win.artistQuery, win.artistName) : win.focusSearch()
            }
        }
        delegate: Rectangle {
            id: line
            Component.onCompleted: if (win.moving && tracks.collection && win.expanded && !win.albed(modelData))
                appear.start()
            SequentialAnimation {
                id: appear
                PropertyAction {
                    target: line
                    property: "opacity"
                    value: 0
                }
                PauseAnimation {
                    duration: Math.min(line.index, 10) * 38
                }
                NumberAnimation {
                    target: line
                    property: "opacity"
                    to: 1
                    duration: 220
                    easing.type: Easing.OutCubic
                }
            }
            required property var modelData
            required property int index
            width: rows.width - 9
            height: 68
            radius: 12
            property bool current: tracks.queued ? win.playback.index === index : win.now?.id === modelData.id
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
            RowLayout {
                anchors.fill: parent
                anchors.margins: 8
                spacing: 9
                Art {
                    Layout.preferredWidth: 52
                    Layout.preferredHeight: 52
                    url: line.modelData.cover
                    pattern: line.index
                }
                Act {
                    glyph: "play"
                    hint: "Play " + line.modelData.title
                    onClicked: tracks.queued ? win.send("at", line.index) : win.send("play", line.modelData)
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 3
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        NowBars {
                            Layout.preferredWidth: 18
                            Layout.preferredHeight: 18
                            active: line.current
                            playing: win.playback.status === "Playing"
                        }
                        Ink {
                            Layout.fillWidth: true
                            text: line.modelData.title
                            font.pixelSize: 16
                            font.bold: true
                            color: line.current ? win.accent : Theme.ink
                            Behavior on color {
                                ColorAnimation {
                                    duration: win.shortMs
                                }
                            }
                            TapHandler {
                                onTapped: win.send("play", line.modelData)
                            }
                        }
                    }
                    Ink {
                        Layout.fillWidth: true
                        leftPadding: line.current ? 26 : 0
                        text: line.modelData.artist
                        color: Theme.muted
                        TapHandler {
                            onTapped: win.artistPage(line.modelData.artist, line.modelData.artist)
                        }
                    }
                }
                Ink {
                    Layout.preferredWidth: Math.min(200, rows.width * 0.18)
                    visible: !tracks.list && !tracks.collection
                    text: line.modelData.album
                    color: Theme.muted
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
                    color: Theme.muted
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
    Column {
        Layout.fillWidth: true
        Layout.fillHeight: true
        visible: tracks.loading && tracks.items.length === 0
        topPadding: 4
        spacing: 5
        Repeater {
            model: 5
            Rectangle {
                required property int index
                width: parent.width - 9
                height: 68
                radius: 12
                color: Theme.inset
                Row {
                    anchors.fill: parent
                    anchors.margins: 8
                    spacing: 10
                    Skeleton {
                        width: 52
                        height: 52
                        radius: 10
                    }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8
                        Skeleton {
                            width: Math.min(340, parent.parent.width * 0.42)
                            height: 15
                            radius: 7
                        }
                        Skeleton {
                            width: Math.min(220, parent.parent.width * 0.3)
                            height: 12
                            radius: 6
                        }
                    }
                }
            }
        }
    }
}
