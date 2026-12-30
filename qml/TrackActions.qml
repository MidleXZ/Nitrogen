import QtQuick

Row {
    id: controls
    required property var song
    property bool persist: false
    property bool compact: false
    property bool revealed: true
    // Every song in Liked Songs is liked, so the marks stay quiet there.
    readonly property bool quiet: persist && win.page === "Liked Songs"
    property Item focusedChild: null
    spacing: 2
    opacity: persist || revealed ? 1 : 0
    Behavior on opacity {
        NumberAnimation {
            duration: win.shortMs
            easing.type: Easing.OutCubic
        }
    }
    Act {
        id: heart
        implicitWidth: Theme.control
        opacity: !controls.persist || controls.revealed || chosen || activeFocus ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: win.shortMs } }
        glyph: "heart"
        bare: controls.quiet
        chosen: win.liked(controls.song)
        hint: chosen ? "Unlike" : "Like"
        onActiveFocusChanged: if (activeFocus)
            controls.focusedChild = heart;
        else if (controls.focusedChild === heart)
            controls.focusedChild = null;
        onClicked: {
            const liking = !win.liked(controls.song);
            win.send("like", controls.song);
            if (win.moving) {
                if (liking)
                    pop.restart();
                burst.fire(!liking);
            }
            if (liking)
                win.toast("Added to Liked Songs", "like", controls.song);
            else
                win.toast("Removed from Liked Songs", "like", controls.song);
        }
        DotBurst {
            id: burst
            anchors.centerIn: parent
        }
        SequentialAnimation {
            id: pop
            NumberAnimation {
                target: heart
                property: "popScale"
                from: 1
                to: 1.38
                duration: Theme.hoverMs
                easing.type: Easing.OutQuad
            }
            NumberAnimation {
                target: heart
                property: "popScale"
                to: 1
                duration: Theme.transitionMs
                easing.type: Easing.OutBack
            }
        }
    }
    Act {
        id: alb
        implicitWidth: Theme.control
        opacity: !controls.persist || controls.revealed || chosen || activeFocus ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: win.shortMs } }
        text: "Alb"
        bare: controls.quiet
        font.bold: true
        chosen: win.albed(controls.song)
        hint: chosen ? "Un-Alb this song" : "Alb this song"
        onActiveFocusChanged: if (activeFocus)
            controls.focusedChild = alb;
        else if (controls.focusedChild === alb)
            controls.focusedChild = null;
        onClicked: win.toggleAlb(controls.song, alb)
    }
    Act {
        id: add
        implicitWidth: Theme.control
        opacity: !controls.persist || controls.revealed || chosen || activeFocus ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: win.shortMs } }
        glyph: "list-plus"
        hint: "Add to playlist or queue"
        visible: !controls.compact
        onActiveFocusChanged: if (activeFocus)
            controls.focusedChild = add;
        else if (controls.focusedChild === add)
            controls.focusedChild = null;
        onClicked: win.options(controls.song)
    }
}
