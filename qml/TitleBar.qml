import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: bar
    height: 32
    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Theme.s3
        anchors.rightMargin: Theme.s1
        spacing: Theme.s2
        Image {
            Layout.preferredWidth: 15
            Layout.preferredHeight: 15
            source: "qrc:/icons/audio-lines.svg"
            sourceSize: Qt.size(30, 30)
            opacity: 0.9
        }
        Ink {
            text: "Nitrogen"
            font.pixelSize: Theme.smallPx
            font.bold: true
            color: Theme.muted
        }
        Item {
            id: dragArea
            Layout.fillWidth: true
            Layout.fillHeight: true
            DragHandler {
                id: drag
                onActiveChanged: if (active)
                    backend.startMove(win)
            }
            TapHandler {
                onDoubleTapped: win.toggleMaximize()
            }
        }
        Row {
            Layout.fillHeight: true
            spacing: 2
            WinButton {
                kind: "min"
                onClicked: win.showMinimized()
            }
            WinButton {
                kind: win.maximized ? "restore" : "max"
                onClicked: win.toggleMaximize()
            }
            WinButton {
                kind: "close"
                danger: true
                onClicked: win.close()
            }
        }
    }
}
