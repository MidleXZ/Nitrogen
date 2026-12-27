import QtQuick
import QtQuick.Controls
import QtQuick.Effects

// A list that keeps its place when its rows change and lets song rows be dragged to a new position.
ListView {
    id: list
    property var rows: []
    // Names what is shown. Another value starts at the top.
    property string collection
    property int from: -1
    property bool held: false
    property real rowHeight: 64
    property real pointer: 0
    property real start: 0
    property int focusTo: -1
    readonly property real pull: from < 0 ? 0 : Math.max(-from, Math.min(count - 1 - from, (pointer + contentY - start) / rowHeight)) * rowHeight
    property int to: -1
    onPullChanged: if (held) to = from + Math.round(pull / rowHeight)
    signal sorted(int from, int to)
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    highlightFollowsCurrentItem: false
    ScrollBar.vertical: VBar {}
    EdgeMask { id: mask; parent: list; view: list }
    layer.enabled: contentHeight > height
    layer.effect: MultiEffect { maskEnabled: true; maskSource: mask; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
    onRowsChanged: refresh()
    Component.onCompleted: refresh()
    onCollectionChanged: Qt.callLater(positionViewAtBeginning)
    function refresh() {
        const y = contentY - originY;
        held = false;
        from = to = -1;
        waiting.stop();
        model = rows;
        forceLayout();
        contentY = originY + Math.max(0, Math.min(y, contentHeight - height));
        if (focusTo >= 0) {
            const at = focusTo;
            focusTo = -1;
            positionViewAtIndex(at, ListView.Contain);
            itemAtIndex(at)?.forceActiveFocus();
        }
    }
    function lift(index, y, height) {
        rowHeight = height;
        // The list keeps its current row alive while it scrolls out of sight.
        currentIndex = index;
        pointer = y;
        start = y + contentY;
        from = to = index;
        held = true;
    }
    function drop() {
        if (!held) return;
        held = false;
        if (to === from) from = to = -1;
        else {
            waiting.restart();
            sorted(from, to);
        }
    }
    function step(index, by) {
        if (index + by < 0 || index + by >= count) return;
        focusTo = index + by;
        sorted(index, index + by);
    }
    // The new order arrives with the next change of the rows.
    Timer { id: waiting; interval: 1200; onTriggered: list.from = list.to = -1 }
    FrameAnimation {
        running: list.held
        onTriggered: {
            const edge = 56, near = list.pointer < edge ? list.pointer - edge : Math.max(0, list.pointer - list.height + edge);
            if (near) list.contentY = Math.max(list.originY, Math.min(list.originY + list.contentHeight - list.height, list.contentY + near * 14 * Math.min(frameTime, 0.05)));
        }
    }
}
