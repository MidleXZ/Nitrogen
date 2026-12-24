import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts

Item {
    id: view
    property bool compact: false
    property var lines: win.lyrics.lines || []
    property int activeLine: win.playback.line ?? -1
    property int current: lines.length ? Math.max(0, Math.min(lines.length - 1, activeLine)) : -1
    property bool hasPlain: (win.lyrics.plain || "").length > 0
    property bool loading: !!win.now && win.lyrics.message === "Looking for lyricsâ€¦"
    property bool instrumental: !!win.now && win.lyrics.message === "Instrumental"
    property bool unavailable: !!win.now && !loading && !lines.length && !hasPlain && !instrumental
    property real textSize: compact ? 19 : 24

    function resync(animate) {
        if (!lines.length || !flick.height)
            return;
        const item = column.children[current + 1];
        if (!item)
            return;
        const top = item.y + item.height / 2 - flick.height / 2;
        const furthest = Math.max(0, flick.contentHeight - flick.height);
        const target = Math.max(0, Math.min(furthest, top));
        if (animate && win.moving) {
            follow.to = target;
            follow.restart();
        } else {
            follow.stop();
            flick.contentY = target;
        }
    }
    onCurrentChanged: resync(true)
    onLinesChanged: Qt.callLater(() => resync(false))
    onHeightChanged: Qt.callLater(() => resync(false))
    Component.onCompleted: Qt.callLater(() => resync(false))

    Flickable {
        id: flick
        anchors.fill: parent
        visible: view.lines.length > 0 && !view.loading
        clip: false
        contentWidth: width
        contentHeight: column.height
        boundsBehavior: Flickable.StopAtBounds
        onMovementStarted: follow.stop()
        layer.enabled: true
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: fadeMask
            maskThresholdMin: 0.25
            maskSpreadAtMin: 0.5
        }
        NumberAnimation {
            id: follow
            target: flick
            property: "contentY"
            duration: win.moving ? 420 : 0
            easing.type: Easing.OutCubic
        }
        Column {
            id: column
            width: flick.width
            Item {
                width: 1
                height: Math.max(0, flick.height / 2 - 28)
            }
            Repeater {
                model: view.lines
                Item {
                    id: row
                    required property var modelData
                    required property int index
                    property bool active: index === view.activeLine
                    property bool past: view.activeLine >= 0 && index < view.activeLine
                    width: column.width
                    height: lineText.implicitHeight + (view.compact ? 12 : 20)
                    Ink {
                        id: lineText
                        width: parent.width - (view.compact ? 20 : 64)
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.verticalCenter: parent.verticalCenter
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.Wrap
                        elide: Text.ElideNone
                        font.pixelSize: view.textSize
                        font.bold: row.active
                        text: row.modelData.text || "â™ª"
                        color: row.active ? win.accent : row.past ? Theme.muted : Theme.ink
                        opacity: row.active ? 1 : row.past ? 0.4 : 0.72
                        Behavior on opacity {
                            NumberAnimation {
                                duration: win.shortMs
                            }
                        }
                        Behavior on color {
                            ColorAnimation {
                                duration: win.shortMs
                            }
                        }
                    }
                    HoverHandler {
                        cursorShape: row.modelData.text ? Qt.PointingHandCursor : Qt.ArrowCursor
                    }
                    TapHandler {
                        enabled: !!row.modelData.text
                        onTapped: win.send("seek", row.modelData.time)
                    }
                }
            }
            Item {
                width: 1
                height: Math.max(0, flick.height / 2 - 28)
            }
        }
    }
    Rectangle {
        id: fadeMask
        anchors.fill: flick
        visible: false
        layer.enabled: true
        gradient: Gradient {
            GradientStop {
                position: 0.0
                color: "transparent"
            }
            GradientStop {
                position: 0.16
                color: "#ff000000"
            }
            GradientStop {
                position: 0.84
                color: "#ff000000"
            }
            GradientStop {
                position: 1.0
                color: "transparent"
            }
        }
    }
    Column {
        anchors.centerIn: parent
        spacing: 14
        visible: view.loading && !view.lines.length
        Repeater {
            model: [0.72, 0.46, 0.84, 0.56]
            Skeleton {
                required property real modelData
                anchors.horizontalCenter: parent.horizontalCenter
                height: view.compact ? 16 : 20
                radius: 8
                width: Math.max(80, Math.min(420, view.width - 60) * modelData)
            }
        }
    }
    Flickable {
        id: plainView
        anchors.fill: parent
        visible: !view.loading && !view.lines.length && !view.instrumental && view.hasPlain
        clip: true
        contentWidth: width
        contentHeight: plainText.implicitHeight + 32
        boundsBehavior: Flickable.StopAtBounds
        VBar.vertical: VBar {}
        Ink {
            id: plainText
            x: 10
            y: 8
            width: plainView.width - 24
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            horizontalAlignment: Text.AlignHCenter
            font.pixelSize: view.compact ? 16 : 18
            lineHeight: 1.3
            color: Theme.ink
            text: win.lyrics.plain || ""
        }
    }
    Column {
        anchors.centerIn: parent
        spacing: 14
        width: parent.width - 40
        visible: !view.loading && !view.lines.length && !view.instrumental && !view.hasPlain
        Ink {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(parent.width, 420)
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            font.pixelSize: view.compact ? 16 : 20
            color: Theme.muted
            text: !win.now ? "Play a song to follow its lyrics." : win.playback.status === "Failed" ? "Couldn't play this song. " + (win.playback.error || "Check your connection and retry.") : view.unavailable ? "Lyrics aren't available for this track. Check your connection and try again." : "Looking for lyricsâ€¦"
        }
        Act {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: view.unavailable && win.playback.status !== "Failed"
            text: "Retry"
            glyph: "refresh-cw"
            outlined: true
            onClicked: win.send("lyricsRetry")
        }
        Act {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: !!win.now && win.playback.status === "Failed"
            text: "Retry play"
            glyph: "refresh-cw"
            outlined: true
            onClicked: win.send("toggle")
        }
    }
    Ink {
        anchors.centerIn: parent
        visible: view.instrumental && !view.loading && !view.lines.length
        font.pixelSize: view.compact ? 20 : 24
        font.bold: true
        color: Theme.ink
        text: "Instrumental"
    }
}
