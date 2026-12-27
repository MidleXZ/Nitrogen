import QtQuick
import QtQuick.Layouts

// The music across the whole window. Controls leave after three quiet seconds.
Item {
    id: page
    readonly property var styles: ["Skyline", "Halo", "Tunnel", "Ridges", "Pulse"]
    property real beat: 0
    Levels { id: bands; live: win.playback.status === "Playing" && !win.playback.embed }
    Connections { target: win; function onBeat(strength) { page.beat = strength } }
    FrameAnimation { running: page.beat > 0.001 && win.moving; onTriggered: page.beat *= Math.exp(-Math.min(frameTime, 0.05) * 5) }
    Rectangle { x: -win.gap; y: -win.bodyTop; width: win.width; height: win.height; color: Theme.base; opacity: 0.82 }
    ShaderEffect {
        x: -win.gap
        y: -win.bodyTop
        width: win.width
        height: win.height
        readonly property real dpr: Screen.devicePixelRatio
        property real pitch: win.pitch
        property vector2d resolution: Qt.vector2d(Math.round(width * dpr), Math.round(height * dpr))
        property matrix4x4 low: bands.low
        property matrix4x4 high: bands.high
        property real phase: win.moving ? win.clock : 12
        property real sound: win.moving ? win.energy : 0
        property real beat: page.beat
        property color deep: Theme.blueDeep
        property color blue: Theme.blue
        property color mint: Theme.mint
        property color jade: Theme.jade
        property int style: prefs.visual
        Accessible.ignored: true
        fragmentShader: "qrc:/shaders/visual.frag.qsb"
    }
    RowLayout {
        width: parent.width - Theme.s3
        height: Theme.titleLine
        spacing: Theme.s3
        opacity: win.quiet ? 0 : 1
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: win.moving ? Theme.transitionMs : 0 } }
        Act { Layout.leftMargin: -Theme.s2; glyph: "arrow-left"; hint: "Back (Esc)"; onClicked: win.back() }
        Ink { Layout.fillWidth: true; text: "Visualizer"; font.bold: true; font.pixelSize: Theme.sectionPx }
        Segments { cell: 84; options: page.styles; current: prefs.visual; onPicked: index => prefs.visual = index }
    }
    Ink {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Theme.s8
        visible: !win.now || !!win.playback.embed
        color: Theme.muted
        text: win.now ? "YouTube’s player keeps its sound to itself, so this song can’t be drawn." : "Play a song and it draws itself here."
    }
}
