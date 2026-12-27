import QtQuick
import QtQuick.Layouts

// Everything that belongs to the song playing now and has no button of its own.
Pop {
    id: menu
    width: 332
    readonly property var sleep: win.playback.sleep || null
    readonly property var section: win.playback.section || null
    readonly property real at: win.playback.position || 0
    contentItem: Column {
        spacing: 2
        Pop.Head {
            text: "Sleep timer" + (menu.sleep ? menu.sleep.end ? "  ·  after this song" : "  ·  " + win.time(menu.sleep.left) + " left" : "")
        }
        Row {
            x: Theme.s1
            spacing: 2
            Repeater {
                model: [0, 15, 30, 45, 60, -1]
                Act {
                    required property int modelData
                    text: modelData < 0 ? "End of song" : modelData ? String(modelData) : "Off"
                    hint: modelData < 0 ? "Stop after this song" : modelData ? "Stop in " + modelData + " minutes" : "Turn the sleep timer off"
                    pill: true
                    implicitWidth: modelData < 0 ? 108 : 40
                    enabled: modelData >= 0 || !!win.now
                    chosen: modelData < 0 ? !!menu.sleep?.end : modelData === 0 && !menu.sleep
                    onClicked: win.send("sleep", modelData < 0 ? { end: true } : modelData ? { minutes: modelData } : null)
                }
            }
        }
        Item { width: 1; height: Theme.s1 }
        Pop.Line {}
        Pop.Head { text: "Loop a section" + (menu.section ? "  ·  " + win.time(menu.section.from) + (menu.section.to ? " to " + win.time(menu.section.to) : "") : "") }
        Row {
            x: Theme.s1
            spacing: Theme.s1
            Act { text: menu.section ? "New start" : "Start here"; pill: true; outlined: true; enabled: !!win.now; onClicked: win.send("section", { from: menu.at }) }
            Act { text: "End here"; pill: true; outlined: true; enabled: !!menu.section && menu.at > menu.section.from + 1; onClicked: win.send("section", { from: menu.section.from, to: menu.at }) }
            Act { text: "Clear"; pill: true; visible: !!menu.section; onClicked: win.send("section") }
        }
        Item { width: 1; height: Theme.s1 }
        Pop.Line {}
        Pop.Entry { glyph: "bookmark"; text: "Bookmark this moment"; enabled: !!win.now; onClicked: win.bookmark() }
        Pop.Entry { glyph: "radio"; text: "Start song radio"; enabled: !!win.now; onClicked: win.radio(win.now) }
        Pop.Entry { glyph: "save"; text: "Save queue as playlist"; enabled: win.queue.length > 0; onClicked: win.saveQueue() }
        Pop.Line {}
        Pop.Entry { glyph: "audio-lines"; text: "Visualizer"; onClicked: win.go("Visual") }
        Pop.Entry { glyph: prefs.floatLyrics ? "check" : "captions"; text: "Floating lyrics"; onClicked: prefs.floatLyrics = !prefs.floatLyrics }
    }
}
