import QtQuick
import QtQuick.Layouts

Panel {
    height: 106
    property bool playing: win.playback.status === "Playing"
    property real savedVolume: 0.6
    RowLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 12
        Art {
            id: art
            Layout.preferredWidth: 76
            Layout.preferredHeight: 76
            url: win.now?.cover || ""
        }
        Column {
            spacing: 4
            Layout.preferredWidth: Math.min(280, win.width * 0.176)
            Layout.minimumWidth: 110
            Ink {
                width: parent.width
                font.bold: true
                font.pixelSize: 17
                text: win.now?.title || "Nothing playing"
            }
            Ink {
                width: parent.width
                color: win.muted
                text: !win.now ? "Choose a song" : win.playback.status === "Failed" ? "Unavailable · Retry play" : win.playback.status === "Loading" ? "Buffering…" : win.now.artist
                TapHandler {
                    enabled: !!win.now
                    onTapped: win.artistPage(win.now.artist, win.now.artist)
                }
            }
            Row {
                height: 15
                spacing: 2
                visible: !win.playback.embed
                Repeater {
                    model: 32
                    Rectangle {
                        required property int index
                        anchors.verticalCenter: parent.verticalCenter
                        width: 3
                        radius: 1.5
                        height: win.moving && playing ? Math.max(3, Math.min(15, win.playback.spectrum[index] * 24)) : 3
                        color: win.accent
                    }
                }
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 4
                Act {
                    glyph: "shuffle"
                    hint: "Shuffle queue"
                    enabled: win.queue.length > 1
                    onClicked: win.send("shuffle")
                }
                Act {
                    glyph: "skip-back"
                    hint: "Previous"
                    enabled: !!win.now
                    onClicked: win.send("previous")
                }
                Act {
                    property real transition: playing ? 1 : 0
                    Behavior on transition {
                        NumberAnimation {
                            duration: win.moving ? 190 : 0
                            easing.type: Easing.OutCubic
                        }
                    }
                    Image {
                        anchors.centerIn: parent
                        source: "qrc:/icons/play.svg"
                        width: 24
                        height: 24
                        sourceSize: Qt.size(48, 48)
                        scale: 1 - parent.transition * .4
                        opacity: 1 - parent.transition
                        rotation: parent.transition * 65
                    }
                    Image {
                        anchors.centerIn: parent
                        source: "qrc:/icons/pause.svg"
                        width: 24
                        height: 24
                        sourceSize: Qt.size(48, 48)
                        scale: .6 + parent.transition * .4
                        opacity: parent.transition
                        rotation: (parent.transition - 1) * 65
                    }
                    primary: true
                    circle: true
                    implicitWidth: 46
                    implicitHeight: 46
                    size: 23
                    hint: playing ? "Pause" : "Play"
                    onClicked: win.now ? win.send("toggle") : win.recommendations.length ? win.send("play", win.recommendations[0]) : win.focusSearch()
                }
                Act {
                    glyph: "skip-forward"
                    hint: "Next"
                    enabled: win.queue.length > 1
                    onClicked: win.send("next")
                }
                Act {
                    glyph: win.playback.repeat === "One" ? "repeat-1" : "repeat"
                    chosen: ["One", "All"].includes(win.playback.repeat)
                    hint: "Repeat · " + (win.playback.repeat || "Off")
                    onClicked: win.send("repeat")
                }
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 4
                Ink {
                    text: win.time(seek.pressed ? seek.value : win.playback.position)
                    font.pixelSize: 12
                    color: win.muted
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
                    color: win.muted
                }
            }
        }
        ColumnLayout {
            spacing: 1
            Layout.preferredWidth: 205
            Layout.maximumWidth: 205
            RowLayout {
                spacing: 0
                TrackActions {
                    song: win.now
                    enabled: !!win.now
                    compact: true
                }
                Act {
                    glyph: "mic-vocal"
                    hint: "Lyrics"
                    chosen: win.page === "Lyrics"
                    onClicked: chosen ? win.back() : win.go("Lyrics")
                }
                Act {
                    glyph: "list-music"
                    hint: "Queue"
                    chosen: win.page === "Queue"
                    onClicked: chosen ? win.back() : win.go("Queue")
                }
                Act {
                    glyph: "list-plus"
                    hint: "Add to playlist"
                    enabled: !!win.now
                    onClicked: win.options(win.now)
                }
            }
            RowLayout {
                Act {
                    glyph: win.playback.volume ? "volume-2" : "volume-x"
                    hint: "Mute or restore volume"
                    onClicked: {
                        if (win.playback.volume)
                            savedVolume = win.playback.volume;
                        win.send("volume", win.playback.volume ? 0 : savedVolume);
                    }
                }
                Bar {
                    Layout.fillWidth: true
                    reading: win.playback.volume || 0
                    Accessible.name: "Volume"
                    onMoved: win.send("volume", value)
                }
            }
        }
    }
}
