import QtQuick

// The scene, the time and the cover after a while without a touch. Any movement ends it.
Item {
    id: saver
    property bool on: false
    property date now: new Date()
    signal ended()
    visible: opacity > 0.01
    opacity: on ? 1 : 0
    enabled: on
    Behavior on opacity { NumberAnimation { duration: win.moving ? (saver.on ? 1400 : Theme.transitionMs) : 0 } }
    onOnChanged: if (on) { now = new Date(); forceActiveFocus() }
    Keys.onPressed: event => { saver.ended(); event.accepted = true }
    Timer { interval: 1000; repeat: true; running: saver.visible; onTriggered: saver.now = new Date() }
    Loader {
        anchors.fill: parent
        active: saver.visible
        sourceComponent: Item {
            Field { anchors.fill: parent; kind: win.sceneKind; animated: win.moving; light: 0.8 }
            // Slow drift keeps still shapes from staying on one place of the screen.
            Column {
                x: Theme.s16 + (0.5 + 0.5 * Math.sin(win.clock * 0.021)) * Math.max(0, parent.width - width - 2 * Theme.s16)
                y: Theme.s16 + (0.5 + 0.5 * Math.cos(win.clock * 0.017)) * Math.max(0, parent.height - height - 2 * Theme.s16)
                spacing: Theme.s4
                Wordmark { size: Math.min(220, saver.width * 0.17); pitch: Math.max(4, Math.round(size / 26 * dpr)); text: saver.now.toLocaleTimeString(Qt.locale(), Locale.ShortFormat).replace(/\s?[AP]M/i, "") }
                Row {
                    visible: !!win.now
                    spacing: Theme.s4
                    Art { width: 88; height: 88; url: win.now?.cover || "" }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(420, saver.width * 0.4)
                        Ink { width: parent.width; text: win.now?.title || ""; font.pixelSize: Theme.sectionPx; font.bold: true }
                        Ink { width: parent.width; text: win.now?.artist || ""; font.pixelSize: Theme.cardPx; color: Theme.muted }
                    }
                }
            }
        }
    }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.BlankCursor
        property point from: Qt.point(-1, -1)
        onPositionChanged: mouse => {
            if (from.x < 0) from = Qt.point(mouse.x, mouse.y);
            else if (Math.hypot(mouse.x - from.x, mouse.y - from.y) > 6) { from = Qt.point(-1, -1); saver.ended() }
        }
        onPressed: saver.ended()
        onWheel: saver.ended()
    }
}
