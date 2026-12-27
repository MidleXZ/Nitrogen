import QtQuick
import QtQuick.Layouts

// One preference: its name, what it does and the control for it.
RowLayout {
    id: setting
    required property string title
    required property string hint
    default property alias control: slot.data
    width: parent ? parent.width : implicitWidth
    spacing: Theme.s4
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 2
        Ink { text: setting.title; font.bold: true; font.pixelSize: Theme.cardPx; Layout.fillWidth: true }
        Ink { visible: text !== ""; text: setting.hint; color: Theme.muted; wrapMode: Text.Wrap; elide: Text.ElideNone; Layout.fillWidth: true }
    }
    Item { id: slot; implicitWidth: childrenRect.width; implicitHeight: childrenRect.height }
}
