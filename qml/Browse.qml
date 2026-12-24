import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Flickable {
    id: scroll
    clip: true
    contentWidth: width
    contentHeight: stack.height
    boundsBehavior: Flickable.StopAtBounds
    ScrollBar.vertical: ScrollBar {
        width: 6
    }
    property bool home: win.page === "Home"
    onHomeChanged: contentY = 0
    Column {
        id: stack
        width: scroll.width - 10
        spacing: 26
        Shelf {
            visible: scroll.home
            title: "Songs you may like"
            items: win.recommendations
            loading: win.feed.busy
            retry: true
            message: "No new suggestions yet. Try a genre below or refresh."
        }
        Column {
            width: parent.width
            visible: !scroll.home
            spacing: 10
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
            Ink {
                visible: !win.library.lists.length
                text: "Create your first playlist, then add songs with the list button."
                color: win.muted
            }
            Repeater {
                model: win.library.lists
                Rectangle {
                    required property int index
                    required property var modelData
                    width: parent.width
                    height: 64
                    radius: 12
                    color: win.inset
                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 8
                        Art {
                            url: modelData.songs[0]?.cover || ""
                            pattern: index
                            Layout.preferredWidth: 48
                            Layout.preferredHeight: 48
                        }
                        Ink {
                            Layout.fillWidth: true
                            text: modelData.name
                            font.bold: true
                        }
                        Ink {
                            text: modelData.songs.length + (modelData.songs.length === 1 ? " track" : " tracks")
                            color: win.muted
                        }
                        Act {
                            glyph: "arrow-up"
                            hint: "Move up"
                            enabled: index > 0
                            onClicked: win.send("move", {
                                index: index,
                                to: index - 1
                            })
                        }
                        Act {
                            glyph: "arrow-down"
                            hint: "Move down"
                            enabled: index + 1 < win.library.lists.length
                            onClicked: win.send("move", {
                                index: index,
                                to: index + 1
                            })
                        }
                        Act {
                            glyph: "pencil"
                            hint: "Rename playlist"
                            onClicked: win.edit("rename", index)
                        }
                        Act {
                            glyph: "trash-2"
                            hint: "Delete playlist"
                            onClicked: win.edit("delete", index)
                        }
                        Act {
                            glyph: "chevron-right"
                            hint: "Open playlist"
                            onClicked: {
                                win.listIndex = index;
                                win.go("Playlist");
                            }
                        }
                    }
                    TapHandler {
                        onTapped: {
                            win.listIndex = index;
                            win.go("Playlist");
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
        Act {
            visible: !scroll.home
            glyph: "heart"
            text: "Liked Songs   ·   " + win.library.likes.length
            chosen: true
            onClicked: win.go("Liked Songs")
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
