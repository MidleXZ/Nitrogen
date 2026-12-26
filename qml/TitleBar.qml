import QtQuick

Item {
    id: bar
    height: Theme.s12
    readonly property int searchHeight: Theme.control
    readonly property int settingsSize: Theme.control
    readonly property int controlGap: Theme.s2
    readonly property real brandRight: brand.x + brand.width
    readonly property real buttonsLeft: buttons.x
    readonly property real maxSearchWidth: Math.max(0, Math.min(600, 2 * (width / 2 - brandRight - Theme.s2), 2 * (buttonsLeft - Theme.s2 - controlGap - settingsSize - width / 2)))

    // Empty title bar space drags the window, double-clicks to maximize and keeps native snap on Windows.
    Item {
        id: dragArea
        anchors.fill: parent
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
        id: brand
        anchors.left: parent.left
        anchors.leftMargin: win.gap
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.s2
        Image {
            anchors.verticalCenter: parent.verticalCenter
            width: 15
            height: 15
            source: "qrc:/icons/audio-lines.svg"
            sourceSize: Qt.size(30, 30)
            opacity: 0.9
        }
        Ink {
            anchors.verticalCenter: parent.verticalCenter
            text: "Nitrogen"
            font.pixelSize: Theme.smallPx
            font.bold: true
            color: Theme.muted
        }
    }
    Row {
        id: buttons
        anchors.right: parent.right
        anchors.rightMargin: Theme.s1
        anchors.verticalCenter: parent.verticalCenter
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
