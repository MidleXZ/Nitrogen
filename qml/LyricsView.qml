import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts

// Synced lyrics: large, left-aligned lines with the active line bright and bold, auto-centered; click a line to seek.
Item {
    id: view
    property bool manual: false
    readonly property bool blank: !loading && !lines.length && !instrumental && !hasPlain
    readonly property bool gap: lines.length > 0 && (current < 0 || !lines[current]?.text ||
        (current + 1 < lines.length && lines[current + 1].time - lines[current].time > 9 && win.playback.position > lines[current].time + 5))
    property var lines: win.lyrics.lines || []
    readonly property int current: Math.min(lines.length - 1, win.playback.line ?? -1)
    readonly property Item currentRow: current >= 0 && current < delegates.count ? delegates.itemAt(current) : null
    readonly property real centerError: currentRow ? currentRow.y + currentRow.height / 2 - flick.contentY - flick.height / 2 : Infinity
    property bool hasPlain: (win.lyrics.plain || "").length > 0
    property bool loading: !!win.now && (win.lyrics.message === "Looking for lyrics…" || (!win.lyrics.message && !(win.lyrics.lines || []).length && !(win.lyrics.plain || "").length))
    property bool instrumental: !!win.now && win.lyrics.message === "Instrumental"
    property bool unavailable: !!win.now && !loading && !lines.length && !hasPlain && !instrumental
    property real textSize: width < 700 ? 28 : Theme.lyricPx + 2
    readonly property real sidePad: Theme.s6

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
                    height: lineText.implicitHeight + 26
                    Ink {
                        id: lineText
                        x: view.sidePad
                        width: (parent.width - view.sidePad * 2) / 1.05
                        anchors.verticalCenter: parent.verticalCenter
                        wrapMode: Text.Wrap
                        elide: Text.ElideNone
                        font.pixelSize: view.textSize
                        font.weight: Font.Bold
                        font.letterSpacing: -0.4
                        scale: row.active && win.moving ? 1.05 : 1
                        transformOrigin: Item.Left
                        Behavior on scale { enabled: win.moving; NumberAnimation { duration: win.moving ? Theme.transitionMs : 0; easing.type: Easing.OutCubic } }
                        // Lyrics only carry a time per line. Words share it by their length.
                        readonly property bool worded: row.active && prefs.words && !view.manual
                        readonly property int sung: {
                            const line = row.modelData.text || "";
                            if (!worded) return line.length;
                            const next = view.lines[row.index + 1]?.time ?? win.playback.duration;
                            const span = Math.max(0.6, Math.min(next - row.modelData.time, 0.9 + line.length * 0.085) * 0.92);
                            const part = (win.playback.position - row.modelData.time + 0.12) / span;
                            const at = Math.max(0, Math.min(1, part)) * line.length;
                            if (at >= line.length) return line.length;
                            const end = line.indexOf(" ", Math.floor(at));
                            return end < 0 ? line.length : end;
                        }
                        function plain(t) { return t.replace(/&/g, "&amp;").replace(/</g, "&lt;") }
                        textFormat: worded ? Text.StyledText : Text.PlainText
                        text: worded ? plain(row.modelData.text.slice(0, sung)) + "<font color='" + Theme.lyricRest + "'>" + plain(row.modelData.text.slice(sung)) + "</font>" : row.modelData.text || ""
                        color: row.active ? Theme.ink : rowHover.hovered ? Theme.accent : row.index < view.current ? Theme.lyricPast : Theme.lyricNext
                        Behavior on color {
                            ColorAnimation {
                                duration: win.moving ? Theme.transitionMs : 0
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
        x: view.sidePad
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.s6
        visible: view.loading && !view.lines.length
        Repeater {
            model: [0.72, 0.46, 0.84, 0.56]
            Skeleton {
                required property real modelData
                height: 24
                rounding: 9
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
            font.pixelSize: view.textSize
            lineHeight: 1.35
            color: Theme.ink
            text: win.lyrics.plain || ""
        }
    }
    StateMessage {
        anchors.centerIn: parent
        width: Math.min(parent.width, 480)
        height: implicitHeight
        visible: view.blank
        centered: true
        art: win.playback.status === "Failed" ? "audio-lines" : "mic-vocal"
        title: !win.now ? "Lyrics follow the music" : win.playback.status === "Failed" ? "This song couldn’t play" : view.unavailable ? "No lyrics for this song" : "Looking for lyrics"
        message: !win.now ? "Play a song and each line lights up as it is sung." : win.playback.status === "Failed" ? (win.playback.error || "Check your connection and try again.") : view.unavailable ? "They may not be published yet. You can check again." : ""
        action: !win.now ? "Find songs" : win.playback.status === "Failed" || view.unavailable ? "Try again" : ""
        glyph: win.now ? "refresh-cw" : "search"
        onTriggered: !win.now ? win.focusSearch() : win.playback.status === "Failed" ? win.send("toggle") : win.send("lyricsRetry")
    }
    // Breathing dots hold the current line's place through an instrumental gap.
    Row {
        readonly property bool worded: !!view.lines[view.current]?.text
        x: view.lines.length ? view.sidePad : (view.width - width) / 2
        readonly property Item beside: view.currentRow || (delegates.count > 0 ? delegates.itemAt(0) : null)
        readonly property real clear_: (beside?.height || 0) / 2 + Theme.s2
        y: (view.height - height) / 2 + (!view.lines.length ? 0 : view.current < 0 ? -clear_ : worded ? clear_ : 0)
        visible: !view.manual && (view.gap || view.instrumental)
        spacing: Theme.s2
        Repeater {
            model: 3
            Rectangle {
                required property int index
                readonly property real breath: visible && win.moving ? 0.5 + 0.5 * Math.sin(win.clock * 2.2 - index * 0.9) : 1
                width: Theme.s3
                height: width
                radius: width / 2
                color: Theme.mint
                scale: 0.7 + 0.3 * breath
                opacity: 0.35 + 0.65 * breath
            }
        }
    }
}
