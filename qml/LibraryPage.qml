import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Library: playlists strip and the saved albums shelf.
Flickable {
    id: scroll
    clip: true
    contentWidth: width
    contentHeight: stack.height + Theme.s8
    boundsBehavior: Flickable.StopAtBounds
    ScrollBar.vertical: VBar {}
    property var cards: {
        const liked = [{
                liked: true,
                index: -1,
                name: "Liked Songs",
                cover: (win.library.likes[0] || {}).cover || "",
                count: win.library.likes.length
            }];
        return liked.concat(win.library.lists.map((l, i) => ({
                liked: false,
                index: i,
                name: l.name,
                cover: (l.songs[0] || {}).cover || "",
                count: l.songs.length
            })));
    }
    Column {
        id: stack
        width: scroll.width - Theme.s3
        spacing: Theme.s6
        Item {
            width: parent.width
            height: libCol.height
            Column {
                id: libCol
                spacing: Theme.s1
                Ink {
                    text: "Your Library"
                    font.pixelSize: Theme.titlePx
                    font.bold: true
                }
                Ink {
                    text: win.library.lists.length + (win.library.lists.length === 1 ? " playlist" : " playlists") + " · " + win.library.albums.length + " saved " + (win.library.albums.length === 1 ? "album" : "albums") + " · " + win.library.likes.length + " liked"
                    color: Theme.muted
                    font.pixelSize: Theme.bodyPx
                }
            }
        }
        Column {
            width: parent.width
            spacing: Theme.s3
            RowLayout {
                width: parent.width
                spacing: Theme.s2
                Ink {
                    text: "Playlists"
                    font.bold: true
                    font.pixelSize: Theme.sectionPx
                    Layout.fillWidth: true
                }
                Act {
                    glyph: "plus"
                    text: "New playlist"
                    primary: true
                    onClicked: win.edit("create")
                }
            }
            ListView {
                id: strips
                orientation: ListView.Horizontal
                width: parent.width
                property int cols: Math.max(3, Math.floor((width + 16) / 198))
                property real tile: (Math.max(width, 400) - (cols - 1) * 16) / cols
                height: tile + 108
                spacing: 16
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: scroll.cards
                delegate: Item {
                    id: card
                    required property var modelData
                    required property int index
                    width: strips.tile
                    height: strips.height
                    Item {
                        id: coverBox
                        width: parent.width
                        height: width
                        Item {
                            id: cover
                            anchors.fill: parent
                            Art {
                                anchors.fill: parent
                                visible: !card.modelData.liked
                                url: card.modelData.cover || ""
                                pattern: card.index
                            }
                            Rectangle {
                                anchors.fill: parent
                                visible: card.modelData.liked
                                radius: Theme.rCard
                                gradient: Gradient {
                                    GradientStop {
                                        position: 0
                                        color: Theme.blueDeep
                                    }
                                    GradientStop {
                                        position: 1
                                        color: Theme.jade
                                    }
                                }
                                Image {
                                    anchors.centerIn: parent
                                    width: parent.width * 0.4
                                    height: width
                                    sourceSize: Qt.size(128, 128)
                                    source: "qrc:/icons/heart.svg"
                                }
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: card.modelData.liked ? win.go("Liked Songs") : win.openPlaylist(card.modelData.index)
                        }
                    }
                    Column {
                        y: coverBox.height + Theme.s2
                        width: parent.width
                        spacing: 0
                        Ink {
                            width: parent.width
                            text: card.modelData.name
                            font.pixelSize: Theme.cardPx
                            font.bold: true
                        }
                        Ink {
                            width: parent.width
                            color: Theme.muted
                            font.pixelSize: Theme.bodyPx
                            text: card.modelData.count + (card.modelData.count === 1 ? (card.modelData.liked ? " song" : " track") : (card.modelData.liked ? " songs" : " tracks"))
                        }
                        Row {
                            visible: !card.modelData.liked
                            spacing: 0
                            Act {
                                glyph: "arrow-up"
                                hint: "Move up"
                                enabled: card.modelData.index > 0
                                onClicked: win.send("move", {
                                    index: card.modelData.index,
                                    to: card.modelData.index - 1
                                })
                            }
                            Act {
                                glyph: "arrow-down"
                                hint: "Move down"
                                enabled: card.modelData.index + 1 < win.library.lists.length
                                onClicked: win.send("move", {
                                    index: card.modelData.index,
                                    to: card.modelData.index + 1
                                })
                            }
                            Act {
                                glyph: "pencil"
                                hint: "Rename playlist"
                                onClicked: win.edit("rename", card.modelData.index)
                            }
                            Act {
                                glyph: "trash-2"
                                hint: "Delete playlist"
                                onClicked: win.edit("delete", card.modelData.index)
                            }
                        }
                    }
                }
            }
        }
        Shelf {
            title: "Your Alb's"
            kind: "albums"
            items: win.library.albums
            message: "Choose Alb on a song to save it here with its album."
        }
    }
}
