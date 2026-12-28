import QtQuick
import QtQuick.Window

// The current line above every other window. Drag it anywhere.
Window {
    id: float_
    transientParent: null
    flags: (Qt.platform.os === "windows" ? Qt.Tool : Qt.Window) | Qt.WindowStaysOnTopHint | Qt.FramelessWindowHint
    property bool _q_showWithoutActivating: true
    title: "Nitrogen Lyrics"
    color: "transparent"
    width: 860
    height: 132
    readonly property var lines: win.lyrics.lines || []
    readonly property int at: win.playback.line ?? -1
    readonly property string line: lines[at]?.text || ""
    readonly property string next: lines.slice(at + 1).find(l => !!l.text)?.text || ""
    readonly property bool wanted: prefs.floatLyrics && !!win.now
    onWantedChanged: follow()
    Component.onCompleted: { backend.pace(float_); follow() }
    function follow() {
        if (wanted) place();
        visible = wanted;
    }
    // Back where it was left, unless that screen is gone.
    function place() {
        const s = win.screen, kept = win.numbers(prefs.lyricsAt, 2);
        const known = prefs.lyricsAt && Application.screens.some(c => kept[0] + width / 2 > c.virtualX && kept[0] + width / 2 < c.virtualX + c.width && kept[1] >= c.virtualY && kept[1] + height / 2 < c.virtualY + c.height);
        x = known ? kept[0] : s.virtualX + (s.width - width) / 2;
        y = known ? kept[1] : s.virtualY + s.height - height - 96;
    }
    onXChanged: if (visible) placing.restart()
    onYChanged: if (visible) placing.restart()
    Timer { id: placing; interval: 400; onTriggered: prefs.lyricsAt = float_.x + "," + float_.y }
    Rectangle {
        anchors.fill: parent
        radius: Theme.rPanel
        color: Qt.alpha(Theme.base, hover.hovered ? 0.86 : 0.62)
        border.width: hover.hovered ? 1 : 0
        border.color: Theme.edge
        Behavior on color { ColorAnimation { duration: win.shortMs } }
        HoverHandler { id: hover; cursorShape: Qt.SizeAllCursor }
        DragHandler { id: drag; target: null; onActiveChanged: if (active) float_.startSystemMove() }
        Column {
            anchors.centerIn: parent
            width: parent.width - 2 * Theme.s12
            spacing: Theme.s1
            Ink {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                font.pixelSize: 28
                minimumPixelSize: 17
                fontSizeMode: Text.HorizontalFit
                height: 42
                font.bold: true
                text: float_.line || (float_.lines.length ? "♪" : win.now ? win.now.title : "")
            }
            Ink {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                font.pixelSize: Theme.cardPx + 1
                color: Theme.muted
                text: float_.lines.length ? float_.next : win.lyrics.message || win.now?.artist || ""
            }
        }
        Act { visible: hover.hovered; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: Theme.s2; glyph: "x"; size: 15; implicitWidth: 32; implicitHeight: 32; hint: ""; Accessible.name: "Close floating lyrics"; onClicked: prefs.floatLyrics = false }
    }
}
