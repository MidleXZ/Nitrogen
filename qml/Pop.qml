import QtQuick
import QtQuick.Controls

// The shared look and placement of every small menu.
Popup {
    id: pop
    parent: Overlay.overlay
    focus: true
    padding: Theme.s2
    width: 264
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    background: Rectangle {
        radius: Theme.rCard
        color: Theme.overlay
        border.color: Theme.edge
        border.width: 1
    }
    onAboutToShow: win.openPop = pop
    onClosed: if (win.openPop === pop) win.openPop = null
    enter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: win.shortMs } }
    exit: Transition { NumberAnimation { property: "opacity"; to: 0; duration: win.shortMs } }
    function show(sx, sy) {
        const layer = pop.parent;
        pop.x = Math.max(8, Math.min(layer ? layer.width - pop.width - 8 : sx, sx));
        pop.y = Math.max(8, Math.min(layer ? layer.height - pop.implicitHeight - 8 : sy, sy));
        pop.open();
    }
    // Opens under a control, with the right edges aligned.
    function under(anchor) {
        const p = anchor.mapToItem(Overlay.overlay, anchor.width - width, anchor.height + 6);
        show(p.x, p.y);
    }
    component Line: Rectangle { width: parent ? parent.width : 0; height: 1; color: Theme.edge }
    component Head: Ink { width: parent ? parent.width - Theme.s4 : 0; leftPadding: Theme.s2; height: Theme.s8; color: Theme.muted; font.pixelSize: Theme.smallPx; font.bold: true }
    component Entry: Act { width: parent ? parent.width : 0; alignLeft: true; onClicked: win.openPop?.close() }
}
