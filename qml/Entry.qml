import QtQuick
import QtQuick.Controls

// One-line text field in the look of the app.
TextField {
    id: field
    property bool keyControl: true
    property bool wrong: false
    implicitHeight: Theme.control + Theme.s1
    implicitWidth: 260
    leftPadding: Theme.s3
    rightPadding: Theme.s3
    color: Theme.ink
    placeholderTextColor: Theme.muted
    font.family: Theme.family
    font.pixelSize: Theme.bodyPx
    selectByMouse: true
    Accessible.name: placeholderText
    background: Rectangle {
        radius: Theme.rButton
        color: Theme.inset
        border.width: field.activeFocus ? 2 : 1
        border.color: field.wrong ? Theme.rose : field.activeFocus ? Theme.mint : Theme.edge
    }
    onActiveFocusChanged: win.typing = activeFocus
    Component.onDestruction: if (activeFocus) win.typing = false
    Keys.onEscapePressed: event => { focus = false; event.accepted = true }
}
