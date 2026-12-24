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
    property bool outlined: false
    property bool alignLeft: false
    property real popScale: 1
    property int size: 19
    property bool circle: false
    implicitWidth: Math.max(36, row.implicitWidth + (text ? 24 : 12))
    implicitHeight: 36
    padding: 0
    hoverEnabled: true
    scale: popScale * (!win.moving ? 1 : down ? 0.94 : hovered ? 1.025 : 1)
    Behavior on scale {
        SpringAnimation {
            spring: 4
            damping: 0.35
            epsilon: 0.002
        }
    }
    Accessible.name: hint
    opacity: enabled ? 1 : 0.45
    background: Rectangle {
        radius: b.circle ? height / 2 : 11
        color: b.primary ? (b.hovered ? "#2f74e6" : win.blue) : b.chosen ? win.selected : b.outlined ? (b.hovered ? win.hover : win.inset) : b.hovered ? win.hover : win.clear
        border.color: b.visualFocus ? win.ice : b.outlined ? (b.chosen ? win.mint : win.edge) : b.chosen ? win.mint : win.clear
        border.width: 1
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
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: b.alignLeft ? parent.left : undefined
            anchors.leftMargin: b.alignLeft ? 12 : 0
            anchors.horizontalCenter: b.alignLeft ? undefined : parent.horizontalCenter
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
    Tip {
        target: b
        label: b.hint
        wanted: b.hovered && !b.down && b.hint.length > 0 && b.enabled
    }
}
