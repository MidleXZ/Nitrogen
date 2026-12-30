import QtQuick
import QtQuick.Controls

Button {
    id: b
    property bool loading: false
    property string glyph
    property string hint: text
    property bool chosen: false
    // Bold icons mark what is on or the main action. Everything else is an outline.
    property bool solid: chosen || primary
    property bool primary: false
    property bool outlined: false
    property bool pill: false
    property bool alignLeft: false
    property real popScale: 1
    property int size: 19
    property bool circle: false
    property bool bare: false
    property bool keyControl: true
    property color chosenInk: Theme.mint
    Accessible.checked: chosen
    implicitWidth: Math.max(36, row.implicitWidth + (text ? Theme.s6 : Theme.s3))
    implicitHeight: 36
    padding: 0
    hoverEnabled: true
    activeFocusOnTab: enabled
    enabled: !loading
    focusPolicy: Qt.StrongFocus
    scale: popScale * (!win.moving ? 1 : down ? 0.95 : (hovered && enabled) ? 1.03 : 1)
    Behavior on scale {
        enabled: win.moving
        SpringAnimation {
            spring: Theme.spring
            damping: Theme.damping
            epsilon: 0.002
        }
    }
    Accessible.name: hint || text
    opacity: enabled ? 1 : 0.42
    background: Rectangle {
        radius: b.pill || b.circle ? height / 2 : Theme.rButton
        color: b.bare ? (b.hovered ? Theme.hover : Theme.clear) : !b.enabled ? (b.primary || b.outlined ? Theme.inset : Theme.clear) : b.primary ? (b.down ? Theme.primaryDown : b.hovered ? Theme.primaryHover : Theme.primary) : b.chosen ? (b.hovered ? Qt.lighter(Theme.selected, 1.18) : Theme.selected) : b.outlined ? (b.down ? Theme.pressed : b.hovered ? Theme.hover : Theme.inset) : b.down ? Theme.pressed : b.hovered ? Theme.hover : Theme.clear
        border.width: b.visualFocus ? 2 : b.outlined && !b.chosen ? 1 : 0
        border.color: b.visualFocus ? Theme.ink : b.chosen ? Theme.mint : b.outlined ? (b.hovered ? Theme.edgeStrong : Theme.edge) : Theme.clear
        Behavior on color {
            ColorAnimation {
                duration: win.shortMs
            }
        }
        // Dots light up under the pointer on the main action.
        Loader {
            anchors.fill: parent
            active: b.primary
            sourceComponent: HoverLight {
                HoverHandler { id: over }
                visible: opacity > 0.01
                corner: height / 2
                tint: Theme.mint
                strength: 0.7
                opacity: b.hovered && b.enabled ? 1 : 0
                pointer: Qt.vector2d(over.point.position.x / Math.max(1, width), over.point.position.y / Math.max(1, height))
                Behavior on opacity { NumberAnimation { duration: win.shortMs } }
            }
        }
    }
    contentItem: Item {
        Row {
            id: row
            opacity: b.loading ? 0 : 1
            spacing: Theme.s2
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: b.alignLeft ? parent.left : undefined
            anchors.leftMargin: b.alignLeft ? Theme.s3 : 0
            anchors.horizontalCenter: b.alignLeft ? undefined : parent.horizontalCenter
            Image {
                visible: b.glyph !== ""
                width: b.size
                height: width
                anchors.verticalCenter: parent.verticalCenter
                source: visible ? "qrc:/icons/" + b.glyph + (b.solid ? "-on" : "") + ".svg" : ""
                sourceSize: Qt.size(width * 2, height * 2)
                opacity: b.enabled ? 1 : 0.55
            }
            Ink {
                visible: b.text !== ""
                text: b.text
                font.bold: true
                anchors.verticalCenter: parent.verticalCenter
                color: !b.enabled ? Theme.muted : b.chosen ? b.chosenInk : b.bare ? Theme.muted : Theme.ink
            }
        }
    }
    Loader {
        anchors.centerIn: parent
        active: b.loading && b.visible
        sourceComponent: BusyIndicator { width: Theme.s6; height: width }
    }
    Tip {
        target: b
        label: b.hint
        wanted: !b.text && b.hovered && !b.down && b.hint.length > 0 && b.enabled
    }
}
