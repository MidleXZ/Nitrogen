import QtQuick

// Staggered page entry. Each block reads its own share of one interruptible timeline.
Item {
    id: arrival
    property int blocks: 8
    property real at: 1e6
    visible: false
    function of(index) {
        const t = Math.max(0, Math.min(1, (at - index * Theme.staggerMs) / Theme.transitionMs));
        return 1 - Math.pow(1 - t, 3);
    }
    function settle() {
        run.stop();
        at = 1e6;
    }
    Component.onCompleted: if (win.moving) run.start()
    Connections {
        target: win
        function onMovingChanged() { if (!win.moving) arrival.settle() }
    }
    NumberAnimation {
        id: run
        target: arrival
        property: "at"
        from: 0
        to: arrival.blocks * Theme.staggerMs + Theme.transitionMs
        duration: to
        onFinished: arrival.at = 1e6
    }
}
