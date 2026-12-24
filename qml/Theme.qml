pragma Singleton
import QtQuick

QtObject {
    // Brand palette — blue and jade on deep navy.
    readonly property color night: "#0B1B3A"
    readonly property color ink: "#EAF4FF"
    readonly property color muted: "#B7CBE1"
    readonly property color blue: "#3B82F6"
    readonly property color blueDeep: "#2563CF"
    readonly property color primary: "#2563CF"
    readonly property color primaryHover: "#2F6FDF"
    readonly property color primaryDown: "#1E4FB0"
    readonly property color jade: "#00A86B"
    readonly property color mint: "#5EEAD4"
    readonly property color rose: "#FF9CAC"
    readonly property color danger: "#E5484D"
    readonly property color clear: "transparent"

    // Three surface levels: background, frosted glass panel, raised card.
    readonly property color background: "#0B1B3A"
    readonly property color glass: "#B80A1830"
    readonly property color raised: "#D9142544"
    readonly property color raisedTop: "#E6234066"
    readonly property color raisedLow: "#D9132140"
    readonly property color raisedSolid: "#132440"
    readonly property color inset: "#7D1A304E"
    readonly property color overlay: "#F20A1830"
    readonly property color scrim: "#9905142E"
    readonly property color bubble: "#F5162A46"

    // Interaction.
    readonly property color hover: "#333B82F6"
    readonly property color pressed: "#592563CF"
    readonly property color selected: "#804783DE"
    readonly property color selectedSolid: "#2A4E8E"
    readonly property color edge: "#26EAF4FF"
    readonly property color edgeStrong: "#59EAF4FF"
    readonly property color highlight: "#66EAF4FF"
    readonly property color track: "#50637E"
    readonly property color knobOff: "#475F7C"

    // Spacing scale: 4 / 8 / 12 / 16 / 24 / 32 / 48.
    readonly property int s1: 4
    readonly property int s2: 8
    readonly property int s3: 12
    readonly property int s4: 16
    readonly property int s6: 24
    readonly property int s8: 32
    readonly property int s12: 48

    // Radius: 24 panels, 16 cards, 12 buttons, full pills for chips.
    readonly property int rPanel: 24
    readonly property int rCard: 16
    readonly property int rButton: 12
    readonly property int rSmall: 8
    readonly property int rPill: 999
    readonly property int rCapsule: 28

    // Type — Manrope, bundled.
    readonly property string family: "Manrope"
    readonly property int heroPx: 40
    readonly property int titlePx: 32
    readonly property int sectionPx: 22
    readonly property int cardPx: 16
    readonly property int bodyPx: 14
    readonly property int smallPx: 12
    readonly property int lyricPx: 27

    // Motion: 150 ms hover, 250–350 ms pages.
    readonly property int hoverMs: 150
    readonly property int pressMs: 110
    readonly property int pageMs: 300
    readonly property int slidePx: 24
    readonly property int slowMs: 420

    // Shadows: wide and soft.
    readonly property color shadow: "#73010B19"
    readonly property color shadowSoft: "#4D010B19"
    readonly property color shadowDeep: "#8C010B19"
    readonly property int shadowBlur: 36
    readonly property int shadowLift: 12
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
    readonly property var swatches: ["#3B82F6", "#00A86B", "#5EEAD4", "#0B1B3A", "#9976DD", "#E27087", "#F39E54", "#EDF5FC"]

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
