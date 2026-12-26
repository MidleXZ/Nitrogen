import QtQuick
import QtQuick.Layouts

// Floating capsule with three aligned columns: now playing, transport and seek, actions and volume.
Panel {
    id: bar
    height: Theme.barHeight
    property alias cover: art
    borderRadius: Theme.rCapsule
    property bool playing: win.playback.status === "Playing"
    property real savedVolume: 0.6
    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Theme.s3
        anchors.rightMargin: Theme.s4
        anchors.topMargin: 4
        anchors.bottomMargin: 4
        spacing: Theme.s4
        Row {
            id: songCol
            Layout.preferredWidth: Math.min(600, bar.width * 0.295)
            Layout.minimumWidth: 224
            Layout.maximumWidth: 620
            Layout.fillHeight: true
            spacing: Theme.s3
            Item {
                id: coverWrap
                property bool keyControl: true
                width: 60
                height: 60
                anchors.verticalCenter: parent.verticalCenter
                activeFocusOnTab: !!win.now
                Accessible.role: Accessible.Button
                Accessible.name: win.now ? "Open Now Playing for " + win.now.title : "Open Now Playing"
                Keys.onSpacePressed: if (win.now)
                    win.openNow(art)
                Keys.onReturnPressed: if (win.now)
                    win.openNow(art)
                Keys.onEnterPressed: if (win.now)
                    win.openNow(art)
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
                    color: Theme.clear
                    border.width: coverWrap.activeFocus ? 2 : 0
                    border.color: Theme.ink
                    visible: coverWrap.activeFocus
                    z: 2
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
                width: songCol.width - coverWrap.width - Theme.s3
                spacing: 2
                Item {
                    id: marquee
                    width: parent.width
                    height: Theme.bodyLine
                    clip: true
                    readonly property real travel: Math.max(0, title.implicitWidth - width)
                    Ink {
                        id: title
                        font.bold: true
                        font.pixelSize: Theme.cardPx
                        text: win.now?.title || "Nothing playing"
                        onTextChanged: {
                            glide.stop()
                            x = 0
                            if (win.moving) incoming.restart()
                        }
                    }
                    NumberAnimation { id: incoming; target: title; property: "y"; from: Theme.s3; to: 0; duration: win.moving ? Theme.transitionMs : 0; easing.type: Easing.OutCubic }
                    SequentialAnimation {
                        id: glide
                        NumberAnimation { target: title; property: "x"; to: -marquee.travel; duration: Math.max(1000, marquee.travel * 23); easing.type: Easing.InOutSine }
                        PauseAnimation { duration: Theme.pulseMs }
                        NumberAnimation { target: title; property: "x"; to: 0; duration: win.moving ? Theme.transitionMs : 0 }
                    }
                    Connections {
                        target: win
                        function onMovingChanged() {
                            if (!win.moving) {
                                glide.stop();
                                title.x = 0;
                            }
                        }
                    }
                    TapHandler { enabled: !!win.now; onTapped: win.openNow(art) }
                    HoverHandler {
                        cursorShape: Qt.PointingHandCursor
                        onHoveredChanged: if (hovered && win.moving && marquee.travel && !glide.running) glide.start()
                    }
                }
                Ink {
                    width: parent.width
                    color: Theme.muted
                    font.pixelSize: Theme.smallPx + 1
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
                    height: 24
                    Act {
                        visible: win.playback.status === "Failed"
                        glyph: "refresh-cw"
                        text: "Retry"
                        outlined: true
                        implicitHeight: Theme.target
                        size: 14
                        hint: win.playback.error || "Retry play"
                        onClicked: win.send("toggle")
                    }
                    Row {
                        objectName: "spectrum"
                        visible: win.playback.status !== "Failed"
                        anchors.verticalCenter: parent.verticalCenter
                        height: 20
                        spacing: 1.5
                        Repeater {
                            model: 32
                            Rectangle {
                                id: band
                                required property int index
                                anchors.bottom: parent.bottom
                                width: Math.min(5, (songCol.width - 130) / 32)
                                radius: width / 2
                                color: Theme.spectrum(index / 31)
                                opacity: bar.playing || win.playback.status === "Paused" ? 1 : 0.5
                                height: {
                                    const value = win.playback.spectrum ? (win.playback.spectrum[index] || 0) : 0;
                                    if (!win.moving || !bar.playing || win.playback.embed)
                                        return 3 + 6 * Math.pow(0.5 + 0.5 * Math.sin(index * 0.57) * Math.cos(index * 0.19), 2);
                                    const tilt = 0.85 + index * 0.085;
                                    return 2 + Math.pow(Math.min(1, Math.max(0, value * tilt)), 0.58) * 20;
                                }
                                Rectangle {
                                    width: parent.width
                                    height: 1.5
                                    radius: height / 2
                                    color: parent.color
                                    visible: bar.playing && win.moving && !win.playback.embed
                                    y: Math.min(-2, band.height - peak - 2)
                                    property real peak: band.height
                                    Behavior on peak {
                                        enabled: win.moving
                                        NumberAnimation { duration: win.moving ? Theme.pageMs : 0; easing.type: Easing.OutQuad }
                                    }
                                }
                                Behavior on height {
                                    NumberAnimation {
                                        duration: win.moving ? (bar.playing ? Theme.hoverMs : Theme.pageMs) : 0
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
                Layout.preferredHeight: 40
                Row {
                    anchors.centerIn: parent
                    spacing: Theme.s1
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
                        id: playButton
                        property real transition: bar.playing ? 1 : 0
                        Behavior on transition {
                            NumberAnimation {
                                duration: win.moving ? Theme.transitionMs : 0
                                easing.type: Easing.OutCubic
                            }
                        }
                        Image {
                            anchors.centerIn: parent
                            source: "qrc:/icons/play.svg"
                            width: 20
                            height: 20
                            sourceSize: Qt.size(40, 40)
                            scale: 1 - playButton.transition * .4
                            opacity: 1 - playButton.transition
                            rotation: playButton.transition * 65
                        }
                        Image {
                            anchors.centerIn: parent
                            source: "qrc:/icons/pause.svg"
                            width: 20
                            height: 20
                            sourceSize: Qt.size(40, 40)
                            scale: .6 + playButton.transition * .4
                            opacity: playButton.transition
                            rotation: (playButton.transition - 1) * 65
                        }
                        primary: true
                        circle: true
                        implicitWidth: 40
                        implicitHeight: 40
                        size: 20
                        enabled: !!win.now
                        hint: win.playback.status === "Failed" ? "Retry play" : bar.playing ? "Pause (Space)" : "Play (Space)"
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
                        hint: "Repeat - " + (win.playback.repeat || "Off")
                        onClicked: win.send("repeat")
                    }
                }
            }
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 32
                RowLayout {
                    anchors.fill: parent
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
            Layout.preferredWidth: Math.min(320, Math.max(254, bar.width * 0.22))
            Layout.minimumWidth: 244
            Layout.maximumWidth: 340
            Layout.fillHeight: true
            spacing: 0
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 40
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
                        glyph: "picture-in-picture-2"
                        hint: "Mini player"
                        chosen: win.miniOpen
                        onClicked: win.miniOpen = !win.miniOpen
                    }
                    Act {
                        glyph: "mic-vocal"
                        hint: "Lyrics"
                        chosen: win.page === "Now" && win.screenItem?.tab === 0
                        onClicked: win.go("Lyrics")
                    }
                    Act {
                        glyph: "list-music"
                        hint: "Queue"
                        chosen: win.page === "Queue" || (win.page === "Now" && win.screenItem?.tab === 1)
                        onClicked: win.openNow(art, 1)
                    }
                    Act {
                        glyph: "list-plus"
                        hint: "Add to playlist"
                        enabled: !!win.now
                        onClicked: win.options(win.now)
                    }
                }
            }
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 32
                RowLayout {
                    anchors.fill: parent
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
