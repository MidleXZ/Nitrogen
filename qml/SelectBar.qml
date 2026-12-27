import QtQuick

// Actions for the selected rows of a song list.
Panel {
    id: bar
    required property var picks
    required property var songs
    property bool queued: false
    // Index of the playlist whose songs these are, or -1.
    property int list: -1
    property bool likes: false
    readonly property var chosen: picks.rows.map(i => songs[i]).filter(Boolean)
    height: 56
    width: row.width + Theme.s4
    color: Theme.overlay
    borderRadius: height / 2
    visible: opacity > 0.01
    enabled: picks.on
    opacity: picks.on ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: win.shortMs } }
    function finish(message, action, data) {
        if (message) win.toast(message, action || "", data);
        picks.clear();
    }
    readonly property string many: chosen.length + (chosen.length === 1 ? " song" : " songs")
    MouseArea { anchors.fill: parent }
    Row {
        id: row
        x: Theme.s2
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2
        Ink { anchors.verticalCenter: parent.verticalCenter; leftPadding: Theme.s3; rightPadding: Theme.s3; numeric: true; font.bold: true; text: bar.chosen.length ? bar.many : "Choose songs" }
        Act { text: "All"; pill: true; onClicked: bar.picks.all(bar.songs.length) }
        Act { glyph: "play"; hint: "Play"; enabled: bar.chosen.length > 0; onClicked: { win.send("queue", bar.chosen); bar.finish() } }
        Act { glyph: "list-end"; hint: "Add to queue"; visible: !bar.queued; enabled: bar.chosen.length > 0; onClicked: { win.send("enqueueAll", bar.chosen); bar.finish("Added " + bar.many + " to the queue") } }
        Act { glyph: "heart"; hint: "Like"; visible: !bar.likes; enabled: bar.chosen.length > 0; onClicked: { const fresh = bar.chosen.filter(s => !win.liked(s)); win.send("likeAll", { songs: fresh }); bar.finish("Liked " + bar.many, "unlikeAll", { songs: fresh }) } }
        Act { glyph: "list-plus"; hint: "Add to playlist"; enabled: bar.chosen.length > 0; onClicked: { win.options(bar.chosen); bar.finish() } }
        Act {
            glyph: "trash-2"
            hint: bar.queued ? "Remove from queue" : bar.likes ? "Unlike" : "Remove from playlist"
            visible: bar.queued || bar.likes || bar.list >= 0
            enabled: bar.chosen.length > 0
            onClicked: {
                if (bar.queued) { win.send("removeAll", { queue: bar.picks.rows }); bar.finish("Removed " + bar.many + " from the queue") }
                else if (bar.likes) { win.send("unlikeAll", { songs: bar.chosen }); bar.finish("Unliked " + bar.many, "likeAll", { songs: bar.chosen }) }
                else { win.send("removeAll", { index: bar.list, songs: bar.chosen }); bar.finish("Removed " + bar.many, "addAll", { index: bar.list, songs: bar.chosen }) }
            }
        }
        Act { text: "Done"; pill: true; onClicked: bar.picks.clear() }
    }
}
