import QtQuick
import QtQuick.Controls

Rectangle {
    id: group
    required property var options
    required property int current
    property bool icons: false
    property int cell: icons ? Theme.control : 104
    signal picked(int index)
    implicitHeight: Theme.control + Theme.s2
    implicitWidth: cell * options.length + Theme.s2
    color: Theme.raised
    radius: height / 2
    Rectangle {
        visible: group.current >= 0
        x: Theme.s1 + group.current * group.cell
        y: Theme.s1
        width: group.cell
        height: Theme.control
        radius: height / 2
        color: Theme.selectedSolid
        Behavior on x { enabled: win.moving; NumberAnimation { duration: Theme.transitionMs; easing.type: Easing.OutCubic } }
    }
    Row {
        anchors.centerIn: parent
        Repeater {
            model: group.options
            Act {
                required property int index
                required property var modelData
                width: group.cell
                text: group.icons ? "" : modelData
                glyph: group.icons ? modelData.glyph : ""
                hint: group.icons ? modelData.label : text
                pill: true
                bare: true
                chosenInk: Theme.ink
                chosen: index === group.current
                onClicked: group.picked(index)
            }
        }
    }
}
