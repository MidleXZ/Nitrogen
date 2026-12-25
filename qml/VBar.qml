import QtQuick
import QtQuick.Controls

ScrollBar {
    id: bar
    width: 6
    hoverEnabled: true
    opacity: size < 1 && (active || hovered || pressed) ? 1 : 0
    policy: ScrollBar.AsNeeded
    contentItem: Rectangle {
        implicitWidth: 6
        radius: 3
        color: bar.pressed ? Theme.mint : Theme.muted
        opacity: 0.9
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
