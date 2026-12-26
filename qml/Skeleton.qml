import QtQuick

Rectangle {
    id: sk
    property real pulse: 0.5
    property bool active: true
    radius: Theme.rSmall
    color: Theme.selectedSolid
    opacity: active ? 0.25 + 0.45 * pulse : 0.4
    SequentialAnimation on pulse {
        running: sk.active && win.moving
        loops: Animation.Infinite
        NumberAnimation {
            from: 0.15
            to: 0.9
            duration: 850
            easing.type: Easing.InOutSine
        }
        NumberAnimation {
            from: 0.9
            to: 0.15
            duration: 850
            easing.type: Easing.InOutSine
        }
    }
}
