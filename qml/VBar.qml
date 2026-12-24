import QtQuick
import QtQuick.Controls

ScrollBar {
    id: bar
    width: 6
    policy: ScrollBar.AsNeeded
    contentItem: Rectangle {
        implicitWidth: 6
        radius: 3
        color: bar.pressed ? win.mint : "#70b7cbe1"
        opacity: bar.active ? 1 : 0.45
        Behavior on color {
            ColorAnimation {
                duration: win.shortMs
            }
        }
    }
    background: Item {}
}
