import QtQuick

// Snow in December and on snowy days, fireworks around New Year.
ShaderEffect {
    id: season
    property date today: new Date()
    readonly property int month: today.getMonth()
    readonly property int day: today.getDate()
    readonly property bool newYear: (month === 11 && day === 31) || (month === 0 && day === 1)
    property int mode: !win.moving || !prefs.animateBackground ? 0 : prefs.seasons && newYear ? 2 : (prefs.seasons && month === 11) || win.snowing ? 1 : 0
    property real pitch: win.pitch
    property real phase: visible ? win.clock : 0
    property vector2d resolution: Qt.vector2d(Math.round(width * Screen.devicePixelRatio), Math.round(height * Screen.devicePixelRatio))
    property color blue: Theme.blue
    property color mint: Theme.mint
    property color ink: Theme.ink
    visible: mode > 0 && opacity > 0.01
    Accessible.ignored: true
    fragmentShader: "qrc:/shaders/season.frag.qsb"
    Timer { interval: 600000; running: prefs.seasons; repeat: true; onTriggered: season.today = new Date() }
}
