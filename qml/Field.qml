import QtQuick

// A scene drawn once per dot at low resolution, then passed through the shared lattice.
Item {
    id: field
    property int kind: 0
    property bool animated: true
    property color tint: prefs.tint
    property real light: 1
    property real strength: prefs.strength
    // Settings of the listener's own scene, kind 15.
    property var recipe: win.recipe
    property real pitch: win.pitch
    property real phase: animated ? win.clock : 21 + kind * 3
    property real sound: animated && win.moving ? win.energy : 0
    property int shown: kind
    property real dimmer: 1
    property real corner: 0
    readonly property real dpr: Screen.devicePixelRatio
    readonly property vector2d pixels: Qt.vector2d(Math.max(1, Math.round(width * dpr)), Math.max(1, Math.round(height * dpr)))
    readonly property vector2d cells: Qt.vector2d(Math.ceil(pixels.x / pitch), Math.ceil(pixels.y / pitch))
    Behavior on tint { ColorAnimation { duration: win.moving ? Theme.pageMs : 0 } }
    Behavior on light { NumberAnimation { duration: win.moving ? Theme.pageMs : 0; easing.type: Easing.OutCubic } }
    // The light goes down, the scene changes, and the light comes back up.
    onKindChanged: {
        if (animated && win.moving && visible) swap.restart()
        else { swap.stop(); shown = kind; dimmer = 1 }
    }
    SequentialAnimation {
        id: swap
        NumberAnimation { target: field; property: "dimmer"; to: 0; duration: Theme.transitionMs; easing.type: Easing.InQuad }
        ScriptAction { script: field.shown = field.kind }
        NumberAnimation { target: field; property: "dimmer"; to: 1; duration: Theme.pageMs; easing.type: Easing.OutQuad }
    }
    ShaderEffect {
        id: scene
        visible: false
        blending: false
        width: field.cells.x
        height: field.cells.y
        layer.enabled: true
        layer.smooth: true
        layer.textureSize: Qt.size(field.cells.x, field.cells.y)
        property vector2d grid: field.cells
        property real phase: field.phase
        property real sound: field.sound
        property int kind: field.shown
        property vector4d form: Qt.vector4d(field.recipe[0], field.recipe[1], field.recipe[2], field.recipe[3])
        property vector4d place: Qt.vector4d(field.recipe[4], field.recipe[5], field.recipe[6], field.recipe[7])
        fragmentShader: "qrc:/shaders/scene.frag.qsb"
    }
    ShaderEffect {
        anchors.fill: parent
        property var source: scene
        property vector2d resolution: field.pixels
        property vector2d grid: field.cells
        property real pitch: field.pitch
        property color tint: field.tint
        property color mint: Theme.mint
        property color base: Theme.base
        property color night: Theme.night
        property real strength: field.strength
        property real light: field.light * field.dimmer
        property real radius: field.corner * field.dpr
        fragmentShader: "qrc:/shaders/field.frag.qsb"
    }
}
