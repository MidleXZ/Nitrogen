import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Window

// Compact always-on-top player that mirrors the main window's playback state.
Window {
    id: mini
    minimumWidth: 360
    minimumHeight: 112
    maximumWidth: 720
    maximumHeight: 860
    width: 460
    height: 112
    title: "Nitrogen Mini Player"
    // Without this the system hides the mini player along with a minimized main window.
    transientParent: null
    // A tool window stays off the Windows taskbar. On macOS it would hide with the app.
    flags: (Qt.platform.os === "windows" ? Qt.Tool : Qt.Window) | Qt.WindowStaysOnTopHint | Qt.FramelessWindowHint
    color: "transparent"
    // Read by Qt when the window is shown: minimizing must not take the keyboard from the next app.
    property bool _q_showWithoutActivating: win.miniAuto
    readonly property bool playing: win.playback.status === "Playing"
    // Room for a large cover above the controls.
    readonly property bool tall: card.height >= card.width * 0.85
    // Only the words, as long as the song has any.
    readonly property bool lyrics: prefs.miniStyle === 3 && lines.length > 0
    readonly property var lines: win.lyrics.lines || []
    readonly property int line: Math.min(lines.length - 1, win.playback.line ?? -1)
    function words(at) { return lines[at]?.text || (at === line ? "…" : "") }
    readonly property bool open: win.miniOpen
    onOpenChanged: visible = open
    Component.onCompleted: {
        backend.pace(mini);
        width = Math.max(minimumWidth, Math.min(maximumWidth, prefs.miniWidth));
        height = Math.max(minimumHeight, Math.min(maximumHeight, prefs.miniHeight));
        // Bottom right, clear of a taskbar, until it is moved.
        x = win.miniAt ? win.miniAt.x : win.screen.virtualX + win.screen.width - width - Theme.s3;
        y = win.miniAt ? win.miniAt.y : win.screen.virtualY + win.screen.height - height - Theme.s16;
        visible = open;
    }
    onXChanged: if (visible) win.miniAt = Qt.point(x, y)
    onYChanged: if (visible) win.miniAt = Qt.point(x, y)
    onWidthChanged: if (visible) prefs.miniWidth = width
    onHeightChanged: if (visible) prefs.miniHeight = height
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
        layer.effect: Round { corner: card.radius }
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
    Rectangle {
        id: card
        anchors.fill: parent
        anchors.margins: Theme.s3
        radius: Theme.rCard
        color: Theme.clear
        border.width: 1
        border.color: Theme.edge
        GridLayout {
            anchors.fill: parent
            anchors.leftMargin: mini.tall ? Theme.s4 : Theme.s3
            anchors.rightMargin: mini.tall ? Theme.s4 : Theme.s3 + close.width + Theme.s2
            anchors.topMargin: mini.tall ? Theme.s4 : 0
            anchors.bottomMargin: mini.tall ? Theme.s4 : 0
            columns: mini.tall ? 1 : 3
            columnSpacing: Theme.s2
            rowSpacing: Theme.s2
            Item {
                // Tall leaves a gutter beside the cover for the close button.
                readonly property real side: mini.tall ? Math.min(card.width - 96, card.height - 156) : Math.min(card.height - Theme.s6, card.width * 0.4)
                Layout.alignment: Qt.AlignCenter
                Layout.rightMargin: mini.tall ? 0 : Theme.s1
                visible: mini.tall || !mini.lyrics
                Layout.preferredWidth: mini.lyrics ? card.width - Theme.s8 : side
                Layout.preferredHeight: mini.lyrics ? card.height - 156 : side
                MiniSleeve {
                    anchors.fill: parent
                    visible: !mini.lyrics
                    playing: mini.playing
                }
                Column {
                    visible: mini.lyrics
                    width: parent.width
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.s3
                    Repeater {
                        model: [-1, 0, 1]
                        Ink {
                            required property int modelData
                            width: parent.width
                            text: mini.words(mini.line + modelData)
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.Wrap
                            maximumLineCount: 3
                            font.bold: true
                            font.pixelSize: Math.round(Math.max(18, Math.min(34, card.width / 17)) * (modelData ? 0.72 : 1))
                            color: modelData ? Theme.lyricNext : Theme.ink
                        }
                    }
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
                Layout.fillHeight: !mini.tall
                Layout.maximumHeight: 68
                Layout.preferredHeight: 68
                Layout.topMargin: mini.tall ? 0 : Theme.s3
                Layout.bottomMargin: mini.tall ? 0 : Theme.s2
                spacing: 0
                Ink {
                    Layout.fillWidth: true
                    text: mini.lyrics && !mini.tall ? mini.words(mini.line) : win.now?.title || "Nothing playing"
                    horizontalAlignment: mini.tall ? Text.AlignHCenter : Text.AlignLeft
                    font.bold: true
                    font.pixelSize: Theme.bodyPx
                }
                Ink {
                    Layout.fillWidth: true
                    text: mini.lyrics && !mini.tall ? mini.words(mini.line + 1) : win.now?.artist || "Choose a song"
                    horizontalAlignment: mini.tall ? Text.AlignHCenter : Text.AlignLeft
                    color: Theme.muted
                    font.pixelSize: Theme.smallPx
                }
                SeekBar {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.leftMargin: -Theme.s2
                    Layout.rightMargin: mini.tall ? -Theme.s2 : 0
                    enabled: !!win.playback.duration
                    to: win.playback.duration || 1
                    reading: win.position
                }
            }
            RowLayout {
                Layout.alignment: Qt.AlignCenter
                spacing: Theme.s2
                Act {
                    // The narrowest bar keeps its room for the title.
                    visible: mini.tall || mini.width >= 420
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
            }
        }
        Act {
            id: close
            anchors.right: parent.right
            anchors.rightMargin: mini.tall ? Theme.s2 : Theme.s3
            y: mini.tall ? Theme.s2 : (parent.height - height) / 2
            implicitWidth: 32
            implicitHeight: 32
            size: 17
            glyph: "x"
            hint: "Close mini player"
            onClicked: win.miniOpen = false
        }
        DragHandler {
            target: null
            onActiveChanged: if (active)
                mini.startSystemMove()
        }
    }
    // Every edge and corner resizes, from the shadow to just inside the card.
    Repeater {
        model: [Qt.LeftEdge, Qt.RightEdge, Qt.TopEdge, Qt.BottomEdge, Qt.TopEdge | Qt.LeftEdge, Qt.BottomEdge | Qt.RightEdge, Qt.TopEdge | Qt.RightEdge, Qt.BottomEdge | Qt.LeftEdge]
        MouseArea {
            required property int modelData
            required property int index
            readonly property bool side: modelData & (Qt.LeftEdge | Qt.RightEdge)
            readonly property bool end: modelData & (Qt.TopEdge | Qt.BottomEdge)
            readonly property int reach: side && end ? 20 : Theme.s4
            width: side ? reach : mini.width - 40
            height: end ? reach : mini.height - 40
            x: modelData & Qt.LeftEdge ? 0 : side ? mini.width - width : 20
            y: modelData & Qt.TopEdge ? 0 : end ? mini.height - height : 20
            cursorShape: index < 2 ? Qt.SizeHorCursor : index < 4 ? Qt.SizeVerCursor : index < 6 ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor
            onPressed: backend.startResize(mini, modelData)
        }
    }
}
