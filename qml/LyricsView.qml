import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts

// Synced lyrics: large, left-aligned lines with the active line bright and scaled up, auto-centered; click a line to seek.
Item {
    id: view
    property bool compact: false
    property bool hero: false
    property var lines: win.lyrics.lines || []
    property int activeLine: win.playback.line ?? -1
    property int current: lines.length ? Math.max(0, Math.min(lines.length - 1, activeLine)) : -1
    property bool hasPlain: (win.lyrics.plain || "").length > 0
    property bool loading: !!win.now && (win.lyrics.message === "Looking for lyrics…" || (!win.lyrics.message && !(win.lyrics.lines || []).length && !(win.lyrics.plain || "").length))
    property bool instrumental: !!win.now && win.lyrics.message === "Instrumental"
    property bool unavailable: !!win.now && !loading && !lines.length && !hasPlain && !instrumental
    property real textSize: view.hero ? 25 : view.compact ? 18 : 22
    readonly property bool wide: !view.compact
    readonly property real sidePad: view.wide ? Theme.s6 : Theme.s2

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
    onCurrentChanged: Qt.callLater(() => resync(true))
    onLinesChanged: Qt.callLater(() => resync(false))
    onHeightChanged: Qt.callLater(() => resync(false))
    onHeroChanged: Qt.callLater(() => resync(false))
    Component.onCompleted: Qt.callLater(() => resync(false))

    Flickable {
        id: flick
        anchors.fill: parent
        visible: view.lines.length > 0 && !view.loading
        clip: true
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
                height: Math.max(0, flick.height / 2 - view.textSize)
            }
            Repeater {
                model: view.lines
                Item {
                    id: row
                    required property var modelData
                    required property int index
                    property bool active: index === view.current
                    property bool past: view.current >= 0 && index < view.current
                    width: column.width
                    height: lineText.implicitHeight + (view.hero ? 26 : view.compact ? 12 : 20)
                    Ink {
                        id: lineText
                        x: view.sidePad
                        width: parent.width - view.sidePad * 2
                        anchors.verticalCenter: parent.verticalCenter
                        horizontalAlignment: view.wide ? Text.AlignLeft : Text.AlignHCenter
                        wrapMode: Text.Wrap
                        elide: Text.ElideNone
                        font.pixelSize: view.textSize
                        font.weight: row.active ? Font.Bold : Font.Medium
                        text: row.modelData.text || "♪"
                        color: row.active ? Theme.ink : Theme.muted
                        opacity: row.active ? 1 : row.past ? 0.34 : rowHover.hovered ? 0.75 : 0.5
                        transform: Scale {
                            origin.x: view.wide ? 0 : lineText.width / 2
                            origin.y: lineText.height / 2
                            xScale: row.active ? (view.hero ? 1.2 : 1.1) : 1
                            Behavior on xScale {
                                enabled: win.moving
                                NumberAnimation {
                                    duration: 240
                                    easing.type: Easing.OutCubic
                                }
                            }
                        }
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
                        id: rowHover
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
                height: Math.max(0, flick.height / 2 - view.textSize)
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
                position: 0.14
                color: "#ff000000"
            }
            GradientStop {
                position: 0.86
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
        spacing: Theme.s3 + 2
        visible: view.loading && !view.lines.length
        Repeater {
            model: [0.72, 0.46, 0.84, 0.56]
            Skeleton {
                required property real modelData
                anchors.horizontalCenter: parent.horizontalCenter
                height: view.hero ? 24 : 18
                radius: 9
                width: Math.max(80, Math.min(460, view.width - 60) * modelData)
            }
        }
    }
    Flickable {
        id: plainView
        anchors.fill: parent
        visible: !view.loading && !view.lines.length && !view.instrumental && view.hasPlain
        clip: true
        contentWidth: width
        contentHeight: plainText.implicitHeight + Theme.s8
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: VBar {}
        Ink {
            id: plainText
            x: view.sidePad
            y: Theme.s4
            width: plainView.width - view.sidePad * 2
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            horizontalAlignment: view.wide ? Text.AlignLeft : Text.AlignHCenter
            font.pixelSize: view.hero ? 21 : view.compact ? 16 : 19
            lineHeight: 1.35
            color: Theme.ink
            text: win.lyrics.plain || ""
        }
    }
    Column {
        anchors.centerIn: parent
        spacing: Theme.s3 + 2
        width: parent.width - Theme.s12
        visible: !view.loading && !view.lines.length && !view.instrumental && !view.hasPlain
        Ink {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(parent.width, 440)
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            font.pixelSize: view.compact ? 16 : 20
            color: Theme.muted
            text: !win.now ? "Play a song to follow its lyrics." : win.playback.status === "Failed" ? "Couldn't play this song. " + (win.playback.error || "Check your connection and retry.") : view.unavailable ? "Lyrics aren't available for this track. Check your connection and try again." : "Looking for lyrics…"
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
