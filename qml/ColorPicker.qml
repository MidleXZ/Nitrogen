import QtQuick
import QtQuick.Controls

// Tint popover: tone area, hue rail and hex entry. Changes apply as they are made.
Popup {
    id: picker
    property real hue: 0.6
    property real tone: 0.7
    property real glow: 0.9
    property bool loading: false
    parent: Overlay.overlay
    padding: Theme.s4
    width: 292
    focus: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    function text(c) { return String(c).toUpperCase() }
    function read() {
        loading = true
        const c = prefs.tint
        if (c.hsvHue >= 0) hue = c.hsvHue
        tone = c.hsvSaturation
        glow = c.hsvValue
        hex.text = text(c)
        hex.error = false
        loading = false
    }
    function push() {
        if (loading) return
        prefs.tint = Qt.hsva(hue, tone, glow, 1)
        hex.text = text(prefs.tint)
        hex.error = false
    }
    function openAt(anchor) {
        read()
        const p = anchor.mapToItem(Overlay.overlay, anchor.width / 2 - width / 2, anchor.height + Theme.s2)
        x = Math.max(Theme.s2, Math.min(parent.width - width - Theme.s2, p.x))
        y = Math.max(Theme.s2, Math.min(parent.height - implicitHeight - Theme.s2, p.y))
        open()
    }
    enter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: win.shortMs } }
    exit: Transition { NumberAnimation { property: "opacity"; to: 0; duration: win.shortMs } }
    background: Panel { color: Theme.overlay; borderColor: Theme.edge; borderRadius: Theme.rCard; blurred: false }
    component Knob: Rectangle {
        width: Theme.s4 + 2
        height: width
        radius: width / 2
        border.width: 3
        border.color: Theme.ink
    }
    contentItem: Column {
        spacing: Theme.s3
        Rectangle {
            id: area
            width: parent.width
            height: 148
            radius: Theme.rButton
            activeFocusOnTab: true
            Accessible.role: Accessible.Slider
            Accessible.name: "Tint strength and brightness"
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Theme.mask }
                GradientStop { position: 1; color: Qt.hsva(picker.hue, 1, 1, 1) }
            }
            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                border.width: area.activeFocus ? 2 : 0
                border.color: Theme.ink
                gradient: Gradient {
                    GradientStop { position: 0; color: Theme.clear }
                    GradientStop { position: 1; color: "black" }
                }
            }
            Knob { x: picker.tone * area.width - width / 2; y: (1 - picker.glow) * area.height - height / 2; color: prefs.tint }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.CrossCursor
                function pick(m) {
                    picker.tone = Math.max(0, Math.min(1, m.x / width))
                    picker.glow = 1 - Math.max(0, Math.min(1, m.y / height))
                    picker.push()
                }
                onPressed: m => pick(m)
                onPositionChanged: m => pick(m)
            }
            Keys.onLeftPressed: { picker.tone = Math.max(0, picker.tone - 0.02); picker.push() }
            Keys.onRightPressed: { picker.tone = Math.min(1, picker.tone + 0.02); picker.push() }
            Keys.onUpPressed: { picker.glow = Math.min(1, picker.glow + 0.02); picker.push() }
            Keys.onDownPressed: { picker.glow = Math.max(0, picker.glow - 0.02); picker.push() }
        }
        Slider {
            id: rail
            width: parent.width
            height: Theme.s6
            Accessible.name: "Hue"
            value: picker.hue
            onMoved: { picker.hue = Math.min(0.999, value); picker.push() }
            background: Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: Theme.s3
                radius: height / 2
                border.width: rail.visualFocus ? 2 : 0
                border.color: Theme.ink
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: Qt.hsva(0, 1, 1, 1) }
                    GradientStop { position: 0.167; color: Qt.hsva(0.167, 1, 1, 1) }
                    GradientStop { position: 0.333; color: Qt.hsva(0.333, 1, 1, 1) }
                    GradientStop { position: 0.5; color: Qt.hsva(0.5, 1, 1, 1) }
                    GradientStop { position: 0.667; color: Qt.hsva(0.667, 1, 1, 1) }
                    GradientStop { position: 0.833; color: Qt.hsva(0.833, 1, 1, 1) }
                    GradientStop { position: 1; color: Qt.hsva(1, 1, 1, 1) }
                }
            }
            handle: Knob { x: rail.visualPosition * (rail.width - width); anchors.verticalCenter: parent.verticalCenter; color: Qt.hsva(picker.hue, 1, 1, 1) }
        }
        TextField {
            id: hex
            property bool error: false
            width: parent.width
            height: 40
            color: Theme.ink
            font.family: Theme.family
            font.pixelSize: Theme.bodyPx
            font.weight: Font.Bold
            leftPadding: Theme.s3
            maximumLength: 7
            selectByMouse: true
            Accessible.name: "Hex color"
            placeholderText: "#3B82F6"
            placeholderTextColor: Theme.muted
            background: Rectangle {
                radius: Theme.rButton
                color: Theme.inset
                border.width: hex.activeFocus ? 2 : 1
                border.color: hex.error ? Theme.rose : hex.activeFocus ? Theme.mint : Theme.edge
            }
            onActiveFocusChanged: win.typing = activeFocus
            onTextEdited: {
                const raw = text.trim().replace(/^#/, "")
                error = false
                if (/^[0-9a-fA-F]{6}$/.test(raw)) {
                    prefs.tint = "#" + raw
                    const c = prefs.tint
                    if (c.hsvHue >= 0) picker.hue = c.hsvHue
                    picker.tone = c.hsvSaturation
                    picker.glow = c.hsvValue
                }
            }
            onAccepted: /^#?[0-9a-fA-F]{6}$/.test(text.trim()) ? picker.close() : error = true
        }
        Ink { visible: hex.error; text: "Use six digits, like #3B82F6."; color: Theme.rose; font.pixelSize: Theme.smallPx }
    }
}
