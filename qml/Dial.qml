import QtQuick

// A ruler that slides under a fixed mark, with a step to each side. The reading in the middle resets it.
Column {
    id: dial
    required property string title
    required property string display
    required property real value
    required property real from
    required property real to
    required property real nudge
    required property real grain
    property real rest: 0
    signal moved(real value)
    readonly property real gap: 8
    readonly property real place: value / nudge
    spacing: Theme.s1
    function set(to) { moved(Math.max(from, Math.min(dial.to, Math.round(to / grain) * grain))) }

    Ink { text: dial.title; font.bold: true }
    Item {
        id: ruler
        property bool keyControl: true
        // Arrow keys belong to the ruler while it has the focus.
        property bool horizontal: true
        width: parent.width
        height: 40
        activeFocusOnTab: true
        Accessible.role: Accessible.Slider
        Accessible.name: dial.title + ", " + dial.display
        Keys.onLeftPressed: dial.set(dial.value - dial.nudge)
        Keys.onRightPressed: dial.set(dial.value + dial.nudge)
        Rectangle { anchors.fill: parent; radius: Theme.rButton; color: hand.containsMouse || hand.pressed ? Theme.inset : Theme.clear; border.width: ruler.activeFocus ? 2 : 0; border.color: Theme.ink }
        Repeater {
            model: Math.floor(ruler.width / dial.gap)
            Rectangle {
                required property int index
                readonly property int line: Math.round(dial.place) + index - Math.floor(ruler.width / dial.gap / 2)
                readonly property real off: (line - dial.place) * dial.gap
                readonly property bool resting: Math.abs(line * dial.nudge - dial.rest) < dial.nudge / 2
                visible: line * dial.nudge > dial.from - 0.001 && line * dial.nudge < dial.to + 0.001
                width: 2
                height: resting ? 20 : 14
                radius: 1
                x: ruler.width / 2 + off - 1
                y: 34 - height
                color: resting ? Theme.mint : Theme.ink
                opacity: Math.max(0, 0.75 * (1 - Math.abs(off) / (ruler.width / 2)))
            }
        }
        Rectangle { width: 8; height: 8; radius: 4; x: ruler.width / 2 - 4; y: 3; color: Theme.mint }
        Rectangle { width: 2; height: 22; radius: 1; x: ruler.width / 2 - 1; y: 13; color: Theme.mint }
        MouseArea {
            id: hand
            property real grip
            property real began
            anchors.fill: parent
            hoverEnabled: true
            preventStealing: true
            cursorShape: Qt.SizeHorCursor
            onPressed: mouse => { grip = mouse.x; began = dial.value }
            onPositionChanged: mouse => { if (pressed) dial.set(began - (mouse.x - grip) / dial.gap * dial.nudge) }
            onWheel: wheel => dial.set(dial.value + (wheel.angleDelta.y > 0 ? 1 : -1) * dial.nudge)
        }
    }
    Item {
        width: parent.width
        height: Theme.target
        component Step: Act { outlined: true; implicitWidth: 40; implicitHeight: Theme.target }
        Step { text: "−"; hint: "Lower " + dial.title.toLowerCase(); enabled: dial.value > dial.from + 0.001; onClicked: dial.set(dial.value - dial.nudge) }
        Step { anchors.horizontalCenter: parent.horizontalCenter; implicitWidth: 84; text: dial.display; hint: "Reset " + dial.title.toLowerCase(); onClicked: dial.set(dial.rest) }
        Step { anchors.right: parent.right; text: "+"; hint: "Raise " + dial.title.toLowerCase(); enabled: dial.value < dial.to - 0.001; onClicked: dial.set(dial.value + dial.nudge) }
    }
}
