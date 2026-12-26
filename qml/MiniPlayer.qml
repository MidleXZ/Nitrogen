import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Window

// Compact always-on-top player that mirrors the main window's playback state.
Window {
    id: mini
    width: 460
    height: 112
    visible: win.miniOpen
    title: "Nitrogen Mini Player"
    flags: Qt.Window | Qt.WindowStaysOnTopHint | Qt.FramelessWindowHint
    color: "transparent"
    readonly property bool playing: win.playback.status === "Playing"
    onClosing: win.miniOpen = false
    RectangularShadow {
        anchors.fill: card
        radius: card.radius
        blur: Theme.s4
        offset: Qt.vector2d(0, Theme.s1)
        color: Theme.shadowDeep
    }
    // The playing cover glows through the same dots behind the controls.
    Item {
        anchors.fill: card
        layer.enabled: true
        layer.effect: MultiEffect { maskEnabled: true; maskSource: cutout; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
        Rectangle { anchors.fill: parent; color: Theme.overlay }
        Echo {
            width: parent.width * 0.62
            height: parent.height
            x: parent.width - width
            visible: !!win.now
            url: win.now?.cover || ""
            place: Qt.point(0, 160)
            reach: width
            tall: 1
            light: 0.42
            phase: mini.playing && win.moving ? win.clock : 12
        }
    }
    Rectangle { id: cutout; anchors.fill: card; radius: card.radius; visible: false; layer.enabled: true }
    Rectangle {
        id: card
        anchors.fill: parent
        anchors.margins: Theme.s3
        radius: Theme.rCard
        color: Theme.clear
        border.width: 1
        border.color: Theme.edge
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Theme.s3
            anchors.rightMargin: Theme.s3
            spacing: Theme.s2
            Item {
                Layout.rightMargin: Theme.s1
                Layout.preferredWidth: Theme.s16
                Layout.preferredHeight: Theme.s16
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
                SeekBar {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.leftMargin: -Theme.s2
                    enabled: !!win.playback.duration
                    to: win.playback.duration || 1
                    reading: win.playback.position || 0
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
