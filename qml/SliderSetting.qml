import QtQuick
import QtQuick.Layouts

// Labelled slider with a live value and a reset that appears once the value leaves its default.
ColumnLayout {
    id: root
    property string title
    property string hint: ""
    property real value: 0
    property real from: 0
    property real to: 1
    property real stepSize: 0.05
    property real defaultValue: 0
    property string display: ""
    signal moved(real value)
    signal resetRequested()

    Layout.fillWidth: true
    width: parent ? parent.width : implicitWidth
    spacing: Theme.s1
    RowLayout {
        Layout.fillWidth: true
        spacing: Theme.s2
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            Ink {
                Layout.fillWidth: true
                text: root.title
                font.bold: true
            }
            Ink {
                Layout.fillWidth: true
                visible: root.hint !== ""
                text: root.hint
                color: Theme.muted
                font.pixelSize: Theme.smallPx
            }
        }
        Ink {
            numeric: true
            text: root.display
            color: Theme.muted
            font.pixelSize: Theme.smallPx
            font.bold: true
            Layout.alignment: Qt.AlignVCenter
        }
        Act {
            glyph: "rotate-ccw"
            hint: "Reset " + root.title
            bare: true
            size: 15
            implicitWidth: 30
            implicitHeight: 30
            Layout.preferredWidth: 30
            Layout.preferredHeight: 30
            enabled: Math.abs(root.value - root.defaultValue) > 0.0001
            onClicked: root.resetRequested()
        }
    }
    Bar {
        Layout.fillWidth: true
        Accessible.name: root.title
        from: root.from
        to: root.to
        stepSize: root.stepSize
        reading: root.value
        Layout.leftMargin: -Theme.s2
        Layout.rightMargin: -Theme.s2
        onMoved: root.moved(value)
    }
}
