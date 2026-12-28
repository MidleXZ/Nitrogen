import QtQuick
import QtQuick.Controls

// The one bubble that explains controls. Every Tip shares it.
Popup {
    id: bubble
    property Item target
    property string label
    parent: target ? target.Overlay.overlay : null
    modal: false
    focus: false
    padding: 0
    closePolicy: Popup.NoAutoClose
    width: Math.min(360, labelText.implicitWidth + Theme.s4 + 6)
    height: labelText.implicitHeight + Theme.s2 + 6
    background: Rectangle {
        radius: Theme.rSmall
        color: Theme.bubble
        border.color: Theme.edge
        border.width: 1
    }
    contentItem: Text {
        id: labelText
        text: bubble.label
        color: Theme.ink
        font.family: Theme.family
        font.pixelSize: Theme.smallPx
        font.weight: Font.Bold
        font.bold: true
        elide: Text.ElideRight
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }
    Timer {
        id: showTimer
        interval: Theme.tipMs
        onTriggered: {
            if (!bubble.target)
                return;
            bubble.place();
            bubble.open();
        }
    }
    function show(item, text) {
        close();
        target = item;
        label = text;
        showTimer.restart();
    }
    function hide(item) {
        if (target !== item)
            return;
        showTimer.stop();
        close();
    }
    function place() {
        const layer = parent;
        if (!layer || !target)
            return;
        const p = target.mapToItem(layer, target.width / 2, target.height + Theme.s2);
        let px = p.x - width / 2;
        let py = p.y;
        if (target.Window.window === win && p.y < win.playerBottom + Theme.s2)
            py = win.playerBottom + Theme.s2;
        if (py + height > layer.height - 6)
            py = target.mapToItem(layer, 0, -height - Theme.s2).y;
        x = Math.max(6, Math.min(layer.width - width - 6, px));
        y = Math.max(6, Math.min(layer.height - height - 6, py));
    }
    onOpened: place()
}
