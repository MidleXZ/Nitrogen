import QtQuick

Row {
    id: controls
    required property var song
    property bool compact: false
    spacing: 2
    Act {
        id: heart
        glyph: "heart"
        chosen: win.liked(controls.song)
        hint: chosen ? "Unlike" : "Like"
        onClicked: {
            const liking = !win.liked(controls.song);
            win.send("like", controls.song);
            if (liking && win.moving)
                pop.restart();
        }
        SequentialAnimation {
            id: pop
            NumberAnimation {
                target: heart
                property: "popScale"
                from: 1
                to: 1.38
                duration: 130
                easing.type: Easing.OutQuad
            }
            NumberAnimation {
                target: heart
                property: "popScale"
                to: 1
                duration: 300
                easing.type: Easing.OutBack
            }
        }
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
