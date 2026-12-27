import QtQuick

// Which rows of a list are selected. Shift extends from the last row that was picked.
QtObject {
    property var set: ({})
    // Positions on screen when the list is filtered.
    property var places: null
    property bool open: false
    property int anchor: -1
    readonly property int count: Object.keys(set).length
    readonly property bool on: open || count > 0
    readonly property var rows: Object.keys(set).map(Number).sort((a, b) => a - b)
    function tap(row, extend) {
        const next = Object.assign({}, set);
        if (extend && anchor >= 0)
            for (let i = Math.min(anchor, row); i <= Math.max(anchor, row); i++)
                if (!places || places.includes(i)) next[i] = true;
        else if (next[row])
            delete next[row];
        else
            next[row] = true;
        anchor = row;
        set = next;
    }
    function all(length) {
        const next = {};
        for (let i = 0; i < length; i++)
            if (!places || places.includes(i)) next[i] = true;
        set = next;
    }
    function clear() {
        set = {};
        anchor = -1;
        open = false;
    }
}
