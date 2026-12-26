import QtQuick
import QtQuick.Controls

Slider {
    id: slider
    property real reading: 0
    property bool thick: false
    property color tone: win.accent
    readonly property bool lit: hovered || pressed || visualFocus
    implicitHeight: Theme.target
    property bool keyControl: true
    implicitWidth: 100
    leftPadding: Theme.s2
    rightPadding: Theme.s2
    live: true
    activeFocusOnTab: enabled
    hoverEnabled: true
    Binding on value {
        value: slider.reading
        when: !slider.pressed
        restoreMode: Binding.RestoreNone
    }
    background: Item {
        x: slider.leftPadding
        width: slider.availableWidth
        anchors.verticalCenter: parent.verticalCenter
        height: Theme.s6
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            height: slider.thick || slider.lit ? 6 : 4
            radius: height / 2
            color: Theme.track
            Behavior on height {
                NumberAnimation {
                    duration: win.shortMs
                    easing.type: Easing.OutCubic
                }
            }
            Rectangle {
                height: parent.height
                radius: parent.radius
                width: Math.max(parent.radius * 2, slider.visualPosition * parent.width)
                visible: slider.visualPosition > 0
                color: slider.tone
                Behavior on color {
                    ColorAnimation {
                        duration: win.shortMs
                    }
                }
            }
        }
    }
    handle: Rectangle {
        x: slider.leftPadding + slider.visualPosition * (slider.availableWidth - width)
        anchors.verticalCenter: parent.verticalCenter
        height: slider.pressed ? 16 : slider.lit ? 15 : 11
        width: height
        radius: width / 2
        color: slider.enabled ? Theme.ink : Theme.muted
        border.width: slider.visualFocus ? 2 : 0
        border.color: Theme.blueDeep
        Behavior on height {
            NumberAnimation {
                duration: win.shortMs
                easing.type: Easing.OutCubic
            }
        }
    }
}
