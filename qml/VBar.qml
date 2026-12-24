import QtQuick
import QtQuick.Controls

ScrollBar {
    id: bar
    width: 6
    policy: ScrollBar.AsNeeded
    contentItem: Rectangle {
        implicitWidth: 6
        radius: 3
        color: bar.pressed ? Theme.mint : Theme.muted
        opacity: bar.active ? 0.9 : 0.4
        Behavior on color {
            ColorAnimation {
                duration: win.shortMs
            }
        }
        Behavior on opacity {
            NumberAnimation {
                duration: win.shortMs
            }
        }
    }
    background: Item {}
}
