import QtQuick
import QtQuick.Controls

// Small filter field for a page's own list.
TextField {
    id: find
    property bool keyControl: true
    readonly property string needle: text.trim().toLowerCase()
    function matches(song) { return !needle || (song.title + " " + song.artist + " " + (song.album || "")).toLowerCase().includes(needle) }
    implicitWidth: 220
    implicitHeight: Theme.control
    leftPadding: Theme.s8 + Theme.s1
    rightPadding: text ? Theme.s8 : Theme.s3
    color: Theme.ink
    placeholderTextColor: Theme.muted
    font.family: Theme.family
    font.pixelSize: Theme.bodyPx
    selectByMouse: true
    Accessible.name: placeholderText
    background: Rectangle {
        radius: height / 2
        color: Theme.raised
        border.width: find.activeFocus ? 2 : 1
        border.color: find.activeFocus ? Theme.mint : Theme.edge
    }
    onActiveFocusChanged: win.typing = activeFocus
    Component.onDestruction: if (activeFocus) win.typing = false
    Keys.onEscapePressed: event => {
        if (text) clear();
        else find.focus = false;
        event.accepted = true;
    }
    Image { x: Theme.s3; anchors.verticalCenter: parent.verticalCenter; width: 15; height: 15; sourceSize: Qt.size(30, 30); source: "qrc:/icons/search.svg"; opacity: 0.8 }
    Act { visible: !!find.text; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; glyph: "x"; size: 14; circle: true; implicitWidth: Theme.target; implicitHeight: Theme.target; hint: "Clear"; onClicked: { find.clear(); find.forceActiveFocus() } }
}
