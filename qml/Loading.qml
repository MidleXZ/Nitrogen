import QtQuick

// Covers its parent with dots while busy, then dissolves. Quick loads never show it.
Loader {
    id: loading
    property bool busy: false
    property int shape: Skeleton.Plain
    property real rounding: 0
    property bool shown: false
    property real reveal: 0
    anchors.fill: parent
    active: shown
    function follow() {
        if (busy) {
            dissolve.stop()
            reveal = 0
            if (!shown) patience.restart()
        } else {
            patience.stop()
            if (!shown) return
            if (win.moving) dissolve.restart()
            else shown = false
        }
    }
    onBusyChanged: follow()
    Component.onCompleted: follow()
    Timer { id: patience; interval: 60; onTriggered: loading.shown = true }
    NumberAnimation {
        id: dissolve
        target: loading
        property: "reveal"
        from: 0
        to: 1
        duration: Theme.pageMs
        easing.type: Easing.InOutSine
        onFinished: loading.shown = false
    }
    sourceComponent: Skeleton { rounding: loading.rounding; shape: loading.shape; base: Theme.night; reveal: loading.reveal }
}
