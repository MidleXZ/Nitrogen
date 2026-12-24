import QtQuick
import QtQuick.Controls

AbstractButton {
    id: b
    property string kind: "min"
    property bool danger: false
    property string title: kind === "min" ? "Minimize" : kind === "max" ? "Maximize" : kind === "restore" ? "Restore" : "Close"
    implicitWidth: 42
    implicitHeight: 28
    padding: 0
    hoverEnabled: true
    Accessible.name: title
    background: Rectangle {
        radius: 7
        color: b.hovered || b.down ? (b.danger ? "#c42b1c" : win.hover) : win.clear
        border.color: b.visualFocus ? win.ice : win.clear
        border.width: 1
    }
    contentItem: Item {
        Rectangle {
            visible: b.kind === "min"
            anchors.centerIn: parent
            width: 11
            height: 1.5
            radius: 0.75
            color: win.ice
        }
        Rectangle {
            visible: b.kind === "max"
            anchors.centerIn: parent
            width: 10
            height: 10
            radius: 2
            color: win.clear
            border.color: win.ice
            border.width: 1.3
        }
        Item {
            visible: b.kind === "restore"
            anchors.centerIn: parent
            width: 12
            height: 12
            Rectangle {
                x: 0
                y: 3
                width: 9
                height: 9
                radius: 1.5
                color: win.clear
                border.color: win.ice
                border.width: 1.3
            }
            Rectangle {
                x: 3
                y: 0
                width: 9
                height: 9
                radius: 1.5
                color: win.night
                border.color: win.ice
                border.width: 1.3
            }
        }
        Image {
            visible: b.kind === "close"
            anchors.centerIn: parent
            width: 12
            height: 12
            sourceSize: Qt.size(24, 24)
            source: "qrc:/icons/x.svg"
        }
    }
    Tip {
        target: b
        label: b.title
        wanted: b.hovered
    }
}
