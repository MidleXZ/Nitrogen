import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Flickable {
    id: scroll
    clip: true
    contentWidth: width
    contentHeight: stack.height + 28
    boundsBehavior: Flickable.StopAtBounds
    ScrollBar.vertical: VBar {}
    property bool home: win.page === "Home"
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
    onHomeChanged: contentY = 0
    Column {
        id: stack
        width: scroll.width - 12
        spacing: 26
        Shelf {
            visible: scroll.home
            title: "Songs you may like"
            items: win.recommendations
            loading: win.feed.busy
            failed: !!win.feed.failed
            retry: true
            message: "No new suggestions yet. Try a genre below or refresh."
        }
        Column {
            width: parent.width
            visible: !scroll.home
            spacing: 12
            RowLayout {
                width: parent.width
                Ink {
                    text: "Playlists"
                    font.bold: true
                    font.pixelSize: 24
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
                property real tile: (width - (cols - 1) * 16) / cols
                height: tile + 96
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
                        id: cover
                        width: parent.width
                        height: width
                        Art {
                            anchors.fill: parent
                            visible: !card.modelData.liked
                            url: card.modelData.cover || ""
                            pattern: card.index
                        }
                        Rectangle {
                            anchors.fill: parent
                            visible: card.modelData.liked
                            radius: 14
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
                        HoverHandler {
                            cursorShape: Qt.PointingHandCursor
                        }
                        TapHandler {
                            onTapped: card.modelData.liked ? win.go("Liked Songs") : win.openPlaylist(card.modelData.index)
                        }
                    }
                    Column {
                        y: cover.height + 8
                        width: parent.width
                        spacing: 0
                        Ink {
                            width: parent.width
                            text: card.modelData.name
                            font.pixelSize: 16
                            font.bold: true
                        }
                        Ink {
                            width: parent.width
                            color: Theme.muted
                            font.pixelSize: 13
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
        Shelf {
            visible: scroll.home
            title: "Liked Songs"
            items: win.library.likes
            symbol: "heart"
            message: "Tap the heart on a song to keep it here."
        }
        Shelf {
            visible: scroll.home
            title: "Music genres"
            kind: "genres"
            items: win.genres
        }
        Shelf {
            visible: scroll.home
            title: "Hidden Gems"
            items: win.gems
            loading: win.feed.busy
            failed: !!win.feed.failed
            retry: true
            message: "No smaller related artists found yet. Try another song."
        }
        Shelf {
            visible: scroll.home
            title: "Recently played"
            items: win.library.recent
            symbol: "headphones"
            message: "Your listening history starts with the first song you play."
        }
    }
}
