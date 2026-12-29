import QtQuick
import QtQuick.Layouts

// Three zones on two shared rows. The transport sits on the window's centre line.
Panel {
    id: bar
    height: Theme.barHeight
    borderRadius: Theme.rCapsule
    property alias cover: art
    property alias queueButton: queueButton
    property bool playing: win.playback.status === "Playing"
    property real savedVolume: 0.6
    readonly property int upper: 28
    readonly property int lower: 59
    readonly property real middle: Math.max(320, Math.min(760, width * 0.42))
    readonly property real wing: (width - middle) / 2

    Ripples {
        anchors.fill: parent
        place: { const p = bar.mapToItem(null, 0, 0); return Qt.point(p.x, p.y) }
        from: Qt.point(width / 2, bar.upper)
    }

    Item {
        id: songCol
        x: Theme.s3
        width: bar.wing - Theme.s3 - Theme.s6
        height: parent.height
        Item {
            id: coverWrap
            property bool keyControl: true
            width: 60
            height: 60
            anchors.verticalCenter: parent.verticalCenter
            activeFocusOnTab: !!win.now
            Accessible.role: Accessible.Button
            Accessible.name: win.now ? "Open Now Playing for " + win.now.title : "Open Now Playing"
            Keys.onSpacePressed: if (win.now) win.openNow(art)
            Keys.onReturnPressed: if (win.now) win.openNow(art)
            Keys.onEnterPressed: if (win.now) win.openNow(art)
            scale: !win.moving ? 1 : coverTap.pressed ? 0.96 : coverHover.hovered && win.now ? 1.04 : 1
            Behavior on scale {
                enabled: win.moving
                NumberAnimation { duration: win.shortMs; easing.type: Easing.OutCubic }
            }
            Art { id: art; anchors.fill: parent; url: win.now?.cover || "" }
            Rectangle {
                anchors.fill: parent
                radius: art.rounding
                color: Theme.clear
                border.width: 2
                border.color: Theme.ink
                visible: coverWrap.activeFocus
            }
            HoverHandler { id: coverHover; enabled: !!win.now; cursorShape: Qt.PointingHandCursor }
            TapHandler { id: coverTap; enabled: !!win.now; onTapped: win.openNow(art) }
        }
        Item {
            id: marquee
            x: coverWrap.width + Theme.s3
            y: bar.upper - height / 2
            width: parent.width - x
            height: Theme.s6
            clip: true
            readonly property real travel: Math.max(0, title.implicitWidth - width)
            Ink {
                id: title
                height: parent.height
                width: glide.running ? implicitWidth : parent.width
                font.bold: true
                font.pixelSize: Theme.cardPx + 1
                text: win.now?.title || "Nothing playing"
                onTextChanged: {
                    glide.stop()
                    x = 0
                    if (win.moving) incoming.restart()
                }
            }
            ParallelAnimation {
                id: incoming
                NumberAnimation { target: title; property: "y"; from: Theme.s3; to: 0; duration: Theme.transitionMs; easing.type: Easing.OutCubic }
                NumberAnimation { targets: [title, byline]; property: "opacity"; from: 0; to: 1; duration: Theme.transitionMs }
                NumberAnimation { target: byline; property: "slide"; from: Theme.s3; to: 0; duration: Theme.pageMs; easing.type: Easing.OutCubic }
            }
            SequentialAnimation {
                id: glide
                NumberAnimation { target: title; property: "x"; to: -marquee.travel; duration: Math.max(1000, marquee.travel * 23); easing.type: Easing.InOutSine }
                PauseAnimation { duration: Theme.pulseMs }
                NumberAnimation { target: title; property: "x"; to: 0; duration: Theme.pageMs; easing.type: Easing.OutCubic }
            }
            Connections {
                target: win
                function onMovingChanged() {
                    if (win.moving) return
                    glide.stop()
                    incoming.stop()
                    title.x = title.y = byline.slide = 0
                    title.opacity = byline.opacity = 1
                }
            }
            TapHandler { enabled: !!win.now; onTapped: win.openNow(art) }
            HoverHandler {
                enabled: !!win.now
                cursorShape: Qt.PointingHandCursor
                onHoveredChanged: if (hovered && win.moving && marquee.travel && !glide.running) glide.start()
            }
        }
        Ink {
            id: byline
            property real slide: 0
            x: marquee.x
            y: bar.lower - height / 2 - 5 + slide
            width: Math.min(implicitWidth, marquee.width - (retry.visible ? retry.width + Theme.s2 : 0))
            color: artistHover.hovered ? Theme.ink : Theme.muted
            text: !win.now ? "Choose a song" : win.playback.status === "Failed" ? "Couldn’t play this song" : win.playback.status === "Loading" ? "Buffering…" : win.now.artist
            TapHandler { enabled: !!win.now; onTapped: win.artistPage(win.now.artist, win.now.artist) }
            HoverHandler { id: artistHover; enabled: !!win.now; cursorShape: Qt.PointingHandCursor }
        }
        Act {
            id: retry
            visible: win.playback.status === "Failed"
            anchors.right: parent.right
            anchors.verticalCenter: byline.verticalCenter
            glyph: "refresh-cw"
            text: "Retry"
            outlined: true
            pill: true
            implicitHeight: Theme.target
            size: 14
            onClicked: win.send("toggle")
        }
    }

    Item {
        id: centre
        x: bar.wing
        width: bar.middle
        height: parent.height
        Spectrum {
            width: parent.width - 2 * (Theme.s12 - Theme.s1)
            anchors.horizontalCenter: parent.horizontalCenter
            y: Theme.s2
            height: 38
            aperture: controls.width + Theme.s6
            live: bar.playing && !win.playback.embed
            opacity: win.now ? 1 : 0.45
            Behavior on opacity { NumberAnimation { duration: win.shortMs } }
        }
        Row {
            id: controls
            anchors.horizontalCenter: parent.horizontalCenter
            y: bar.upper - height / 2
            spacing: Theme.s1
            Act { anchors.verticalCenter: parent.verticalCenter; glyph: "shuffle"; hint: "Shuffle queue"; enabled: win.queue.length > 1; onClicked: win.send("shuffle") }
            Act { anchors.verticalCenter: parent.verticalCenter; glyph: "skip-back"; hint: "Previous"; enabled: !!win.now; onClicked: win.send("previous") }
            Act {
                id: playButton
                Morph { anchors.centerIn: parent; width: 20; height: 20; playing: bar.playing }
                primary: true
                circle: true
                implicitWidth: 40
                implicitHeight: 40
                enabled: !!win.now
                hint: win.playback.status === "Failed" ? "Retry play" : bar.playing ? "Pause (Space)" : "Play (Space)"
                onClicked: win.send("toggle")
            }
            Act { anchors.verticalCenter: parent.verticalCenter; glyph: "skip-forward"; hint: "Next"; enabled: win.queue.length > 1; onClicked: win.send("next") }
            Act {
                anchors.verticalCenter: parent.verticalCenter
                glyph: win.playback.repeat === "One" ? "repeat-1" : "repeat"
                chosen: ["One", "All"].includes(win.playback.repeat)
                hint: "Repeat: " + (win.playback.repeat || "Off")
                onClicked: win.send("repeat")
            }
        }
        RowLayout {
            width: parent.width
            height: Theme.target
            y: bar.lower - height / 2
            spacing: Theme.s1
            Ink {
                Layout.preferredWidth: Theme.s12 - Theme.s2
                text: win.time(seek.pressed ? seek.value : win.position)
                numeric: true
                font.pixelSize: Theme.smallPx
                color: Theme.muted
                horizontalAlignment: Text.AlignRight
            }
            SeekBar {
                id: seek
                Layout.fillWidth: true
                Layout.fillHeight: true
                enabled: !!win.playback.duration
                to: win.playback.duration || 1
                reading: win.position
            }
            Ink {
                Layout.preferredWidth: Theme.s12 - Theme.s2
                text: win.time(win.playback.duration)
                numeric: true
                font.pixelSize: Theme.smallPx
                color: Theme.muted
            }
        }
    }

    Item {
        id: tools
        anchors.right: parent.right
        anchors.rightMargin: Theme.s3
        width: actions.width
        height: parent.height
        Row {
            id: actions
            y: bar.upper - height / 2
            spacing: 2
            TrackActions { song: win.now; enabled: !!win.now; anchors.verticalCenter: parent.verticalCenter }
            Item { width: Theme.s1; height: 1 }
            Act { glyph: "mic-vocal"; hint: "Lyrics"; chosen: win.page === "Now" && win.screenItem?.tab === 0; onClicked: win.go("Lyrics") }
            Act { id: queueButton; glyph: "list-music"; hint: "Queue"; chosen: win.page === "Queue" || (win.page === "Now" && win.screenItem?.tab === 1); onClicked: win.openNow(art, 1) }
            Act { glyph: "picture-in-picture-2"; hint: "Mini player"; chosen: win.miniOpen; onClicked: win.miniOpen = !win.miniOpen }
            Act { id: tune; glyph: "gauge"; hint: "Speed, pitch and reverb"; chosen: win.shaped; onClicked: tuneMenu.opened ? tuneMenu.close() : tuneMenu.get().under(tune) }
            Act { id: extra; glyph: "ellipsis"; hint: win.playback.sleep ? "Sleep timer is on" : "Sleep timer, loop and more"; chosen: !!win.playback.sleep || !!win.playback.section || win.karaoke || !!win.remote?.url || !!win.together?.role; onClicked: playerMenu.opened ? playerMenu.close() : playerMenu.get().under(extra) }
        }
        RowLayout {
            // In a narrow window the buttons above reach past the length of the song.
            width: Math.min(parent.width, bar.wing - Theme.s3 - Theme.s2)
            anchors.right: parent.right
            height: Theme.target
            y: bar.lower - height / 2
            spacing: 0
            Act {
                implicitWidth: Theme.control
                implicitHeight: Theme.target
                size: 17
                glyph: win.playback.volume ? "volume-2" : "volume-x"
                hint: win.playback.volume ? "Mute" : "Restore volume"
                onClicked: {
                    if (win.playback.volume) bar.savedVolume = win.playback.volume
                    win.send("volume", win.playback.volume ? 0 : bar.savedVolume)
                }
            }
            Bar {
                id: volume
                Layout.fillWidth: true
                Layout.fillHeight: true
                reading: win.playback.volume || 0
                Accessible.name: "Volume"
                onMoved: win.send("volume", value)
                onReadingChanged: if (win.moving) swell.restart()
                // A dotted wave rises with the volume and settles again.
                Matrix {
                    id: surge
                    property real high: 0
                    x: Theme.s2
                    y: -Theme.s2
                    width: parent.width - Theme.s4
                    height: Theme.s6
                    mode: 5
                    level: volume.reading
                    phase: visible ? win.clock : 0
                    opacity: high
                    visible: high > 0.01
                    Accessible.ignored: true
                    SequentialAnimation {
                        id: swell
                        NumberAnimation { target: surge; property: "high"; to: 1; duration: Theme.hoverMs }
                        PauseAnimation { duration: 500 }
                        NumberAnimation { target: surge; property: "high"; to: 0; duration: Theme.pageMs }
                    }
                }
            }
            Ink {
                Layout.preferredWidth: 38
                Layout.rightMargin: Theme.s2
                horizontalAlignment: Text.AlignRight
                numeric: true
                font.pixelSize: Theme.smallPx
                color: Theme.muted
                text: Math.round((win.playback.volume || 0) * 100) + "%"
            }
        }
    }
}
