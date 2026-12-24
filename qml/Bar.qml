import QtQuick
import QtQuick.Controls

Slider {
    id: slider
    property real reading: 0
    implicitHeight: 34
    implicitWidth: 100
    leftPadding: 6
    rightPadding: 6
    live: true
    Binding on value {
        value: slider.reading
        when: !slider.pressed
        restoreMode: Binding.RestoreNone
    }
    background: Rectangle {
        x: slider.leftPadding
        width: slider.availableWidth
        anchors.verticalCenter: parent.verticalCenter
        height: 5
        radius: 3
        color: win.track
        Rectangle {
            height: parent.height
            radius: 3
            width: slider.visualPosition * parent.width
            color: win.accent
        }
    }
    handle: Rectangle {
        x: slider.leftPadding + slider.visualPosition * (slider.availableWidth - width)
        anchors.verticalCenter: parent.verticalCenter
        height: slider.hovered || slider.pressed || slider.visualFocus ? 15 : 11
        width: height
        radius: width / 2
        color: win.ice
        border.color: slider.visualFocus ? win.blue : win.clear
        border.width: 2
    }
}
