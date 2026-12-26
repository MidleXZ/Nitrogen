import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Window

// Compact always-on-top player that mirrors the main window's playback state.
Window {
    id: mini
    width: 380
    height: 92
    visible: win.miniOpen
    title: "Nitrogen Mini Player"
    flags: Qt.Window | Qt.WindowStaysOnTopHint | Qt.FramelessWindowHint
    color: "transparent"
    readonly property bool playing: win.playback.status === "Playing"
    onClosing: win.miniOpen = false
    Rectangle {
        anchors.fill: parent
        anchors.margins: 8
        radius: Theme.rCard
        color: Theme.raisedSolid
        border.width: 1
        border.color: Theme.edge
        RectangularShadow {
            anchors.fill: parent
            radius: Theme.rCard
            blur: 20
            offset: Qt.vector2d(0, 6)
            color: Theme.shadow
        }
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Theme.s3
            anchors.rightMargin: Theme.s2
            spacing: Theme.s3
            Item {
                Layout.preferredWidth: 56
                Layout.preferredHeight: 56
                Art {
                    anchors.fill: parent
                    rounding: Theme.rButton
                    url: win.now?.cover || ""
                }
                HoverHandler {
                    cursorShape: Qt.PointingHandCursor
                }
                TapHandler {
                    onTapped: win.bringMain()
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.topMargin: Theme.s3
                Layout.bottomMargin: Theme.s2
                spacing: 0
                Ink {
                    Layout.fillWidth: true
                    text: win.now?.title || "Nothing playing"
                    font.bold: true
                    font.pixelSize: Theme.bodyPx
                }
                Ink {
                    Layout.fillWidth: true
                    text: win.now?.artist || "Choose a song"
                    color: Theme.muted
                    font.pixelSize: Theme.smallPx
                }
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        height: 4
                        radius: 2
                        color: Theme.track
                        Rectangle {
                            height: parent.height
                            radius: parent.radius
                            width: parent.width * Math.max(0, Math.min(1, win.playback.duration ? (win.playback.position || 0) / win.playback.duration : 0))
                            Behavior on width {
                                enabled: win.moving
                                NumberAnimation { duration: win.moving ? Theme.transitionMs : 0; easing.type: Easing.Linear }
                            }
                            color: Theme.mint
                        }
                    }
                }
            }
            Act {
                implicitWidth: 32
                implicitHeight: 32
                size: 17
                glyph: "skip-back"
                hint: "Previous"
                enabled: !!win.now
                onClicked: win.send("previous")
            }
            Act {
                primary: true
                circle: true
                implicitWidth: 38
                implicitHeight: 38
                size: 18
                glyph: mini.playing ? "pause" : "play"
                hint: mini.playing ? "Pause" : "Play"
                enabled: !!win.now
                onClicked: win.send("toggle")
            }
            Act {
                implicitWidth: 32
                implicitHeight: 32
                size: 17
                glyph: "skip-forward"
                hint: "Next"
                enabled: win.queue.length > 1
                onClicked: win.send("next")
            }
            Act {
                implicitWidth: 32
                implicitHeight: 32
                size: 17
                glyph: "x"
                hint: "Close mini player"
                onClicked: win.miniOpen = false
            }
        }
        DragHandler {
            target: null
            onActiveChanged: if (active)
                mini.startSystemMove()
        }
    }
}
