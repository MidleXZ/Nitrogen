import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts

// Now Playing: large cover with title and artist below on the left; Lyrics and Queue tabs on the right.
Item {
    id: root
    property int tab: 0
    Component.onCompleted: win.nowCover = big
    Component.onDestruction: if (win.nowCover === big)
        win.nowCover = null
    readonly property var queue: win.queue || []
    readonly property int currentIndex: win.playback.index ?? -1
    readonly property bool playing: win.playback.status === "Playing"
    Rectangle {
        anchors.fill: parent
        anchors.margins: -win.pad + 3
        radius: Theme.rPanel
        gradient: Gradient {
            GradientStop {
                position: 0
                color: Qt.rgba(Theme.blue.r, Theme.blue.g, Theme.blue.b, 0.22)
            }
            GradientStop {
                position: 0.55
                color: Qt.rgba(Theme.night.r, Theme.night.g, Theme.night.b, 0.05)
            }
            GradientStop {
                position: 1
                color: Qt.rgba(Theme.jade.r, Theme.jade.g, Theme.jade.b, 0.18)
            }
        }
    }
    RowLayout {
        anchors.fill: parent
        spacing: Theme.s8
        // Left: cover and track identity
        ColumnLayout {
            Layout.preferredWidth: Math.min(420, root.width * 0.44)
            Layout.fillWidth: false
            Layout.fillHeight: true
            spacing: Theme.s3
            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.s2
                Act {
                    glyph: "arrow-left"
                    hint: "Back"
                    onClicked: win.back()
                }
                Ink {
                    text: "Now Playing"
                    font.pixelSize: Theme.sectionPx - 2
                    font.bold: true
                    Layout.fillWidth: true
                }
            }
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 150
                // Faint glow behind the cover only.
                Rectangle {
                    anchors.centerIn: parent
                    width: Math.min(parent.width, parent.height) * 0.86
                    height: width
                    radius: width / 2
                    color: Theme.mint
                    opacity: 0.08
                }
                Art {
                    id: big
                    anchors.centerIn: parent
                    width: Math.min(parent.width, parent.height)
                    height: width
                    rounding: Theme.rCard
                    url: win.now?.cover || ""
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: Theme.s1
                Ink {
                    Layout.fillWidth: true
                    font.pixelSize: 26
                    font.bold: true
                    text: win.now?.title || "Nothing playing"
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Theme.s2
                    Ink {
                        id: artistInk
                        Layout.fillWidth: true
                        color: Theme.muted
                        font.pixelSize: Theme.cardPx
                        font.bold: true
                        text: win.now ? win.now.artist : "Choose a song from Home or search."
                        TapHandler {
                            enabled: !!win.now
                            onTapped: win.artistPage(win.now.artist, win.now.artist)
                        }
                        HoverHandler {
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        }
                    }
                    Ink {
                        Layout.preferredWidth: Math.min(implicitWidth, 150)
                        visible: !!win.now?.album
                        color: Theme.muted
                        font.pixelSize: Theme.smallPx
                        text: win.now?.album || ""
                    }
                }
            }
            TrackActions {
                song: win.now
                enabled: !!win.now
                Layout.alignment: Qt.AlignLeft
            }
        }
        // Right: lyrics and queue tabs
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: Theme.s4
            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.s3
                Rectangle {
                    id: tabShell
                    Layout.preferredWidth: 248
                    Layout.preferredHeight: 42
                    radius: Theme.rPill
                    color: Theme.inset
                    border.width: tabLyrics.activeFocus || tabQueue.activeFocus ? 2 : 0
                    border.color: Theme.ink
                    Rectangle {
                        id: tabPill
                        x: root.tab === 0 ? 3 : tabShell.width / 2 + 1
                        anchors.verticalCenter: parent.verticalCenter
                        width: (tabShell.width - 6) / 2
                        height: tabShell.height - 6
                        radius: Theme.rPill
                        color: Theme.selected
                        Behavior on x {
                            enabled: win.moving
                            NumberAnimation {
                                duration: Theme.pageMs - 40
                                easing.type: Easing.OutCubic
                            }
                        }
                    }
                    Row {
                        anchors.fill: parent
                        anchors.margins: 3
                        Act {
                            id: tabLyrics
                            width: parent.width / 2
                            height: parent.height
                            bare: true
                            text: "Lyrics"
                            glyph: "mic-vocal"
                            chosen: root.tab === 0
                            hint: "Lyrics"
                            onClicked: root.tab = 0
                        }
                        Act {
                            id: tabQueue
                            width: parent.width / 2
                            height: parent.height
                            bare: true
                            text: "Queue"
                            glyph: "list-music"
                            chosen: root.tab === 1
                            hint: "Queue"
                            onClicked: root.tab = 1
                        }
                    }
                }
                Ink {
                    Layout.fillWidth: true
                    visible: root.tab === 0 && !!win.now
                    color: Theme.muted
                    font.pixelSize: Theme.smallPx
                    horizontalAlignment: Text.AlignRight
                    text: win.lyrics.credit || ""
                }
            }
            LyricsView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                visible: root.tab === 0
                compact: false
                hero: true
            }
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                visible: root.tab === 1
                spacing: Theme.s3
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Theme.s2
                    Ink {
                        text: "Queue"
                        font.pixelSize: Theme.cardPx + 2
                        font.bold: true
                    }
                    Ink {
                        text: root.queue.length + (root.queue.length === 1 ? " track" : " tracks")
                        color: Theme.muted
                        font.pixelSize: Theme.smallPx
                        Layout.fillWidth: true
                    }
                    Act {
                        glyph: "list-music"
                        text: "Full queue"
                        outlined: true
                        pill: true
                        hint: "Open the full queue"
                        onClicked: win.go("Queue")
                    }
                }
                Rectangle {
                    id: queueMask
                    x: nextList.x
                    y: nextList.y
                    width: nextList.width
                    height: nextList.height
                    visible: false
                    layer.enabled: true
                    gradient: Gradient {
                        GradientStop {
                            position: 0
                            color: nextList.atYBeginning ? "#ffffff" : "transparent"
                        }
                        GradientStop {
                            position: 0.04
                            color: "#ffffff"
                        }
                        GradientStop {
                            position: 0.94
                            color: "#ffffff"
                        }
                        GradientStop {
                            position: 1
                            color: nextList.atYEnd ? "#ffffff" : "transparent"
                        }
                    }
                }
                ListView {
                    id: nextList
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    layer.enabled: contentHeight > height + 1
                    layer.effect: MultiEffect {
                        maskEnabled: true
                        maskSource: queueMask
                        maskThresholdMin: 0.5
                        maskSpreadAtMin: 1
                    }
                    spacing: Theme.s1
                    model: root.queue
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.vertical: VBar {}
                    footer: Item {
                        width: 1
                        height: Theme.s2
                    }
                    delegate: Rectangle {
                        id: qLine
                        required property var modelData
                        required property int index
                        property bool active: index === root.currentIndex
                        width: nextList.width - 10
                        height: 58
                        radius: Theme.rButton
                        color: qLine.active ? Theme.selected : qHover.hovered ? Theme.inset : Theme.clear
                        Behavior on color {
                            ColorAnimation {
                                duration: win.shortMs
                            }
                        }
                        HoverHandler {
                            id: qHover
                        }
                        TapHandler {
                            acceptedButtons: Qt.RightButton
                            onTapped: (eventPoint) => win.showSongMenu(qLine.modelData, eventPoint.scenePosition.x, eventPoint.scenePosition.y)
                        }
                        Rectangle {
                            visible: qLine.active
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            width: 3
                            height: 24
                            radius: 1.5
                            color: Theme.mint
                        }
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Theme.s3
                            anchors.rightMargin: Theme.s2
                            spacing: Theme.s3
                            Item {
                                Layout.preferredWidth: 20
                                Layout.preferredHeight: 20
                                NowBars {
                                    anchors.centerIn: parent
                                    active: qLine.active
                                    playing: root.playing
                                }
                                Ink {
                                    visible: !qLine.active
                                    anchors.centerIn: parent
                                    numeric: true
                                    color: Theme.muted
                                    font.pixelSize: Theme.smallPx
                                    text: String(qLine.index + 1).padStart(2, "0")
                                }
                            }
                            Art {
                                Layout.preferredWidth: 42
                                Layout.preferredHeight: 42
                                rounding: Theme.rSmall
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
                                    font.pixelSize: Theme.bodyPx
                                }
                                Ink {
                                    Layout.fillWidth: true
                                    text: qLine.modelData.artist
                                    color: Theme.muted
                                    font.pixelSize: Theme.smallPx
                                }
                            }
                            Ink {
                                text: qLine.modelData.duration ? win.time(qLine.modelData.duration / 1000) : ""
                                numeric: true
                                color: Theme.muted
                                font.pixelSize: Theme.smallPx
                            }
                            Act {
                                glyph: qLine.active && root.playing ? "pause" : "play"
                                hint: qLine.active ? (root.playing ? "Pause" : "Play") : "Play now"
                                onClicked: qLine.active ? win.send("toggle") : win.send("at", qLine.index)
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
                        width: parent.width - Theme.s12
                        spacing: Theme.s3
                        visible: nextList.count === 0
                        Ink {
                            anchors.horizontalCenter: parent.horizontalCenter
                            color: Theme.muted
                            text: "The queue is empty."
                        }
                        Act {
                            anchors.horizontalCenter: parent.horizontalCenter
                            visible: !win.queue.length
                            text: "Search songs"
                            glyph: "search"
                            outlined: true
                            onClicked: win.focusSearch()
                        }
                    }
                }
            }
        }
    }
}
