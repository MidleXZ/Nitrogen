import QtQuick

// Compact switch used by Motion and Playback preferences.
Rectangle {
    id: sw
    property bool checked: false
    property bool keyControl: true
    signal toggled()
    implicitWidth: 48
    implicitHeight: 28
    width: implicitWidth
    height: implicitHeight
    radius: Theme.rPill
    color: checked ? Theme.jade : Theme.knobOff
    border.width: activeFocus ? 2 : 1
    border.color: activeFocus ? Theme.ink : Theme.edge
    activeFocusOnTab: true
    Accessible.role: Accessible.CheckBox
    Accessible.name: hint
    Accessible.checked: checked
    property string hint

    Rectangle {
        width: 22
        height: 22
        radius: Theme.rPill
        anchors.verticalCenter: parent.verticalCenter
        x: sw.checked ? parent.width - width - 3 : 3
        color: Theme.ink
        Behavior on x {
            enabled: win.moving
            NumberAnimation {
                duration: Theme.hoverMs + 20
                easing.type: Easing.OutCubic
            }
        }
    }
    Behavior on color {
        ColorAnimation {
            duration: win.shortMs
        }
    }
    HoverHandler {
        cursorShape: Qt.PointingHandCursor
    }
    TapHandler {
        onTapped: sw.toggled()
    }
    Keys.onSpacePressed: sw.toggled()
    Keys.onReturnPressed: sw.toggled()
}
