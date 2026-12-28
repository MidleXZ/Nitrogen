import QtQuick
import QtQuick.Controls

// The shared look and motion of every dialog.
Dialog {
    modal: true
    focus: true
    parent: Overlay.overlay
    anchors.centerIn: parent
    padding: Theme.s6
    Overlay.modal: Rectangle {
        color: Theme.scrim
        Behavior on opacity { NumberAnimation { duration: win.shortMs } }
    }
    enter: Transition {
        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: win.shortMs }
        NumberAnimation { property: "scale"; from: win.moving ? 0.96 : 1; to: 1; duration: win.moving ? Theme.transitionMs : 0; easing.type: Easing.OutCubic }
    }
    exit: Transition { NumberAnimation { property: "opacity"; to: 0; duration: win.shortMs } }
    background: Panel {
        color: Theme.overlay
        borderColor: Theme.edge
        blurAmount: 0.55
    }
}
