pragma Singleton
import QtQuick

QtObject {
    property color tint: blue
    readonly property color base: "#07122A"
    readonly property color night: "#0B1B3A"
    readonly property color surface: "#12264C"
    readonly property color ink: "#EAF4FF"
    readonly property color muted: Qt.alpha(ink, 0.72)
    readonly property color faint: Qt.alpha(ink, 0.52)
    readonly property color blue: "#3B82F6"
    readonly property color blueDeep: "#2563CF"
    readonly property color primary: "#235FCC"
    readonly property color primaryHover: "#2868D0"
    readonly property color primaryDown: "#1E4FB0"
    readonly property color jade: "#00A86B"
    readonly property color mint: "#5EEAD4"
    readonly property color rose: "#FF9CAC"
    readonly property color danger: "#C73451"
    readonly property color clear: "transparent"
    readonly property color mask: "white"
    readonly property color coolTint: mix(blue, mint, Math.max(0, Math.min(1, tint.g - tint.r + 0.18)))
    readonly property color background: mix(base, tint, 0.035)
    readonly property color glass: Qt.alpha(mix(night, tint, 0.055), 0.84)
    readonly property color raisedSolid: mix(surface, tint, 0.05)
    readonly property color raised: Qt.alpha(raisedSolid, 0.86)
    readonly property color raisedTop: Qt.alpha(raisedSolid, 0.9)
    readonly property color raisedLow: Qt.alpha(night, 0.82)
    readonly property color inset: Qt.alpha(ink, 0.07)
    readonly property color overlay: mix(night, coolTint, 0.055)
    readonly property color scrim: Qt.alpha(base, 0.65)
    readonly property color bubble: raisedSolid
    readonly property color hover: Qt.alpha(coolTint, 0.17)
    readonly property color pressed: Qt.alpha(blue, 0.28)
    readonly property color selected: Qt.alpha(mint, 0.16)
    readonly property color selectedSolid: mix(surface, blue, 0.5)
    readonly property color edge: Qt.alpha(ink, 0.13)
    readonly property color edgeStrong: Qt.alpha(ink, 0.35)
    readonly property color highlight: Qt.alpha(ink, 0.45)
    readonly property color track: Qt.alpha(ink, 0.26)
    readonly property color knobOff: "#475F7C"
    readonly property color aura: Qt.alpha(mint, 0.32)
    readonly property color accent: mix(mint, coolTint, 0.1)
    readonly property color sceneShade: Qt.alpha(base, 0.66)
    readonly property int s16: 64
    readonly property int target: 32
    readonly property int control: 36
    readonly property int barHeight: 80
    readonly property int tipMs: 500
    readonly property int transitionMs: 220
    readonly property int pulseMs: 900
    readonly property real spring: 4.5
    readonly property real damping: 0.36
    readonly property int displayLine: 48
    readonly property int titleLine: 38
    readonly property int sectionLine: 28
    readonly property int bodyLine: 20
    readonly property int captionLine: 16
    function columns(w) { return Math.max(2, Math.floor((w + s4) / 188)); }

    // Spacing scale: 4 / 8 / 12 / 16 / 24 / 32 / 48.
    readonly property int s1: 4
    readonly property int s2: 8
    readonly property int s3: 12
    readonly property int s4: 16
    readonly property int s6: 24
    readonly property int s8: 32
    readonly property int s12: 48

    readonly property int rPanel: 24
    readonly property int rCard: 18
    readonly property int rButton: 12
    readonly property int rSmall: 8
    readonly property int rPill: 999
    readonly property int rCapsule: rPanel

    // Type — Manrope, bundled.
    readonly property string family: "Manrope"
    readonly property int heroPx: 44
    readonly property int titlePx: 32
    readonly property int sectionPx: 22
    readonly property int cardPx: 15
    readonly property int bodyPx: 14
    readonly property int smallPx: 12
    readonly property int lyricPx: 30

    readonly property int hoverMs: 120
    readonly property int pressMs: hoverMs
    readonly property int pageMs: 380
    readonly property int slidePx: 24
    readonly property int slowMs: pageMs
    readonly property int staggerMs: 28
    readonly property int flightMs: 320
    readonly property int dropMs: 470
    readonly property int burstMs: 520

    // Shadows: wide and soft.
    readonly property color shadow: "#52010B19"
    readonly property color shadowSoft: "#4D010B19"
    readonly property color shadowDeep: "#8C010B19"
    readonly property int shadowBlur: 40
    readonly property int shadowLift: 8
    readonly property int cardBlur: 20
    readonly property int cardLift: 8

    // Blend two colors and walk the blue → mint → jade spectrum ramp.
    function mix(a, b, t) {
        return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, 1);
    }
    function spectrum(t) {
        t = Math.max(0, Math.min(1, t));
        return t < 0.55 ? mix(blue, mint, t / 0.55) : mix(mint, jade, (t - 0.55) / 0.45);
    }

    // Background tint presets.
    readonly property var swatches: ["#3B82F6", "#00A86B", "#5EEAD4", "#0B1B3A", "#628CFF", "#1CA7CC", "#156A75", "#EDF5FC"]

    // Blue and jade shade pairs used by genre dot art and placeholders.
    readonly property var blueJade: [
        ["#1D4ED8", "#38BDF8"],
        ["#047857", "#5EEAD4"],
        ["#1E3A8A", "#3B82F6"],
        ["#0F766E", "#2DD4BF"],
        ["#1E40AF", "#22D3EE"],
        ["#065F46", "#34D399"],
        ["#2563CF", "#5EEAD4"],
        ["#155E75", "#60A5FA"],
        ["#0E7490", "#5EEAD4"],
        ["#1D4ED8", "#00A86B"],
        ["#0369A1", "#99F6E4"],
        ["#0D9488", "#93C5FD"],
        ["#1E3A8A", "#5EEAD4"],
        ["#0F766E", "#38BDF8"],
        ["#2563CF", "#86EFAC"]
    ]
}
