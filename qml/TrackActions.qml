import QtQuick

Row {
    id: controls
    required property var song
    property bool compact: false
    spacing: 2
    Act {
        glyph: "heart"
        chosen: win.liked(controls.song)
        hint: chosen ? "Unlike" : "Like"
        onClicked: win.send("like", controls.song)
    }
    Act {
        text: "Alb"
        chosen: win.albed(controls.song)
        hint: chosen ? "Un-Alb this song" : "Alb this song"
        onClicked: win.send("alb", controls.song)
    }
    Act {
        glyph: "list-plus"
        hint: "Add to playlist or queue"
        visible: !controls.compact
        onClicked: win.options(controls.song)
    }
}
