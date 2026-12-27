import QtQuick

// Rings that leave the play button on strong beats. Up to four at a time.
ShaderEffect {
    id: ripples
    property vector4d ages: Qt.vector4d(1, 1, 1, 1)
    property vector4d force: Qt.vector4d(0, 0, 0, 0)
    property int next: 0
    property point place: Qt.point(0, 0)
    property point from: Qt.point(width / 2, height / 2)
    property real corner: Theme.rCapsule
    readonly property bool alive: Math.min(ages.x, ages.y, ages.z, ages.w) < 1
    readonly property real dpr: Screen.devicePixelRatio
    property real pitch: win.pitch
    property vector2d resolution: Qt.vector2d(Math.round(width * dpr), Math.round(height * dpr))
    property vector2d origin: Qt.vector2d(Math.round(place.x * dpr), Math.round(place.y * dpr))
    property vector2d centre: Qt.vector2d(from.x * dpr, from.y * dpr)
    property real reach: 330 * dpr
    property real radius: corner * dpr
    property color blue: Theme.blue
    property color mint: Theme.mint
    visible: alive
    Accessible.ignored: true
    fragmentShader: "qrc:/shaders/ripple.frag.qsb"
    function put(v, i, value) {
        const a = [v.x, v.y, v.z, v.w]
        a[i] = value
        return Qt.vector4d(...a)
    }
    Connections {
        target: win
        function onBeat(strength) {
            if (!win.moving || !prefs.ripples) return
            ripples.ages = ripples.put(ripples.ages, ripples.next, 0)
            ripples.force = ripples.put(ripples.force, ripples.next, strength)
            ripples.next = (ripples.next + 1) % 4
        }
    }
    FrameAnimation {
        running: ripples.alive && win.moving
        onTriggered: {
            const step = Math.min(frameTime, 0.05) / 1.05, a = ripples.ages
            ripples.ages = Qt.vector4d(Math.min(1, a.x + step), Math.min(1, a.y + step), Math.min(1, a.z + step), Math.min(1, a.w + step))
        }
    }
}
