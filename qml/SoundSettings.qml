import QtQuick

Column {
    id: page
    spacing: Theme.s8
    readonly property var presets: [["Flat", "0,0,0,0,0,0,0,0,0,0"], ["Bass", "6,5.5,4,2,0,0,0,0,0,0"], ["Warm", "3,3,2.5,1.5,0.5,0,-1,-1.5,-2,-2.5"], ["Vocal", "-2,-2,-1,1,3,4,3.5,2,0,-1"], ["Bright", "-1,-1,0,0,0,1,2.5,4,5,5"], ["Night", "-6,-5,-3,0,1,2,2,1,-1,-3"]]
    Pair {
        id: pair
        SliderSetting {
            width: pair.cell
            title: "Crossfade"
            hint: "The next song starts while the last one ends."
            from: 0
            to: 20
            stepSize: 1
            value: prefs.crossfade
            defaultValue: 0
            // Smart DJ needs this long to line up two beats.
            display: prefs.dj ? Math.max(14, value) + " s" : value > 0 ? value + " s" : "Off"
            onMoved: value => prefs.crossfade = Math.round(value)
            onResetRequested: prefs.crossfade = 0
        }
        Setting {
            width: pair.cell
            title: "Smart DJ"
            hint: "Lines up the beats of two songs while one runs into the other. The crossfade then takes at least 14 seconds."
            Toggle { checked: prefs.dj; hint: "Smart DJ"; onToggled: prefs.dj = !prefs.dj }
        }
        Setting {
            width: pair.cell
            title: "Even volume"
            hint: "Raises quiet songs and lowers loud ones, so you can leave the volume alone."
            Toggle { checked: prefs.even; hint: "Even volume"; onToggled: prefs.even = !prefs.even }
        }
        Setting {
            width: pair.cell
            title: "Equalizer"
            hint: "Raise or lower ten parts of the sound. Double-click a point to set it back."
            Toggle { checked: prefs.eq; hint: "Equalizer"; onToggled: prefs.eq = !prefs.eq }
        }
    }
    Column {
        width: parent.width
        spacing: Theme.s4
        Flow {
            width: parent.width
            spacing: Theme.s2
            Repeater {
                model: page.presets
                Act {
                    required property var modelData
                    text: modelData[0]
                    pill: true
                    outlined: true
                    chosen: prefs.eq && win.numbers(prefs.gains, 10).join() === modelData[1]
                    onClicked: { prefs.gains = modelData[1]; prefs.eq = true }
                }
            }
        }
        Equalizer { width: parent.width }
        Ink { width: parent.width; color: Theme.muted; wrapMode: Text.Wrap; elide: Text.ElideNone; text: "Songs that only play in YouTube’s player keep their own sound. Crossfade, the equalizer, even volume, karaoke, speed, pitch, reverb and the spectrum don’t reach them." }
    }
}
