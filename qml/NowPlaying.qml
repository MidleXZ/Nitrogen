import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: root
    Component.onCompleted: win.nowCover = big
    Component.onDestruction: if (win.nowCover === big)
        win.nowCover = null
    readonly property var upcoming: {
        const q = win.queue || [];
        const start = (win.playback.index ?? -1) + 1;
        return q.slice(Math.max(0, start));
    }
    Rectangle {
        anchors.fill: parent
        anchors.margins: -win.pad + 3
        radius: Theme.rPanel
        gradient: Gradient {
            GradientStop {
                position: 0
                color: Qt.rgba(win.coverTone.r * 0.26, win.coverTone.g * 0.26, win.coverTone.b * 0.26 + 0.05, 0.88)
                Behavior on color {
                    ColorAnimation {
                        duration: win.moving ? 420 : 0
                    }
                }
            }
            GradientStop {
                position: 1
                color: Qt.rgba(win.coverDeep.r * 0.3 + 0.03, win.coverDeep.g * 0.3 + 0.04, win.coverDeep.b * 0.3 + 0.09, 0.88)
                Behavior on color {
                    ColorAnimation {
                        duration: win.moving ? 420 : 0
                    }
                }
            }
        }
    }
    RowLayout {
        anchors.fill: parent
        spacing: 26
        ColumnLayout {
            Layout.preferredWidth: Math.min(360, root.width * 0.42)
            Layout.fillWidth: false
            Layout.fillHeight: true
            spacing: 10
            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Act {
                    glyph: "arrow-left"
                    hint: "Back"
                    onClicked: win.back()
                }
                Ink {
                    text: "Now Playing"
                    font.pixelSize: 20
                    font.bold: true
                    Layout.fillWidth: true
                }
                Act {
                    glyph: "mic-vocal"
                    text: "Lyrics"
                    outlined: true
                    visible: !!win.now
                    onClicked: win.go("Lyrics")
                }
            }
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 140
                Art {
                    id: big
                    anchors.centerIn: parent
                    width: Math.min(parent.width, parent.height)
                    height: width
                    rounding: 20
                    url: win.now?.cover || ""
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Ink {
                    Layout.fillWidth: true
                    font.pixelSize: 22
                    font.bold: true
                    text: win.now?.title || "Nothing playing"
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    Ink {
                        Layout.fillWidth: true
                        color: Theme.muted
                        text: win.now ? win.now.artist : "Choose a song from Home or search."
                        TapHandler {
                            enabled: !!win.now
                            onTapped: win.artistPage(win.now.artist, win.now.artist)
                        }
                    }
                    Ink {
                        visible: !!win.now?.album
                        color: Theme.muted
                        font.pixelSize: 12
                        text: win.now?.album || ""
                    }
                }
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                visible: !!win.now
                Ink {
                    text: win.time(seek.pressed ? seek.value : win.playback.position)
                    font.pixelSize: 12
                    color: Theme.muted
                    Layout.preferredWidth: 32
                    horizontalAlignment: Text.AlignRight
                }
                Bar {
                    id: seek
                    Layout.fillWidth: true
                    Accessible.name: "Seek"
                    enabled: !!win.playback.duration
                    to: win.playback.duration || 1
                    reading: win.playback.position || 0
                    onMoved: win.send("seek", value)
                }
                Ink {
                    text: win.time(win.playback.duration)
                    font.pixelSize: 12
                    color: Theme.muted
                    Layout.preferredWidth: 32
                }
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 10
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Ink {
                    text: "Lyrics"
                    font.pixelSize: 18
                    font.bold: true
                }
                Ink {
                    Layout.fillWidth: true
                    color: Theme.muted
                    font.pixelSize: 12
                    text: win.now ? win.lyrics.credit || "" : ""
                }
            }
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredHeight: 220
                radius: 16
                color: Theme.inset
                border.color: Theme.edge
                LyricsView {
                    anchors.fill: parent
                    anchors.margins: 10
                    compact: true
                }
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Ink {
                    text: "Up next"
                    font.pixelSize: 18
                    font.bold: true
                    Layout.fillWidth: true
                }
                Act {
                    glyph: "list-music"
                    text: "Queue"
                    outlined: true
                    onClicked: win.go("Queue")
                }
            }
            ListView {
                id: nextList
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredHeight: 120
                clip: true
                spacing: 4
                model: root.upcoming
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: VBar {}
                footer: Item {
                    width: 1
                    height: 6
                }
                delegate: Rectangle {
                    id: qLine
                    required property var modelData
                    required property int index
                    width: nextList.width - 9
                    height: 50
                    radius: 10
                    color: qHover.hovered ? Theme.inset : Theme.clear
                    HoverHandler {
                        id: qHover
                    }
                    TapHandler {
                        acceptedButtons: Qt.RightButton
                        onTapped: (eventPoint) => win.showSongMenu(qLine.modelData, eventPoint.scenePosition.x, eventPoint.scenePosition.y)
                    }
                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 5
                        spacing: 8
                        Art {
                            Layout.preferredWidth: 40
                            Layout.preferredHeight: 40
                            url: qLine.modelData.cover
                            pattern: qLine.index
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0
                            Ink {
                                Layout.fillWidth: true
                                text: qLine.modelData.title
                                font.bold: true
                                font.pixelSize: 14
                            }
                            Ink {
                                Layout.fillWidth: true
                                text: qLine.modelData.artist
                                color: Theme.muted
                                font.pixelSize: 12
                            }
                        }
                        Ink {
                            text: qLine.modelData.duration ? win.time(qLine.modelData.duration / 1000) : ""
                            color: Theme.muted
                            font.pixelSize: 12
                        }
                        Act {
                            glyph: "play"
                            hint: "Play now"
                            onClicked: win.send("at", (win.playback.index ?? -1) + 1 + qLine.index)
                        }
                        Act {
                            id: qMore
                            glyph: "ellipsis"
                            hint: "More actions"
                            onClicked: {
                                const p = qMore.mapToItem(Overlay.overlay, qMore.width, qMore.height);
                                win.showSongMenu(qLine.modelData, p.x, p.y);
                            }
                        }
                    }
                }
                Column {
                    anchors.centerIn: parent
                    visible: nextList.count === 0
                    Ink {
                        color: Theme.muted
                        text: win.queue.length ? "Nothing else in the queue." : "The queue is empty."
                    }
                }
            }
        }
    }
}
