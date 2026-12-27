import QtQuick

// Smooths the player's 32 bands, lets peaks fall, and rests on a quiet shape when paused.
Item {
    id: root
    property bool live: false
    property bool running: true
    property var levels: Array.from({ length: 32 }, (_, i) => rest(i))
    property var peaks: levels.slice()
    property var fall: Array(32).fill(0)
    property matrix4x4 low
    property matrix4x4 high
    property matrix4x4 lowPeak
    property matrix4x4 highPeak
    property bool settled: false
    visible: false
    function rest(i) {
        return 0.17 + 0.25 * Math.exp(-Math.pow((i - 3) / 5.5, 2)) + 0.17 * Math.exp(-Math.pow((i - 16) / 5, 2)) + 0.06 * Math.exp(-Math.pow((i - 27) / 3.5, 2));
    }
    function publish() {
        low = Qt.matrix4x4(...levels.slice(0, 16));
        high = Qt.matrix4x4(...levels.slice(16));
        lowPeak = Qt.matrix4x4(...peaks.slice(0, 16));
        highPeak = Qt.matrix4x4(...peaks.slice(16));
    }
    function advance(dt) {
        const bands = win.playback.spectrum || [];
        let moved = 0;
        for (let i = 0; i < 32; i++) {
            const aim = live ? Math.max(0.06, Math.pow(Math.min(1, (bands[i] || 0) * (0.85 + i * 0.085)), 0.62)) : rest(i);
            const pace = !live ? 3.6 : aim > levels[i] ? 26 : 9;
            const next = levels[i] + (aim - levels[i]) * (1 - Math.exp(-dt * pace));
            moved = Math.max(moved, Math.abs(aim - next));
            levels[i] = next;
            if (next >= peaks[i]) {
                peaks[i] = next;
                fall[i] = 0;
            } else {
                fall[i] += dt * 1.5;
                peaks[i] = Math.max(next, peaks[i] - fall[i] * dt);
                moved = Math.max(moved, peaks[i] - next);
            }
        }
        settled = !live && moved < 0.003;
        publish();
    }
    function snap() {
        for (let i = 0; i < 32; i++)
            levels[i] = peaks[i] = rest(i);
        settled = true;
        publish();
    }
    onLiveChanged: settled = false
    Component.onCompleted: snap()
    Connections {
        target: win
        function onMovingChanged() { if (!win.moving) root.snap(); else root.settled = false }
    }
    FrameAnimation {
        running: root.running && win.moving && !root.settled
        onTriggered: root.advance(Math.min(frameTime, 0.05))
    }
}
