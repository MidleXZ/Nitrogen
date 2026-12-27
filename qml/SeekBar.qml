import QtQuick
import QtQuick.Controls

// Seek slider that thickens on hover and shows a time bubble while hovering or dragging.
Slider {
    id: slider
    property bool keyControl: true
    property real reading: 0
    property real hoverX: 0
    readonly property bool lit: hovered || pressed || visualFocus
    readonly property real hoverValue: from + (to - from) * Math.max(0, Math.min(1, (hoverX - leftPadding) / Math.max(1, availableWidth)))
    // Marks of the playing song and the part that repeats.
    readonly property var marks: (win.library.marks || []).filter(m => m.song.id === win.now?.id)
    readonly property var section: win.playback.section || null
    readonly property real shownValue: pressed ? value : hovered ? hoverValue : reading
    implicitHeight: Theme.s8
    implicitWidth: 120
    leftPadding: Theme.s2
    rightPadding: Theme.s2
    live: true
    activeFocusOnTab: enabled
    hoverEnabled: true
    Accessible.name: "Seek"
    Binding on value {
        value: slider.reading
        when: !slider.pressed
        restoreMode: Binding.RestoreNone
    }
    onPressedChanged: if (!pressed)
        win.send("seek", value)
    onMoved: if (!pressed)
        win.send("seek", value)
    HoverHandler {
        id: hover
        onPointChanged: slider.hoverX = point.position.x
    }
    background: Item {
        x: slider.leftPadding
        width: slider.availableWidth
        anchors.verticalCenter: parent.verticalCenter
        height: parent.height
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            height: slider.lit ? 8 : 4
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
                width: Math.max(parent.height, slider.visualPosition * parent.width)
                visible: slider.visualPosition > 0
                color: Theme.jade
                Matrix { anchors.fill: parent; mode: 1 }
                Behavior on color {
                    ColorAnimation {
                        duration: win.shortMs
                    }
                }
            }
        }
        Rectangle {
            readonly property real end: slider.section?.to || slider.section?.from || 0
            visible: !!slider.section
            anchors.verticalCenter: parent.verticalCenter
            x: (slider.section?.from || 0) / slider.to * parent.width - 3
            width: Math.max(6, (end - (slider.section?.from || 0)) / slider.to * parent.width + 6)
            height: 18
            radius: 6
            color: Qt.alpha(Theme.mint, 0.14)
            border.width: 2
            border.color: Theme.mint
        }
        Repeater {
            model: slider.marks
            Rectangle {
                required property var modelData
                anchors.verticalCenter: parent.verticalCenter
                x: modelData.at / slider.to * parent.width - width / 2
                width: 8
                height: 8
                radius: 4
                color: Theme.mint
                border.width: 2
                border.color: Theme.base
            }
        }
    }
    handle: Rectangle {
        x: slider.leftPadding + slider.visualPosition * (slider.availableWidth - width)
        anchors.verticalCenter: parent.verticalCenter
        height: slider.pressed ? 16 : slider.lit ? 15 : 12
        width: height
        radius: width / 2
        color: Theme.ink
        border.width: slider.visualFocus ? 2 : 0
        border.color: Theme.blueDeep
        opacity: slider.lit || slider.pressed ? 1 : 0.85
        Behavior on height {
            NumberAnimation {
                duration: win.shortMs
                easing.type: Easing.OutCubic
            }
        }
    }
    Rectangle {
        id: bubble
        visible: slider.enabled && (slider.hovered || slider.pressed)
        width: bubbleText.implicitWidth + Theme.s3 + 2
        height: 26
        radius: Theme.rPill
        color: Theme.bubble
        border.color: Theme.edgeStrong
        border.width: 1
        y: -Theme.s6
        x: Math.max(-Theme.s1, Math.min(slider.width - width + Theme.s1, (slider.pressed ? slider.leftPadding + slider.visualPosition * slider.availableWidth : slider.hoverX) - width / 2))
        z: 5
        Text {
            id: bubbleText
            anchors.centerIn: parent
            text: win.time(slider.shownValue)
            color: Theme.ink
            font.family: Theme.family
            font.pixelSize: Theme.smallPx
            font.bold: true
            font.features: ({
                    "tnum": 1
                })
        }
    }
}
