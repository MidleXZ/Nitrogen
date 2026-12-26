import QtQuick
import QtQuick.Controls

AbstractButton {
    id: b
    property string kind: "min"
    property bool danger: false
    property string title: kind === "min" ? "Minimize" : kind === "max" ? "Maximize" : kind === "restore" ? "Restore" : "Close"
    property bool keyControl: true
    implicitWidth: 42
    implicitHeight: Theme.target
    padding: 0
    hoverEnabled: true
    activeFocusOnTab: true
    focusPolicy: Qt.StrongFocus
    Accessible.name: title
    background: Rectangle {
        radius: Theme.rSmall
        color: b.down ? (b.danger ? Qt.darker(Theme.danger, 1.2) : Theme.pressed) : b.hovered ? (b.danger ? Theme.danger : Theme.hover) : Theme.clear
        border.width: b.visualFocus ? 1 : 0
        border.color: Theme.ink
        Behavior on color {
            ColorAnimation {
                duration: win.shortMs
            }
        }
    }
    contentItem: Item {
        Rectangle {
            visible: b.kind === "min"
            anchors.centerIn: parent
            width: 11
            height: 1.5
            radius: 0.75
            color: Theme.ink
        }
        Rectangle {
            visible: b.kind === "max"
            anchors.centerIn: parent
            width: 10
            height: 10
            radius: 2
            color: Theme.clear
            border.color: Theme.ink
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
                color: Theme.clear
                border.color: Theme.ink
                border.width: 1.3
            }
            Rectangle {
                x: 3
                y: 0
                width: 9
                height: 9
                radius: 1.5
                color: Theme.night
                border.color: Theme.ink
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
