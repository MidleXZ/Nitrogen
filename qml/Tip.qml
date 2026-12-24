import QtQuick
import QtQuick.Controls

Popup {
    id: tip
    property Item target
    property string label
    property bool wanted: false
    parent: Overlay.overlay
    modal: false
    focus: false
    padding: 0
    closePolicy: Popup.NoAutoClose
    width: Math.min(360, labelText.implicitWidth + 22)
    height: labelText.implicitHeight + 14
    background: Rectangle {
        radius: 8
        color: "#f00a1830"
        border.color: win.edge
        border.width: 1
    }
    contentItem: Text {
        id: labelText
        text: tip.label
        color: win.ice
        font.family: "Manrope"
        font.pixelSize: 12
        font.weight: Font.Bold
        font.bold: true
        elide: Text.ElideNone
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }
    Timer {
        id: showTimer
        interval: 550
        onTriggered: {
            if (!tip.wanted || !tip.target)
                return;
            tip.place();
            tip.open();
        }
    }
    onWantedChanged: {
        if (wanted) {
            showTimer.restart();
        } else {
            showTimer.stop();
            tip.close();
        }
    }
    function place() {
        const layer = Overlay.overlay;
        if (!layer || !target)
            return;
        const p = target.mapToItem(layer, target.width / 2, target.height + 8);
        let px = p.x - width / 2;
        let py = p.y;
        if (py + height > layer.height - 6)
            py = target.mapToItem(layer, 0, -height - 8).y;
        tip.x = Math.max(6, Math.min(layer.width - width - 6, px));
        tip.y = Math.max(6, Math.min(layer.height - height - 6, py));
    }
    onOpened: place()
}
