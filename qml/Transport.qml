import QtQuick
import QtQuick.Layouts

Panel {
    id: bar
    height: 88
    property bool playing: win.playback.status === "Playing"
    property real savedVolume: 0.6
    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        anchors.topMargin: 10
        anchors.bottomMargin: 10
        spacing: 18
        Row {
            id: songCol
            Layout.preferredWidth: 252
            Layout.minimumWidth: 200
            Layout.maximumWidth: 280
            Layout.fillHeight: true
            spacing: 12
            Art {
                id: art
                width: 62
                height: 62
                anchors.verticalCenter: parent.verticalCenter
                url: win.now?.cover || ""
                HoverHandler {
                    cursorShape: Qt.PointingHandCursor
                }
                TapHandler {
                    enabled: !!win.now
                    onTapped: win.go("Now")
                }
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                width: songCol.width - art.width - 12
                spacing: 3
                Ink {
                    width: parent.width
                    font.bold: true
                    font.pixelSize: 16
                    text: win.now?.title || "Nothing playing"
                    TapHandler {
                        enabled: !!win.now
                        onTapped: win.go("Now")
                    }
                    HoverHandler {
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    }
                }
                Ink {
                    width: parent.width
                    color: Theme.muted
                    font.pixelSize: 13
                    text: !win.now ? "Choose a song" : win.playback.status === "Failed" ? "Unavailable Â· Retry play" : win.playback.status === "Loading" ? "Bufferingâ€¦" : win.now.artist
                    TapHandler {
                        enabled: !!win.now
                        onTapped: win.artistPage(win.now.artist, win.now.artist)
                    }
                }
                Item {
                    width: parent.width
                    height: 28
                    Act {
                        visible: win.playback.status === "Failed"
                        glyph: "refresh-cw"
                        text: "Retry"
                        outlined: true
                        implicitHeight: 26
                        size: 14
                        hint: win.playback.error || "Retry play"
                        onClicked: win.send("toggle")
                    }
                    Row {
                        visible: !win.playback.embed && win.playback.status !== "Failed"
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2
                        Repeater {
                            model: 32
                            Rectangle {
                                id: band
                                required property int index
                                anchors.bottom: parent.bottom
                                width: 3
                                radius: 1.5
                                color: win.accent
                                opacity: playing || win.playback.status === "Paused" ? 1 : 0.5
                                height: {
                                    const value = win.playback.spectrum ? (win.playback.spectrum[index] || 0) : 0;
                                    if (!win.moving || !bar.playing)
                                        return 2;
                                    const tilt = 0.85 + index * 0.085;
                                    return 2 + Math.pow(Math.min(1, Math.max(0, value * tilt)), 0.58) * 21;
                                }
                                Behavior on height {
                                    NumberAnimation {
                                        duration: win.moving ? 85 : 0
                                        easing.type: Easing.OutQuad
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0
            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 1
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
                    property real transition: bar.playing ? 1 : 0
                    Behavior on transition {
                        NumberAnimation {
                            duration: win.moving ? 190 : 0
                            easing.type: Easing.OutCubic
                        }
                    }
                    Image {
                        anchors.centerIn: parent
                        source: "qrc:/icons/play.svg"
                        width: 22
                        height: 22
                        sourceSize: Qt.size(44, 44)
                        scale: 1 - parent.transition * .4
                        opacity: 1 - parent.transition
                        rotation: parent.transition * 65
                    }
                    Image {
                        anchors.centerIn: parent
                        source: "qrc:/icons/pause.svg"
                        width: 22
                        height: 22
                        sourceSize: Qt.size(44, 44)
                        scale: .6 + parent.transition * .4
                        opacity: parent.transition
                        rotation: (parent.transition - 1) * 65
                    }
                    primary: true
                    circle: true
                    implicitWidth: 42
                    implicitHeight: 42
                    size: 21
                    enabled: !!win.now
                    hint: win.playback.status === "Failed" ? "Retry play" : bar.playing ? "Pause" : "Play"
                    onClicked: win.send("toggle")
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
                    hint: "Repeat Â· " + (win.playback.repeat || "Off")
                    onClicked: win.send("repeat")
                }
            }
            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 2
                spacing: 6
                Ink {
                    text: win.time(seek.pressed ? seek.value : win.playback.position)
                    font.pixelSize: 12
                    color: Theme.muted
                    Layout.preferredWidth: 34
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
                    Layout.preferredWidth: 34
                }
            }
        }
        ColumnLayout {
            Layout.preferredWidth: 244
            Layout.minimumWidth: 220
            Layout.maximumWidth: 270
            Layout.fillHeight: true
            spacing: 0
            RowLayout {
                Layout.alignment: Qt.AlignHCenter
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
                Layout.fillWidth: true
                Layout.topMargin: -2
                spacing: 2
                Act {
                    glyph: win.playback.volume ? "volume-2" : "volume-x"
                    hint: "Mute or restore volume"
                    onClicked: {
                        if (win.playback.volume)
                            bar.savedVolume = win.playback.volume;
                        win.send("volume", win.playback.volume ? 0 : bar.savedVolume);
                    }
                }
                Bar {
                    Layout.fillWidth: true
                    reading: win.playback.volume || 0
                    Accessible.name: "Volume"
                    onMoved: win.send("volume", value)
                }
                Ink {
                    Layout.preferredWidth: 34
                    horizontalAlignment: Text.AlignRight
                    font.pixelSize: 12
                    color: Theme.muted
                    text: Math.round((win.playback.volume || 0) * 100) + "%"
                }
            }
        }
    }
}
