import QtQuick
import QtQuick.Window

// A short note in the corner when the song changes while another app is in front.
Window {
    id: note
    transientParent: null
    flags: Qt.Tool | Qt.WindowStaysOnTopHint | Qt.FramelessWindowHint | Qt.WindowDoesNotAcceptFocus
    property bool _q_showWithoutActivating: true
    title: "Nitrogen"
    color: "transparent"
    width: 372
    height: 100
    x: win.screen.virtualX + win.screen.width - width - Theme.s2
    y: win.screen.virtualY + win.screen.height - height - 60
    property string last: ""
    property var song: null
    function tell() {
        const s = win.now;
        if (!s || s.id === last || win.playback.status !== "Playing") return;
        const first = last === "";
        last = s.id;
        if (first || !prefs.songPopup || win.active) return;
        song = s;
        visible = true;
        card.shown = 1;
        gone.restart();
    }
    Connections {
        target: win
        function onPlaybackChanged() { Qt.callLater(note.tell) }
        function onNowChanged() { Qt.callLater(note.tell) }
    }
    Timer { id: gone; interval: 4200; onTriggered: card.shown = 0 }
    Rectangle {
        id: card
        property real shown: 0
        Behavior on shown { NumberAnimation { duration: win.shortMs * 2; easing.type: Easing.OutCubic; onRunningChanged: if (!running && card.shown === 0) note.visible = false } }
        anchors.fill: parent
        anchors.margins: Theme.s2
        opacity: shown
        transform: Translate { x: prefs.reduce ? 0 : (1 - card.shown) * 40 }
        radius: Theme.rCard
        color: Theme.overlay
        border.width: 1
        border.color: Theme.edge
        Art { id: art; x: Theme.s3; anchors.verticalCenter: parent.verticalCenter; width: 60; height: 60; url: note.song?.cover || "" }
        Column {
            anchors.left: art.right
            anchors.leftMargin: Theme.s3
            anchors.right: parent.right
            anchors.rightMargin: Theme.s4
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            Ink { width: parent.width; text: note.song?.title || ""; font.bold: true; font.pixelSize: Theme.cardPx }
            Ink { width: parent.width; text: note.song?.artist || ""; color: Theme.muted }
        }
        TapHandler { onTapped: { card.shown = 0; win.bringMain() } }
    }
}
