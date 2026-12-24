import QtQuick
import QtQuick.Layouts

Column {
    id: shelf
    required property string title
    property var items: []
    property string kind: "songs"
    property string message
    property string symbol: "disc-3"
    property bool loading: false
    property bool retry: false
    property bool failed: false
    spacing: 12
    width: parent.width
    RowLayout {
        width: parent.width
        Ink {
            text: shelf.title
            font.pixelSize: 23
            font.bold: true
            Layout.fillWidth: true
        }
        Act {
            glyph: "refresh-cw"
            visible: shelf.retry
            hint: "Refresh recommendations"
            onClicked: win.send("discover")
        }
        Act {
            glyph: "chevron-left"
            visible: strip.contentWidth > strip.width + 1
            enabled: !strip.atXBeginning
            hint: "Scroll left"
            onClicked: strip.flick(1600, 0)
        }
        Act {
            glyph: "chevron-right"
            visible: strip.contentWidth > strip.width + 1
            enabled: !strip.atXEnd
            hint: "Scroll right"
            onClicked: strip.flick(-1600, 0)
        }
    }
    Rectangle {
        width: parent.width
        height: 64
        radius: 14
        color: Theme.inset
        visible: !shelf.items.length && !shelf.loading
        RowLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 12
            Image {
                source: "qrc:/icons/" + shelf.symbol + ".svg"
                sourceSize: Qt.size(44, 44)
                Layout.preferredWidth: 22
                Layout.preferredHeight: 22
            }
            Ink {
                Layout.fillWidth: true
                text: shelf.failed && shelf.retry ? "Couldn't load recommendations. Check your connection and try again." : shelf.message
                color: Theme.muted
            }
            Act {
                text: shelf.failed && shelf.retry ? "Retry" : shelf.retry ? "Try again" : "Search"
                outlined: shelf.failed || shelf.retry
                onClicked: shelf.retry ? win.send("discover") : win.focusSearch()
            }
        }
    }
    Row {
        visible: shelf.loading && !shelf.items.length
        spacing: 16
        Repeater {
            model: 4
            Column {
                required property int index
                spacing: 9
                width: Math.max(120, (shelf.width - 48) / 4)
                Skeleton {
                    width: parent.width
                    height: width
                    radius: 14
                }
                Skeleton {
                    width: parent.width * 0.72
                    height: 15
                    radius: 7
                }
                Skeleton {
                    width: parent.width * 0.46
                    height: 12
                    radius: 6
                }
            }
        }
    }
    ListView {
        id: strip
        visible: count > 0
        orientation: ListView.Horizontal
        width: parent.width
        property int cols: Math.max(3, Math.floor((width + 16) / 198))
        property real tile: (width - (cols - 1) * 16) / cols
        height: shelf.kind === "genres" ? 104 : tile + (shelf.kind === "songs" ? 98 : 60)
        spacing: 16
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: shelf.items
        delegate: Item {
            id: card
            required property var modelData
            required property int index
            property bool album: shelf.kind === "albums"
            property bool genre: shelf.kind === "genres"
            property var song: album ? modelData.songs[0] : modelData
            width: strip.tile
            height: strip.height
            TapHandler {
                acceptedButtons: Qt.RightButton
                enabled: !card.genre && !card.album && !!card.song
                onTapped: (eventPoint) => win.showSongMenu(card.song, eventPoint.scenePosition.x, eventPoint.scenePosition.y)
            }
            Art {
                id: cover
                width: parent.width
                height: width
                visible: !card.genre
                url: card.song?.cover || ""
                pattern: card.index
            }
            Rectangle {
                visible: card.genre
                anchors.fill: parent
                radius: 14
                color: Theme.inset
                Field {
                    anchors.fill: parent
                    kind: card.index % 15
                    tint: Theme.swatches[card.index % Theme.swatches.length]
                    animated: false
                }
                Rectangle {
                    anchors.fill: parent
                    color: Theme.scrim
                }
                Ink {
                    anchors.left: parent.left
                    anchors.leftMargin: 14
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 14
                    text: card.genre ? card.modelData[0] : ""
                    font.pixelSize: 20
                    font.bold: true
                }
            }
            Column {
                visible: !card.genre
                width: parent.width
                y: cover.height + 9
                spacing: 3
                Ink {
                    width: parent.width
                    text: card.album ? card.modelData.name : card.song?.title || ""
                    font.pixelSize: 16
                    font.bold: true
                }
                Ink {
                    width: parent.width
                    color: Theme.muted
                    text: card.song?.artist || ""
                }
            }
            Act {
                id: hit
                width: parent.width
                height: card.genre ? parent.height : cover.height + 56
                hint: card.genre ? card.modelData[0] : card.album ? card.modelData.name : "Play " + card.song.title
                onClicked: {
                    if (card.genre)
                        win.artistPage(card.modelData.slice(1).join("|"), card.modelData[0]);
                    else if (card.album)
                        win.openAlbum(card.modelData, cover);
                    else
                        win.send("play", card.song);
                }
                Image {
                    visible: !card.genre && !card.album && hit.hovered
                    anchors.centerIn: parent
                    source: "qrc:/icons/circle-play.svg"
                    width: 44
                    height: 44
                    sourceSize: Qt.size(88, 88)
                }
            }
            TrackActions {
                visible: !card.genre && !card.album
                song: card.song
                anchors.bottom: parent.bottom
            }
        }
    }
}
