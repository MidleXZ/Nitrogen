import QtQuick

// Short radial burst of jade and blue dots for a confirmed heart tap.
Item {
    id: burst
    property int count: 14
    property real progress: 0
    visible: progress > 0 && progress < 1
    z: 20
    width: 1
    height: 1
    Accessible.ignored: true

    function fire() {
        if (!win.moving)
            return;
        anim.stop();
        progress = 0;
        anim.start();
    }
    Connections {
        target: win
        function onMovingChanged() {
            if (!win.moving) {
                anim.stop();
                burst.progress = 0;
            }
        }
    }
    NumberAnimation {
        id: anim
        target: burst
        property: "progress"
        from: 0
        to: 1
        duration: Theme.burstMs
        easing.type: Easing.OutQuad
    }
    Repeater {
        model: burst.count
        Rectangle {
            required property int index
            readonly property real angle: (index / burst.count) * Math.PI * 2 + 0.3
            readonly property real reach: (index % 2 ? 20 : 27) + (index % 3) * 3
            readonly property real size: index % 3 === 0 ? 5 : 4
            width: size
            height: size
            radius: width / 2
            color: index % 2 ? Theme.mint : Theme.blue
            x: burst.width / 2 + Math.cos(angle) * reach * burst.progress - width / 2
            y: burst.height / 2 + Math.sin(angle) * reach * burst.progress - height / 2
            opacity: burst.visible ? Math.min(1, burst.progress * 10) * Math.pow(1 - burst.progress, 0.6) * 1.35 : 0
        }
    }
}
