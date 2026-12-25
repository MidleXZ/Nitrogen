import QtQuick
import QtQuick.Layouts

// Floating capsule with three aligned columns: now playing, transport and seek, actions and volume.
Panel {
    id: bar
    height: 72
    borderRadius: Theme.rCapsule
    property bool playing: win.playback.status === "Playing"
    property real savedVolume: 0.6
    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Theme.s3
        anchors.rightMargin: Theme.s4
        anchors.topMargin: 6
        anchors.bottomMargin: 6
        spacing: Theme.s3
        Row {
            id: songCol
            Layout.preferredWidth: 236
            Layout.minimumWidth: 200
            Layout.maximumWidth: 260
            Layout.fillHeight: true
            spacing: Theme.s2
            Item {
                id: coverWrap
                width: 48
                height: 48
                anchors.verticalCenter: parent.verticalCenter
                scale: coverHover.hovered && !coverTap.pressed ? 1.04 : coverTap.pressed ? 0.96 : 1
                Behavior on scale {
                    enabled: win.moving
                    NumberAnimation {
                        duration: win.shortMs
                        easing.type: Easing.OutCubic
                    }
                }
                Art {
                    id: art
                    anchors.fill: parent
                    url: win.now?.cover || ""
                }
                Rectangle {
                    anchors.fill: parent
                    radius: art.rounding
                    color: Theme.scrim
                    opacity: coverHover.hovered ? 1 : 0
                    visible: opacity > 0
                    Behavior on opacity {
                        NumberAnimation {
                            duration: win.shortMs
                        }
                    }
                    Image {
                        anchors.centerIn: parent
                        width: 18
                        height: 18
                        sourceSize: Qt.size(36, 36)
                        source: "qrc:/icons/maximize-2.svg"
                    }
                }
                HoverHandler {
                    id: coverHover
                    cursorShape: Qt.PointingHandCursor
                }
                TapHandler {
                    id: coverTap
                    enabled: !!win.now
                    onTapped: win.openNow(art)
                }
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                width: songCol.width - coverWrap.width - Theme.s2
                spacing: 1
                Ink {
                    width: parent.width
                    font.bold: true
                    font.pixelSize: Theme.cardPx
                    text: win.now?.title || "Nothing playing"
                    TapHandler {
                        enabled: !!win.now
                        onTapped: win.openNow(art)
                    }
                    HoverHandler {
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    }
                }
                Ink {
                    width: parent.width
                    color: Theme.muted
                    font.pixelSize: Theme.smallPx
                    text: !win.now ? "Choose a song" : win.playback.status === "Failed" ? "Unavailable - Retry play" : win.playback.status === "Loading" ? "Buffering..." : win.now.artist
                    TapHandler {
                        enabled: !!win.now
                        onTapped: win.artistPage(win.now.artist, win.now.artist)
                    }
                    HoverHandler {
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    }
                }
                Item {
                    width: parent.width
                    height: 20
                    Act {
                        visible: win.playback.status === "Failed"
                        glyph: "refresh-cw"
                        text: "Retry"
                        outlined: true
                        implicitHeight: 24
                        size: 14
                        hint: win.playback.error || "Retry play"
                        onClicked: win.send("toggle")
                    }
                    Row {
                        objectName: "spectrum"
                        visible: !win.playback.embed && win.playback.status !== "Failed"
                        anchors.verticalCenter: parent.verticalCenter
                        height: 16
                        spacing: 1
                        Repeater {
                            model: 32
                            Rectangle {
                                id: band
                                required property int index
                                anchors.bottom: parent.bottom
                                width: 3
                                radius: 1.5
                                color: Theme.spectrum(index / 31)
                                opacity: bar.playing || win.playback.status === "Paused" ? 1 : 0.5
                                height: {
                                    const value = win.playback.spectrum ? (win.playback.spectrum[index] || 0) : 0;
                                    if (!win.moving || !bar.playing)
                                        return 2;
                                    const tilt = 0.85 + index * 0.085;
                                    return 2 + Math.pow(Math.min(1, Math.max(0, value * tilt)), 0.58) * 14;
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
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 32
                Row {
                    anchors.centerIn: parent
                    spacing: Theme.s1
                    Act {
                        implicitWidth: 32
                        implicitHeight: 32
                        glyph: "shuffle"
                        hint: "Shuffle queue"
                        enabled: win.queue.length > 1
                        onClicked: win.send("shuffle")
                    }
                    Act {
                        implicitWidth: 32
                        implicitHeight: 32
                        glyph: "skip-back"
                        hint: "Previous"
                        enabled: !!win.now
                        onClicked: win.send("previous")
                    }
                    Act {
                        id: playButton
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
                            width: 18
                            height: 18
                            sourceSize: Qt.size(36, 36)
                            scale: 1 - playButton.transition * .4
                            opacity: 1 - playButton.transition
                            rotation: playButton.transition * 65
                        }
                        Image {
                            anchors.centerIn: parent
                            source: "qrc:/icons/pause.svg"
                            width: 18
                            height: 18
                            sourceSize: Qt.size(36, 36)
                            scale: .6 + playButton.transition * .4
                            opacity: playButton.transition
                            rotation: (playButton.transition - 1) * 65
                        }
                        primary: true
                        circle: true
                        implicitWidth: 36
                        implicitHeight: 36
                        size: 18
                        enabled: !!win.now
                        hint: win.playback.status === "Failed" ? "Retry play" : bar.playing ? "Pause (Space)" : "Play (Space)"
                        onClicked: win.send("toggle")
                    }
                    Act {
                        implicitWidth: 32
                        implicitHeight: 32
                        glyph: "skip-forward"
                        hint: "Next"
                        enabled: win.queue.length > 1
                        onClicked: win.send("next")
                    }
                    Act {
                        implicitWidth: 32
                        implicitHeight: 32
                        glyph: win.playback.repeat === "One" ? "repeat-1" : "repeat"
                        chosen: ["One", "All"].includes(win.playback.repeat)
                        hint: "Repeat - " + (win.playback.repeat || "Off")
                        onClicked: win.send("repeat")
                    }
                }
            }
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 28
                RowLayout {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    height: 32
                    anchors.leftMargin: Theme.s1
                    anchors.rightMargin: Theme.s1
                    spacing: Theme.s2
                    Ink {
                        text: win.time(seek.pressed ? seek.value : win.playback.position)
                        numeric: true
                        font.pixelSize: Theme.smallPx
                        color: Theme.muted
                        Layout.preferredWidth: 34
                        horizontalAlignment: Text.AlignRight
                    }
                    SeekBar {
                        id: seek
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        enabled: !!win.playback.duration
                        to: win.playback.duration || 1
                        reading: win.playback.position || 0
                    }
                    Ink {
                        text: win.time(win.playback.duration)
                        numeric: true
                        font.pixelSize: Theme.smallPx
                        color: Theme.muted
                        Layout.preferredWidth: 34
                        horizontalAlignment: Text.AlignLeft
                    }
                }
            }
        }
        ColumnLayout {
            Layout.preferredWidth: 268
            Layout.minimumWidth: 244
            Layout.maximumWidth: 300
            Layout.fillHeight: true
            spacing: 0
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 32
                RowLayout {
                    anchors.fill: parent
                    spacing: Theme.s1
                    TrackActions {
                        song: win.now
                        enabled: !!win.now
                        compact: true
                    }
                    Item {
                        Layout.fillWidth: true
                    }
                    Act {
                        implicitWidth: 32
                        implicitHeight: 32
                        glyph: "picture-in-picture-2"
                        hint: "Mini player"
                        chosen: win.miniOpen
                        onClicked: win.miniOpen = !win.miniOpen
                    }
                    Act {
                        implicitWidth: 32
                        implicitHeight: 32
                        glyph: "mic-vocal"
                        hint: "Lyrics"
                        chosen: win.page === "Lyrics"
                        onClicked: chosen ? win.back() : win.go("Lyrics")
                    }
                    Act {
                        implicitWidth: 32
                        implicitHeight: 32
                        glyph: "list-music"
                        hint: "Queue"
                        chosen: win.page === "Queue"
                        onClicked: chosen ? win.back() : win.go("Queue")
                    }
                    Act {
                        implicitWidth: 32
                        implicitHeight: 32
                        glyph: "list-plus"
                        hint: "Add to playlist"
                        enabled: !!win.now
                        onClicked: win.options(win.now)
                    }
                }
            }
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 28
                RowLayout {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    height: 32
                    spacing: Theme.s1
                    Act {
                        implicitWidth: 32
                        implicitHeight: 32
                        size: 17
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
                        Layout.fillHeight: true
                        reading: win.playback.volume || 0
                        Accessible.name: "Volume"
                        onMoved: win.send("volume", value)
                    }
                    Ink {
                        Layout.preferredWidth: 38
                        horizontalAlignment: Text.AlignRight
                        numeric: true
                        font.pixelSize: Theme.smallPx
                        color: Theme.muted
                        text: Math.round((win.playback.volume || 0) * 100) + "%"
                    }
                }
            }
        }
    }
}
