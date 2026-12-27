import QtQuick

// The listener's own scene. The panorama above moves its light.
Column {
    id: editor
    spacing: Theme.s6
    readonly property var parts: win.recipe
    function set(at, value) {
        const next = parts.slice();
        next[at] = Math.round(value * 100) / 100;
        prefs.recipe = next.join(",");
    }
    // Eight numbers in one short text that can be sent to a friend.
    function code() { return "N1-" + parts.map((v, i) => i === 0 ? v : Math.round(v * 100) + (i === 4 || i === 5 ? 100 : 0)).join(".") }
    function read(text) {
        const hit = /N1-(\d(?:\.\d{1,3}){7})(?!\d)/.exec(text);
        if (!hit) return false;
        const v = hit[1].split(".").map(Number);
        const next = v.map((n, i) => i === 0 ? n : (i === 4 || i === 5 ? n - 100 : n) / 100);
        if (v[0] > 5 || next.some((n, i) => i > 0 && (n > 1 || n < (i === 4 || i === 5 ? -1 : 0)))) return false;
        prefs.recipe = next.join(",");
        return true;
    }
    Row {
        spacing: Theme.s4
        Segments { cell: 78; options: ["Orb", "Waves", "Rays", "Drops", "Cloud", "Weave"]; current: Math.round(editor.parts[0]); onPicked: index => editor.set(0, index) }
        Act { anchors.verticalCenter: parent.verticalCenter; glyph: "dices"; hint: "Mix everything"; onClicked: prefs.recipe = [Math.floor(Math.random() * 6), ...[1, 2, 3].map(() => Math.random()), Math.random() * 1.4 - 0.7, Math.random() * 1.2 - 0.6, 0.35 + Math.random() * 0.5, Math.random()].map(v => Math.round(v * 100) / 100).join(",") }
        Act { anchors.verticalCenter: parent.verticalCenter; glyph: "copy"; text: editor.width > 900 ? "Copy code" : ""; hint: "Copy code"; onClicked: { desktop.copy(editor.code()); win.toast("Scene code copied: " + editor.code()) } }
        Act { anchors.verticalCenter: parent.verticalCenter; glyph: "download"; text: editor.width > 900 ? "Paste code" : ""; hint: "Paste code"; onClicked: win.toast(editor.read(desktop.pasted()) ? "Scene loaded" : "Copy a scene code first. It starts with N1.") }
    }
    Pair {
        id: pair
        Repeater {
            model: [["Size", "How large the shape is.", 1], ["Detail", "How many parts it has.", 2], ["Color", "From your light’s color to light jade.", 3], ["Light", "How bright it is.", 6], ["Spread", "How far the light reaches.", 7]]
            SliderSetting {
                required property var modelData
                readonly property real start: [0, 0.55, 0.35, 0.6, 0, 0, 0.55, 0.55][modelData[2]]
                width: pair.cell
                title: modelData[0]
                hint: modelData[1]
                stepSize: 0.01
                value: editor.parts[modelData[2]]
                defaultValue: start
                display: Math.round(value * 100) + "%"
                onMoved: value => editor.set(modelData[2], value)
                onResetRequested: editor.set(modelData[2], start)
            }
        }
    }
}
