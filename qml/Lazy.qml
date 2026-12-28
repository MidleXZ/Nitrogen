import QtQuick

// A menu or dialog that only exists while it is in use.
Loader {
    id: lazy
    // Holds on to what was typed or set in it.
    property bool keep: false
    readonly property bool opened: !!item?.opened
    active: false
    function get() {
        active = true;
        return item;
    }
    function close() { item?.close() }
    Connections {
        target: lazy.item
        function onClosed() {
            Qt.callLater(() => { if (!lazy.keep && !lazy.opened) lazy.active = false });
        }
    }
}
