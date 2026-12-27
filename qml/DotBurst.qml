import QtQuick

// Short burst of dots on the heart. A like throws them outward. An unlike lets a dotted heart fall apart.
Item {
    id: burst
    property int count: 14
    property bool broken: false
    property real progress: 0
    visible: progress > 0 && progress < 1
    z: 20
    width: 1
    height: 1
    Accessible.ignored: true

    function fire(falling = false) {
        if (!win.moving)
            return;
        anim.stop();
        broken = falling;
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
        duration: burst.broken ? Theme.burstMs * 1.5 : Theme.burstMs
        easing.type: burst.broken ? Easing.Linear : Easing.OutQuad
    }
    Repeater {
        model: burst.visible ? burst.count + (burst.broken ? 6 : 0) : 0
        Rectangle {
            required property int index
            readonly property real angle: (index / (burst.count + (burst.broken ? 6 : 0))) * Math.PI * 2 + (burst.broken ? 0 : 0.3)
            readonly property real reach: (index % 2 ? 20 : 27) + (index % 3) * 3
            // Points of a heart outline, about as large as the icon.
            readonly property real heartX: 9.5 * Math.pow(Math.sin(angle), 3)
            readonly property real heartY: -(7.6 * Math.cos(angle) - 2.9 * Math.cos(2 * angle) - 1.2 * Math.cos(3 * angle) - 0.6 * Math.cos(4 * angle))
            readonly property real p: Math.max(0, burst.progress * 1.25 - (index % 5) * 0.05)
            readonly property real size: burst.broken ? 3.5 : index % 3 === 0 ? 5 : 4
            width: size
            height: size
            radius: width / 2
            color: burst.broken ? (index % 3 ? Theme.ink : Theme.blue) : index % 2 ? Theme.mint : Theme.blue
            x: (burst.broken ? heartX * (1 + p * 1.3) + Math.sin(index * 5.1) * 7 * p : Math.cos(angle) * reach * burst.progress) - width / 2
            y: (burst.broken ? heartY - 9 * p * (index % 4) / 3 + 44 * p * p : Math.sin(angle) * reach * burst.progress) - height / 2
            opacity: burst.broken ? Math.max(0, 1 - p * p) * 0.95 : Math.min(1, burst.progress * 10) * Math.pow(1 - burst.progress, 0.6) * 1.35
        }
    }
}
