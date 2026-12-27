import QtQuick

// Ten bands on a dotted curve. Drag a point, or use the arrow keys on it.
Item {
    id: eq
    readonly property var labels: ["32", "64", "125", "250", "500", "1k", "2k", "4k", "8k", "16k"]
    readonly property var gains: win.numbers(prefs.gains, 10)
    readonly property real most: 12
    readonly property real plot: height - 30
    readonly property real gapX: (width - 2 * edge) / 9
    readonly property real edge: 26
    height: 250
    opacity: prefs.eq ? 1 : 0.5
    Behavior on opacity { NumberAnimation { duration: win.shortMs } }
    function set(band, db) {
        const next = gains.slice();
        next[band] = Math.max(-most, Math.min(most, Math.round(db * 2) / 2));
        prefs.gains = next.join(",");
        prefs.eq = true;
    }
    function level(db) { return plot / 2 - db / most * (plot / 2 - 18) }
    // Height of the smooth curve through all points.
    function at(x) {
        const t = Math.max(0, Math.min(8.999, (x - edge) / gapX)), i = Math.floor(t), f = t - i;
        const g = k => gains[Math.max(0, Math.min(9, k))];
        const a = g(i - 1), b = g(i), c = g(i + 1), d = g(i + 2);
        return level(b + 0.5 * f * (c - a + f * (2 * a - 5 * b + 4 * c - d + f * (3 * (b - c) + d - a))));
    }
    Rectangle { anchors.fill: parent; anchors.bottomMargin: 30; radius: Theme.rCard; color: Theme.inset }
    // Dots fill the space between the curve and the middle line.
    Repeater {
        model: Math.floor(eq.width / 12)
        Item {
            id: column
            required property int index
            readonly property real cx: 12 * index + (eq.width - 12 * Math.floor(eq.width / 12)) / 2 + 6
            readonly property real cy: eq.at(cx)
            readonly property real hue: cx / eq.width
            Repeater {
                model: 9
                Rectangle {
                    required property int index
                    readonly property real y0: eq.plot / 2 + (column.cy < eq.plot / 2 ? -1 : 1) * (index + 0.5) * 12
                    readonly property bool lit: Math.abs(y0 - eq.plot / 2) < Math.abs(column.cy - eq.plot / 2) - 5
                    visible: lit
                    width: 4
                    height: 4
                    radius: 2
                    x: column.cx - 2
                    y: y0 - 2
                    color: Theme.mix(Theme.blue, Theme.mint, column.hue)
                    opacity: 0.4
                }
            }
            Rectangle { width: 7; height: 7; radius: 3.5; x: column.cx - 3.5; y: column.cy - 3.5; color: Theme.mix(Theme.blue, Theme.mint, column.hue) }
        }
    }
    Repeater {
        model: 10
        Item {
            id: band
            required property int index
            readonly property real gain: eq.gains[index]
            // Arrow keys belong to the point while it has the focus.
            property bool horizontal: true
            property bool keyControl: true
            width: 40
            height: eq.height
            x: eq.edge + index * eq.gapX - width / 2
            activeFocusOnTab: true
            Accessible.role: Accessible.Slider
            Accessible.name: eq.labels[index] + " hertz, " + gain + " decibels"
            Keys.onUpPressed: eq.set(index, gain + 0.5)
            Keys.onDownPressed: eq.set(index, gain - 0.5)
            Rectangle {
                id: knob
                width: hand.pressed || band.activeFocus ? 24 : hand.containsMouse ? 22 : 18
                height: width
                radius: width / 2
                anchors.horizontalCenter: parent.horizontalCenter
                y: eq.level(band.gain) - height / 2
                color: Theme.ink
                border.width: 4
                border.color: Theme.mix(Theme.blue, Theme.mint, band.index / 9)
                Behavior on width { NumberAnimation { duration: win.shortMs } }
            }
            Rectangle {
                visible: hand.pressed || band.activeFocus || hand.containsMouse
                width: 52
                height: 24
                radius: 12
                color: Theme.bubble
                border.width: 1
                border.color: Theme.edgeStrong
                anchors.horizontalCenter: parent.horizontalCenter
                y: knob.y > 34 ? knob.y - 30 : knob.y + knob.height + 6
                z: 2
                Ink { anchors.centerIn: parent; numeric: true; font.bold: true; font.pixelSize: Theme.smallPx; text: (band.gain > 0 ? "+" : "") + band.gain.toFixed(1) }
            }
            Ink { anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; height: 24; text: eq.labels[band.index]; numeric: true; font.pixelSize: Theme.smallPx; color: Theme.muted }
            MouseArea {
                id: hand
                anchors.fill: parent
                hoverEnabled: true
                preventStealing: true
                cursorShape: Qt.SizeVerCursor
                function pull(mouse) { eq.set(band.index, (eq.plot / 2 - mouse.y) / (eq.plot / 2 - 18) * eq.most) }
                onPressed: mouse => { band.forceActiveFocus(); pull(mouse) }
                onPositionChanged: mouse => { if (pressed) pull(mouse) }
                onDoubleClicked: eq.set(band.index, 0)
            }
        }
    }
}
