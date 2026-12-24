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
    property bool busy: searching ? (win.results.query !== win.query || win.results.busy) : performer && win.artist.query !== win.artistQuery
    property var items: collection ? (win.expanded ? win.album?.all : win.album?.songs) || [] : list ? win.playlist?.songs || [] : queued ? win.queue : searching ? (win.results.query === win.query ? win.results.songs : []) : performer ? win.artist.songs || [] : win.library.likes
    RowLayout {
        Layout.fillWidth: true
        Act {
            glyph: "arrow-left"
            hint: "Back"
            onClicked: win.back()
        }
        Art {
            visible: tracks.collection
            Layout.preferredWidth: 116
            Layout.preferredHeight: 116
            url: win.album?.songs[0]?.cover || ""
        }
        ColumnLayout {
            Layout.fillWidth: true
            Ink {
                Layout.fillWidth: true
                font.bold: true
                font.pixelSize: 24
                text: tracks.collection ? win.album?.name || "Album removed" : tracks.list ? win.playlist?.name || "" : tracks.searching ? "Results for “" + win.query + "”" : tracks.performer ? win.artistName : win.page
            }
            Ink {
                Layout.fillWidth: true
                visible: tracks.collection || tracks.busy
                color: win.muted
                wrapMode: Text.Wrap
                text: tracks.busy ? "Searching…" : !win.album ? "" : win.album.all.length ? win.album.songs[0].artist + "  ·  " + win.album.songs.length + " saved" : win.pending.includes(win.album.songs[0].id) ? "Checking the album…" : "Show all songs is unavailable because the album could not be verified."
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
            spacing: 12
            visible: rows.count === 0
            Ink {
                anchors.horizontalCenter: parent.horizontalCenter
                color: win.muted
                text: tracks.busy ? "Finding songs…" : tracks.searching || tracks.performer ? "No songs returned. Check your connection or try another name." : "No songs here yet."
            }
            Act {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: !tracks.busy
                text: tracks.searching || tracks.performer ? "Try again" : "Search"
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
            color: current ? win.selected : mouse.hovered ? win.inset : win.clear
            HoverHandler {
                id: mouse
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
                            color: line.current ? win.accent : win.ice
                            TapHandler {
                                onTapped: win.send("play", line.modelData)
                            }
                        }
                    }
                    Ink {
                        Layout.fillWidth: true
                        leftPadding: line.current ? 26 : 0
                        text: line.modelData.artist
                        color: win.muted
                        TapHandler {
                            onTapped: win.artistPage(line.modelData.artist, line.modelData.artist)
                        }
                    }
                }
                Ink {
                    Layout.preferredWidth: Math.min(200, rows.width * 0.18)
                    visible: !tracks.list && !tracks.collection
                    text: line.modelData.album
                    color: win.muted
                }
                Ink {
                    text: line.modelData.duration ? win.time(line.modelData.duration / 1000) : ""
                    color: win.muted
                }
                TrackActions {
                    song: line.modelData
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
}
