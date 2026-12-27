import QtQuick

// The player's bands, mirrored around the play controls.
Item {
    id: root
    property alias live: bands.live
    property real aperture: 200
    readonly property real side: Math.max(0, (width - aperture) / 2)
    Accessible.ignored: true
    Levels { id: bands; running: root.visible }
    component Wing: ShaderEffect {
        width: root.side
        height: root.height
        visible: width > 24
        property real bars: Math.max(6, Math.min(32, Math.floor(width / 7)))
        property vector2d resolution: Qt.vector2d(width * Screen.devicePixelRatio, height * Screen.devicePixelRatio)
        property real unit: Screen.devicePixelRatio
        property matrix4x4 low: bands.low
        property matrix4x4 high: bands.high
        property matrix4x4 lowPeak: bands.lowPeak
        property matrix4x4 highPeak: bands.highPeak
        property color blue: Theme.blue
        property color mint: Theme.mint
        property color jade: Theme.jade
        property real flip: 0
        fragmentShader: "qrc:/shaders/spectrum.frag.qsb"
    }
    Wing { flip: 1 }
    Wing { anchors.right: parent.right }
}
