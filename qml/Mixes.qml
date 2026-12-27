import QtQuick
import QtQuick.Controls
import QtQuick.Effects

// Mixes that start with one press. Each one is a dotted scene.
Item {
    id: mixes
    readonly property int units: width >= 1240 ? 8 : 4
    readonly property real unit: (width + Theme.s3) / units
    readonly property real rise: 124
    height: (8 / units) * rise - Theme.s3
    // Width in units, icon, scene, name, what it does and the artists it grows from.
    readonly property var all: [
        [2, "calendar-days", 5, "Daily mix", "From your artists, new every day", []],
        [1, "coffee", 6, "Focus", "", ["Tycho", "Nils Frahm", "Bonobo", "Ólafur Arnalds", "Boards of Canada", "Rival Consoles", "Max Richter", "Kiasmos"]],
        [1, "moon", 10, "Late night", "", ["The xx", "Portishead", "Massive Attack", "Frank Ocean", "Cigarettes After Sex", "James Blake", "Kavinsky", "Chromatics"]],
        [1, "dumbbell", 2, "Gym", "", ["The Prodigy", "Run the Jewels", "Justice", "Kendrick Lamar", "Rage Against the Machine", "Skrillex", "Pendulum", "Travis Scott"]],
        [1, "cloud-rain", 11, "Rainy day", "", ["Radiohead", "Bon Iver", "Nick Drake", "Phoebe Bridgers", "The National", "Daughter", "Novo Amor", "Elliott Smith"]],
        [2, "dices", 9, "Surprise me", "Artists you haven’t saved yet", ["Khruangbin", "Tame Impala", "Fela Kuti", "Björk", "Rosalía", "Hiatus Kaiyote", "Aphex Twin", "Nina Simone", "Mdou Moctar", "Little Simz", "Beach House", "Sade", "Tinariwen", "Caribou", "Arooj Aftab", "King Gizzard & The Lizard Wizard", "Burial", "Buena Vista Social Club", "Fleetwood Mac", "Thundercat", "Jorge Ben Jor", "Four Tet", "Slowdive", "Anderson .Paak", "Mitski", "Kaytranada", "Air", "Cocteau Twins", "BADBADNOTGOOD", "Hozier"]]
    ]
    function start(index) {
        const [, , , name, , artists] = all[index], now = new Date();
        const day = Math.floor((now.getTime() - now.getTimezoneOffset() * 60000) / 86400000);
        win.send("mix", index === 0 ? { name, kind: "daily", day } : { name: index === 5 ? "a surprise mix" : name, kind: index === 5 ? "surprise" : "mood", artists });
    }
    Repeater {
        model: mixes.all.length
        AbstractButton {
            id: tile
            required property int index
            readonly property var info: mixes.all[index]
            readonly property int before: mixes.all.slice(0, index).reduce((n, m) => n + m[0], 0)
            readonly property bool busy: !!win.mix.busy && (win.mix.name === info[3] || index === 5 && win.mix.name === "a surprise mix")
            property bool keyControl: true
            property real drift: 24 + index * 5
            x: Math.round(before % mixes.units * mixes.unit)
            y: Math.floor(before / mixes.units) * mixes.rise
            width: Math.round(info[0] * mixes.unit - Theme.s3)
            height: mixes.rise - Theme.s3
            hoverEnabled: true
            enabled: !win.mix.busy
            Accessible.name: "Play " + info[3]
            onClicked: mixes.start(index)
            FrameAnimation { running: (tile.hovered || tile.busy) && win.moving; onTriggered: tile.drift += Math.min(frameTime, 0.05) * (tile.busy ? 5 : 1.6) }
            background: Item {
                layer.enabled: true
                layer.effect: MultiEffect { maskEnabled: true; maskSource: cut; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
                Rectangle { id: cut; anchors.fill: parent; visible: false; layer.enabled: true; radius: Theme.rCard }
                Field {
                    anchors.fill: parent
                    kind: tile.info[2]
                    tint: Theme.blueJade[(tile.index * 3 + 1) % 15][1]
                    animated: false
                    phase: tile.drift
                    pitch: Math.max(3, Math.round(4 * dpr))
                    light: tile.hovered || tile.busy ? 1 : 0.8
                }
                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        GradientStop { position: 0; color: Qt.alpha(Theme.base, 0.1) }
                        GradientStop { position: 1; color: Qt.alpha(Theme.base, 0.92) }
                    }
                }
            }
            Rectangle { anchors.fill: parent; radius: Theme.rCard; color: tile.down ? Theme.pressed : Theme.clear; border.width: tile.visualFocus ? 2 : 0; border.color: Theme.mint }
            Rectangle {
                x: Theme.s3
                y: Theme.s3
                width: Theme.target
                height: width
                radius: width / 2
                color: Qt.alpha(Theme.base, 0.6)
                Image { anchors.centerIn: parent; width: 17; height: 17; sourceSize: Qt.size(34, 34); source: "qrc:/icons/" + (tile.hovered ? "play" : tile.info[1]) + ".svg" }
            }
            Column {
                x: Theme.s4
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Theme.s3
                width: parent.width - Theme.s6
                Ink { width: parent.width; text: tile.info[3]; font.bold: true; font.pixelSize: Theme.cardPx + 2 }
                Ink { width: parent.width; visible: !!tile.info[4]; text: tile.busy ? "Finding songs…" : tile.info[4]; color: Theme.muted; font.pixelSize: Theme.smallPx }
            }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
        }
    }
}
