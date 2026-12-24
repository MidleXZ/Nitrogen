import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Button {
    id: b
    property string glyph
    property string hint: text
    property bool chosen: false
    Accessible.checked: chosen
    property bool primary: false
    property int size: 19
    property bool circle: false
    implicitWidth: Math.max(36, row.implicitWidth + (text ? 24 : 12))
    implicitHeight: 36
    padding: 0
    hoverEnabled: true
    scale: !win.moving ? 1 : down ? 0.94 : hovered ? 1.025 : 1
    Behavior on scale {
        SpringAnimation {
            spring: 4
            damping: 0.35
            epsilon: 0.002
        }
    }
    Accessible.name: hint
    ToolTip.visible: hovered && hint.length && !down
    ToolTip.delay: 550
    ToolTip.text: hint
    opacity: enabled ? 1 : 0.45
    background: Rectangle {
        radius: b.circle ? height / 2 : 11
        color: b.primary ? win.blue : b.chosen ? win.selected : b.hovered ? win.hover : win.clear
        border.color: b.visualFocus ? win.ice : b.chosen ? win.mint : win.clear
        Behavior on color {
            ColorAnimation {
                duration: win.shortMs
            }
        }
    }
    contentItem: Item {
        Row {
            id: row
            spacing: 7
            anchors.centerIn: parent
            Image {
                visible: b.glyph !== ""
                width: b.size
                height: width
                anchors.verticalCenter: parent.verticalCenter
                source: visible ? "qrc:/icons/" + b.glyph + ".svg" : ""
                sourceSize: Qt.size(width * 2, height * 2)
            }
            Ink {
                visible: b.text !== ""
                text: b.text
                font.bold: true
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }
}
