import QtQuick

// Speed, pitch, room and vinyl of the music, from the play bar.
Pop {
    id: menu
    width: 656
    padding: Theme.s4
    readonly property var speeds: [0.8, 0.9, 1, 1.15, 1.25, 1.35]
    readonly property var looks: [
        { name: "Normal", rate: 1, pitch: 0, reverb: 0, vinyl: false },
        { name: "Slowed + reverb", rate: 0.85, pitch: -2.8, reverb: 0.55, vinyl: false },
        { name: "Nightcore", rate: 1.25, pitch: 3.9, reverb: 0, vinyl: false },
        { name: "Vinyl", rate: 1, pitch: 0, reverb: 0.12, vinyl: true }
    ]
    readonly property var kept: { try { const list = JSON.parse(prefs.looks); return Array.isArray(list) ? list : [] } catch (e) { return [] } }
    readonly property var chosen: looks.concat(kept).find(l => same(l)) || null
    property bool naming: false
    onClosed: naming = false
    function same(l) {
        const now = win.look
        return Math.abs(l.rate - now.rate) < 0.006 && Math.abs(l.pitch - now.pitch) < 0.06 && Math.abs(l.reverb - now.reverb) < 0.01 && l.vinyl === now.vinyl
    }
    function use(l) {
        prefs.linked = Math.abs(12 * Math.log2(l.rate) - l.pitch) < 0.06
        win.shape({ rate: l.rate, pitch: l.pitch, reverb: l.reverb, vinyl: l.vinyl })
    }
    function keep(name) {
        name = name.trim()
        if (!name) return
        const all = kept.filter(l => l.name !== name).concat(Object.assign({ name: name }, win.look))
        prefs.looks = JSON.stringify(all.slice(-12))
        naming = false
    }
    contentItem: Row {
        spacing: Theme.s8
        Column {
            width: 308
            spacing: Theme.s4
            Segments {
                cell: 50
                options: menu.speeds.map(p => "×" + p)
                current: menu.speeds.findIndex(p => Math.abs(p - win.look.rate) < 0.001)
                onPicked: index => win.shape({ rate: menu.speeds[index] })
            }
            Dial {
                width: parent.width
                title: "Speed"
                display: "×" + value.toFixed(2)
                value: win.look.rate
                from: 0.5
                to: 2
                nudge: 0.05
                grain: 0.01
                rest: 1
                onMoved: value => win.shape({ rate: value })
            }
            Dial {
                width: parent.width
                title: "Pitch"
                display: (value > 0.04 ? "+" : value < -0.04 ? "−" : "") + Math.abs(value).toFixed(1) + " st"
                value: win.look.pitch
                from: -12
                to: 12
                nudge: 0.5
                grain: 0.1
                onMoved: value => win.shape({ pitch: value })
            }
            Setting {
                title: "Link speed to pitch"
                hint: "Like vinyl and tape: faster is higher"
                // The pitch stays where it is when the link ends.
                Toggle { checked: prefs.linked; hint: "Link speed to pitch"; onToggled: { const pitch = win.look.pitch; prefs.linked = !prefs.linked; if (!prefs.linked) win.shape({ pitch: pitch }) } }
            }
        }
        Column {
            width: 284
            spacing: Theme.s4
            Flow {
                width: parent.width
                spacing: Theme.s1 + 2
                Repeater {
                    model: menu.looks.concat(menu.kept)
                    Act {
                        required property var modelData
                        text: modelData.name
                        pill: true
                        outlined: true
                        chosen: menu.chosen?.name === modelData.name
                        onClicked: menu.use(modelData)
                    }
                }
                Act { visible: !menu.chosen && !menu.naming; text: "Save sound"; glyph: "plus"; size: 15; pill: true; onClicked: { menu.naming = true; name.forceActiveFocus() } }
                Act { visible: menu.kept.some(l => l.name === menu.chosen?.name); text: "Remove"; glyph: "trash-2"; size: 15; pill: true; onClicked: prefs.looks = JSON.stringify(menu.kept.filter(l => l.name !== menu.chosen.name)) }
            }
            Row {
                visible: menu.naming
                width: parent.width
                spacing: Theme.s2
                Entry { id: name; width: parent.width - save.width - Theme.s2; placeholderText: "Name of this sound"; maximumLength: 24; onAccepted: menu.keep(text) }
                Act { id: save; height: name.height; text: "Save"; primary: true; pill: true; enabled: name.text.trim() !== ""; onClicked: menu.keep(name.text) }
            }
            SliderSetting {
                title: "Reverb"
                value: win.look.reverb
                display: value < 0.01 ? "Off" : value < 0.3 ? "Small room" : value < 0.6 ? "Large room" : value < 0.85 ? "Hall" : "Big hall"
                onMoved: value => win.shape({ reverb: value })
                onResetRequested: win.shape({ reverb: 0 })
            }
            Setting {
                title: "Vinyl"
                hint: "Softer highs and a little crackle"
                Toggle { checked: win.look.vinyl; hint: "Vinyl"; onToggled: win.shape({ vinyl: !win.look.vinyl }) }
            }
            Pop.Line {}
            Setting {
                title: "Remember for this song"
                hint: "It always opens with this sound"
                opacity: win.now ? 1 : 0.45
                Toggle { checked: !!win.ownTune; enabled: !!win.now; hint: "Remember for this song"; onToggled: win.rememberTune(!win.ownTune) }
            }
            Setting {
                title: "Keep across tracks"
                hint: "Off sets the next song back to normal"
                Toggle { checked: prefs.keepTune; hint: "Keep across tracks"; onToggled: prefs.keepTune = !prefs.keepTune }
            }
            Ink { visible: !!win.playback.embed; width: parent.width; color: Theme.muted; wrapMode: Text.Wrap; elide: Text.ElideNone; text: "This song plays in YouTube’s player, which keeps its own speed and sound." }
        }
    }
}
