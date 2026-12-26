import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts

// Synced lyrics: large, left-aligned lines with the active line bright and bold, auto-centered; click a line to seek.
Item {
    id: view
    property bool manual: false
    readonly property bool gap: lines.length > 0 && (current < 0 || !lines[current]?.text ||
        (current + 1 < lines.length && lines[current + 1].time - lines[current].time > 9 && win.playback.position > lines[current].time + 5))
    property bool compact: false
    property bool hero: false
    property var lines: win.lyrics.lines || []
    readonly property int current: Math.min(lines.length - 1, win.playback.line ?? -1)
    readonly property Item currentRow: current >= 0 && current < delegates.count ? delegates.itemAt(current) : null
    readonly property real centerError: currentRow ? currentRow.y + currentRow.height / 2 - flick.contentY - flick.height / 2 : Infinity
    property bool hasPlain: (win.lyrics.plain || "").length > 0
    property bool loading: !!win.now && (win.lyrics.message === "Looking for lyrics…" || (!win.lyrics.message && !(win.lyrics.lines || []).length && !(win.lyrics.plain || "").length))
    property bool instrumental: !!win.now && win.lyrics.message === "Instrumental"
    property bool unavailable: !!win.now && !loading && !lines.length && !hasPlain && !instrumental
    property real textSize: width < 580 ? 28 : Theme.lyricPx
    readonly property bool wide: !view.compact
    readonly property real sidePad: view.wide ? Theme.s6 : Theme.s2

    function resync(animate) {
        if (manual || !visible || !flick.height || !lines.length)
            return;
        column.forceLayout();
        const item = delegates.itemAt(Math.max(0, current));
        if (!item)
            return;
        flick.cancelFlick();
        follow.stop();
        const target = item.y + (item.height - flick.height) / 2;
        if (animate && win.moving && Math.abs(target - flick.contentY) < flick.height) {
            follow.to = target;
            follow.start();
        } else {
            flick.contentY = target;
        }
    }
    function alignNow() { resync(false); }
    function followLine() { resync(true); }
    onLinesChanged: { manual = false; Qt.callLater(alignNow) }
    onCurrentChanged: Qt.callLater(followLine)
    onVisibleChanged: if (visible) Qt.callLater(alignNow)
    onWidthChanged: Qt.callLater(alignNow)
    onHeightChanged: Qt.callLater(alignNow)
    Component.onCompleted: Qt.callLater(alignNow)
    Connections {
        target: win
        function onMovingChanged() {
            if (!win.moving) {
                follow.stop();
                Qt.callLater(view.alignNow);
            }
        }
    }

    Flickable {
        id: flick
        anchors.fill: parent
        visible: view.lines.length > 0 && !view.loading
        clip: true
        contentWidth: width
        contentHeight: column.height
        boundsBehavior: Flickable.StopAtBounds
        onMovementStarted: { follow.stop(); view.manual = true }
        ScrollBar.vertical: VBar { onPressedChanged: if (pressed) { follow.stop(); view.manual = true } }
        layer.enabled: true
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: fadeMask
            maskThresholdMin: 0.5
            maskSpreadAtMin: 0.5
        }
        SpringAnimation {
            id: follow
            target: flick
            property: "contentY"
            spring: Theme.spring
            damping: Theme.damping
            epsilon: 0.5
        }
        Column {
            id: column
            width: flick.width
            Item {
                width: 1
                height: flick.height / 2
            }
            Repeater {
                id: delegates
                model: view.lines
                onCountChanged: Qt.callLater(view.alignNow)
                Item {
                    id: row
                    required property var modelData
                    required property int index
                    property bool active: index === view.current
                    property bool keyControl: true
                    activeFocusOnTab: !!modelData.text
                    Accessible.role: Accessible.Button
                    Accessible.name: modelData.text || "Instrumental"
                    function seek() {
                        view.manual = false
                        win.send("seek", modelData.time)
                        Qt.callLater(view.followLine)
                    }
                    Keys.onReturnPressed: seek()
                    Keys.onSpacePressed: seek()
                    onActiveFocusChanged: if (activeFocus) {
                        view.manual = true
                        follow.stop()
                        flick.contentY = y + (height - flick.height) / 2
                    }
                    Rectangle { anchors.fill: parent; color: Theme.clear; radius: Theme.rButton; border.width: row.activeFocus ? 2 : 0; border.color: Theme.mint }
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
                        scale: row.active && win.moving ? 1.035 : 1
                        transformOrigin: Item.Left
                        Behavior on scale { enabled: win.moving; NumberAnimation { duration: win.moving ? Theme.transitionMs : 0; easing.type: Easing.OutCubic } }
                        text: row.modelData.text || ""
                        color: row.active ? Theme.mint : rowHover.hovered ? Theme.ink : row.index < view.current ? Theme.faint : Theme.muted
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
                        onTapped: row.seek()
                    }
                }
            }
            Item {
                width: 1
                height: flick.height / 2
            }
        }
    }
    Act {
        visible: view.manual && view.lines.length > 0
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Theme.s3
        text: "Back to current line"
        glyph: "audio-lines"
        pill: true
        primary: true
        onClicked: {
            view.manual = false
            flick.cancelFlick()
            view.resync(true)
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
                color: Theme.clear
            }
            GradientStop {
                position: Math.min(0.5, Theme.s16 / Math.max(1, flick.height))
                color: Theme.mask
            }
            GradientStop {
                position: 1 - Math.min(0.5, Theme.s16 / Math.max(1, flick.height))
                color: Theme.mask
            }
            GradientStop {
                position: 1.0
                color: Theme.clear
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
            font.pixelSize: view.textSize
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
    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        y: view.lines.length ? Theme.s2 : (view.height - height) / 2
        visible: !view.manual && (view.gap || view.instrumental)
        spacing: Theme.s2
        Repeater {
            model: 3
            Rectangle {
                required property int index
                width: Theme.s2
                height: width
                radius: width / 2
                color: Theme.mint
                opacity: visible && win.moving ? 0.62 + 0.36 * Math.sin(win.clock * 3 - index) : 1
            }
        }
    }
}
