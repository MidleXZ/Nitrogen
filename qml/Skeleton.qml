import QtQuick

// Stands in for content on its way, drawn in dithered dots.
ShaderEffect {
    id: sk
    enum Shape { Plain, Record, Rings }
    property real rounding: Theme.rSmall
    property int shape: Skeleton.Plain
    property color base: Qt.alpha(Theme.selectedSolid, 0.38)
    property color blue: Theme.blue
    property color mint: Theme.mint
    property real reveal: 0
    readonly property real dpr: Screen.devicePixelRatio
    // Lines of text need a finer lattice than covers.
    property real pitch: Math.max(3, Math.round((height < 40 ? 4 : prefs.dots + 1) * dpr))
    property real phase: visible && win.moving ? win.clock : 1.1
    property real span: Math.max(1, win.width * dpr)
    property real radius: Math.min(rounding, width / 2, height / 2) * dpr
    property vector2d resolution: Qt.vector2d(Math.max(1, Math.round(width * dpr)), Math.max(1, Math.round(height * dpr)))
    property vector2d origin: {
        phase // Follows scrolling and page motion.
        const p = mapToItem(null, 0, 0)
        return Qt.vector2d(Math.round(p.x * dpr), Math.round(p.y * dpr))
    }
    Accessible.ignored: true
    fragmentShader: "qrc:/shaders/loading.frag.qsb"
}
