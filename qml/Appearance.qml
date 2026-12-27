import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts

// Settings: seven sections. The ones about looks sit under a panorama of the scene.
Item {
    id: page
    property alias view: viewport
    property int tab: 0
    readonly property var notes: [
        "Half a sun on a low horizon, with ringed halos and a broken reflection.",
        "A lit line above a plane of dots that travels toward you.",
        "Two wide shafts from the upper right, with dust crossing them.",
        "A broad ribbon that turns while tone runs along it.",
        "A large disc cut by widening slits, inside a slow corona.",
        "Three curtains with bright hems and folds that climb.",
        "Lit crests that roll up from the bottom edge in rows.",
        "Side-lit ridges in parallax, with wind ripples up close.",
        "Thin tilted paths and small bodies around a bright core.",
        "Rings that spread from an off-center drop.",
        "Drifting stars that link to their near neighbors.",
        "Three depths of streaks over a wet, glowing floor.",
        "Far peaks in haze, near ones in shadow.",
        "Slow cloud, folded through itself.",
        "Oversized petals that open out of the corner.",
        "Made by you. Drag here to move its light."
    ]
    Arrival { id: arrive; blocks: 3 }

    ColumnLayout {
        anchors.fill: parent
        spacing: Theme.s4
        RowLayout {
            Layout.fillWidth: true
            Layout.rightMargin: Theme.s3
            Layout.preferredHeight: Theme.titleLine
            spacing: Theme.s3
            opacity: arrive.of(0)
            Act { Layout.leftMargin: -Theme.s2; glyph: "arrow-left"; hint: "Back"; onClicked: win.back() }
            Ink { Layout.fillWidth: true; text: "Settings"; font.bold: true; font.pixelSize: Theme.titlePx }
            Segments {
                cell: page.width < 1000 ? 92 : 104
                options: ["Appearance", "Background", "Motion", "Playback", "Sound", "Desktop", "Library"]
                current: page.tab
                onPicked: index => {
                    if (index === page.tab) return
                    page.tab = index
                    viewport.contentY = 0
                    if (win.moving) reveal.restart()
                }
            }
        }
        ScrollPage {
            id: viewport
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentHeight: stack.height + Theme.s16
            Column {
                id: stack
                width: viewport.width - Theme.s3
                spacing: Theme.s8
                Item {
                    id: panorama
                    visible: page.tab < 3
                    width: parent.width
                    height: Math.round(Math.max(172, Math.min(380, win.height * 0.31)))
                    opacity: arrive.of(1)
                    layer.enabled: true
                    layer.effect: MultiEffect { maskEnabled: true; maskSource: panoramaCut; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
                    Rectangle { id: panoramaCut; anchors.fill: parent; radius: Theme.rPanel; visible: false; layer.enabled: true }
                    Field { id: scene; anchors.fill: parent; kind: win.sceneKind; animated: prefs.animateBackground && win.moving }
                    Rectangle {
                        anchors.fill: parent
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0; color: Qt.alpha(Theme.base, 0.86) }
                            GradientStop { position: 0.55; color: Theme.clear }
                        }
                    }
                    Column {
                        x: Theme.s8
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: Theme.s6
                        width: Math.min(460, parent.width * 0.5)
                        spacing: Theme.s1
                        Ink { text: win.names[win.sceneKind]; font.pixelSize: Theme.heroPx; font.bold: true; font.letterSpacing: -1 }
                        Ink { width: parent.width; text: page.notes[win.sceneKind]; font.pixelSize: Theme.cardPx; color: Theme.muted; wrapMode: Text.Wrap; elide: Text.ElideNone }
                    }
                    MouseArea {
                        anchors.fill: parent
                        enabled: win.sceneKind === 15
                        preventStealing: true
                        cursorShape: enabled ? Qt.SizeAllCursor : Qt.ArrowCursor
                        function aim(mouse) {
                            const next = win.recipe.slice()
                            next[4] = Math.max(-1, Math.min(1, Math.round((mouse.x / width * 2 - 1) * 100) / 100))
                            next[5] = Math.max(-1, Math.min(1, Math.round((mouse.y / height * 2 - 1) * 100) / 100))
                            prefs.recipe = next.join(",")
                        }
                        onPressed: mouse => aim(mouse)
                        onPositionChanged: mouse => { if (pressed) aim(mouse) }
                    }
                }
                Loader {
                    id: section
                    width: parent.width
                    opacity: arrive.of(2) * shown
                    property real shown: 1
                    sourceComponent: [appearance, background, motion, playback, sound, outside, library][page.tab]
                    NumberAnimation { id: reveal; target: section; property: "shown"; from: 0; to: 1; duration: Theme.transitionMs; easing.type: Easing.OutCubic }
                    Connections { target: win; function onMovingChanged() { if (!win.moving) { reveal.stop(); section.shown = 1 } } }
                }
            }
        }
    }
    ColorPicker { id: picker; onAboutToShow: win.openPop = picker; onClosed: if (win.openPop === picker) win.openPop = null }
    Component { id: sound; SoundSettings {} }
    Component { id: outside; DesktopSettings {} }
    Component { id: library; LibrarySettings {} }

    Component {
        id: appearance
        Pair {
            id: looks
            Column {
                width: looks.cell
                spacing: Theme.s4
                SectionTitle { text: "Color" }
                Row {
                    spacing: Theme.s2
                    Repeater {
                        model: Theme.swatches.concat("custom")
                        Item {
                            id: swatch
                            required property string modelData
                            required property int index
                            readonly property bool custom: modelData === "custom"
                            readonly property bool preset: Theme.swatches.some(c => Qt.colorEqual(c, prefs.tint))
                            readonly property bool picked: custom ? !preset : Qt.colorEqual(prefs.tint, modelData)
                            property bool keyControl: true
                            width: 40
                            height: 40
                            activeFocusOnTab: true
                            Accessible.role: Accessible.RadioButton
                            Accessible.name: custom ? "Custom color" : "Tint " + modelData
                            Accessible.checked: picked
                            function choose() { custom ? picker.openAt(swatch) : prefs.tint = modelData }
                            Accessible.onPressAction: choose()
                            Keys.onSpacePressed: choose()
                            Keys.onReturnPressed: choose()
                            Rectangle {
                                anchors.fill: parent
                                radius: width / 2
                                color: Theme.clear
                                border.width: swatch.picked || swatch.activeFocus ? 2 : 0
                                border.color: swatch.activeFocus ? Theme.ink : Theme.mint
                            }
                            Rectangle {
                                anchors.centerIn: parent
                                width: over.hovered ? 32 : 30
                                height: width
                                radius: width / 2
                                color: swatch.custom ? swatch.picked ? prefs.tint : Theme.inset : swatch.modelData
                                border.width: 1
                                border.color: Theme.edgeStrong
                                Behavior on width { NumberAnimation { duration: win.shortMs; easing.type: Easing.OutCubic } }
                            }
                            Image { anchors.centerIn: parent; visible: swatch.custom; width: 16; height: 16; sourceSize: Qt.size(32, 32); source: "qrc:/icons/palette.svg" }
                            HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
                            TapHandler { onTapped: swatch.choose() }
                            Tip { target: swatch; label: "Custom color"; wanted: swatch.custom && over.hovered }
                        }
                    }
                }
                Ink { width: parent.width; text: "Colors the light in every scene. Text and controls stay readable with any choice."; color: Theme.muted; wrapMode: Text.Wrap; elide: Text.ElideNone }
            }
            Column {
                width: looks.cell
                spacing: Theme.s4
                SectionTitle { text: "Dots" }
                SliderSetting {
                    title: "Spacing"
                    hint: "Distance between dots across the whole window."
                    from: 2
                    to: 8
                    stepSize: 1
                    value: prefs.dots
                    defaultValue: 4
                    display: (value + 2).toFixed(0) + " px"
                    onMoved: value => prefs.dots = value
                    onResetRequested: prefs.dots = 4
                }
                SliderSetting {
                    title: "Dither"
                    hint: "How strongly the ordered pattern breaks up soft light."
                    from: 0
                    to: 1
                    stepSize: 0.05
                    value: prefs.strength
                    defaultValue: 0.55
                    display: Math.round(value * 100) + "%"
                    onMoved: value => prefs.strength = value
                    onResetRequested: prefs.strength = 0.55
                }
            }
        }
    }
    Component {
        id: background
        Column {
        spacing: Theme.s8
        Setting {
            title: "Scene"
            hint: prefs.sceneMode === 1 ? "Changes with the time of day, from sunrise to a starry night." : prefs.sceneMode === 2 ? "Follows the weather in your city, from Open-Meteo. The city is the only thing it gets." : "Stays with the one you choose below."
            Segments { cell: 104; options: ["My choice", "Time of day", "Weather"]; current: prefs.sceneMode; onPicked: index => prefs.sceneMode = index }
        }
        Row {
            visible: prefs.sceneMode === 2
            spacing: Theme.s2
            Entry { id: city; placeholderText: "City"; text: prefs.city; maximumLength: 80; onAccepted: weather.find(text) }
            Act { height: city.height; text: "Use this city"; outlined: true; pill: true; loading: weather.busy; onClicked: weather.find(city.text) }
            Ink { anchors.verticalCenter: parent.verticalCenter; leftPadding: Theme.s2; color: weather.problem ? Theme.rose : Theme.muted; text: weather.problem || (prefs.spot ? weather.label : "Enter a city to start.") }
        }
        SceneEditor { width: parent.width; visible: win.sceneKind === 15 }
        Grid {
            id: gallery
            width: parent.width
            opacity: prefs.sceneMode ? 0.55 : 1
            columns: width > 1000 ? 8 : 4
            columnSpacing: Theme.s4
            rowSpacing: Theme.s6
            Repeater {
                model: win.names
                Item {
                    id: thumb
                    required property int index
                    required property string modelData
                    readonly property bool chosen: win.sceneKind === index
                    function choose() { prefs.sceneMode = 0; prefs.kind = index }
                    property bool keyControl: true
                    property real drift: 21 + index * 3
                    width: (gallery.width + gallery.columnSpacing) / gallery.columns - gallery.columnSpacing
                    height: frame.height + Theme.s2 + Theme.bodyLine
                    activeFocusOnTab: true
                    Accessible.role: Accessible.RadioButton
                    Accessible.name: modelData + " background"
                    Accessible.checked: chosen
                    Accessible.onPressAction: choose()
                    Keys.onSpacePressed: choose()
                    Keys.onReturnPressed: choose()
                    FrameAnimation { running: over.hovered && win.moving; onTriggered: thumb.drift += Math.min(frameTime, 0.05) * 1.6 }
                    Item {
                        id: frame
                        width: parent.width
                        height: Math.round(width * 0.62)
                        layer.enabled: true
                        layer.effect: MultiEffect { maskEnabled: true; maskSource: cutout; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
                        Rectangle { id: cutout; anchors.fill: parent; radius: Theme.rButton; visible: false; layer.enabled: true }
                        Field { anchors.fill: parent; kind: thumb.index; animated: false; phase: thumb.drift; pitch: Math.max(3, Math.round(3 * dpr)) }
                    }
                    Rectangle {
                        anchors.fill: frame
                        anchors.margins: -Theme.s1
                        radius: Theme.rButton + Theme.s1
                        color: Theme.clear
                        border.width: thumb.chosen || thumb.activeFocus ? 2 : over.hovered ? 1 : 0
                        border.color: thumb.activeFocus ? Theme.ink : thumb.chosen ? Theme.mint : Theme.edgeStrong
                    }
                    Ink {
                        anchors.top: frame.bottom
                        anchors.topMargin: Theme.s2
                        width: parent.width
                        text: thumb.modelData
                        font.bold: thumb.chosen
                        color: thumb.chosen ? Theme.mint : over.hovered ? Theme.ink : Theme.muted
                    }
                    HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: thumb.choose() }
                }
            }
        }
        }
    }
    Component {
        id: motion
        Pair {
            id: moves
            Column {
                width: moves.cell
                spacing: Theme.s6
                Setting {
                    title: "Animate background"
                    hint: "Scenes drift and answer the music."
                    Toggle { checked: prefs.animateBackground && !prefs.reduce; enabled: !prefs.reduce; opacity: enabled ? 1 : 0.45; hint: "Animate background"; onToggled: prefs.animateBackground = !prefs.animateBackground }
                }
                Setting {
                    title: "Reduce motion"
                    hint: "Holds scenes still and swaps movement for short fades."
                    Toggle { checked: prefs.reduce; hint: "Reduce motion"; onToggled: prefs.reduce = !prefs.reduce }
                }
                Setting {
                    title: "Opening animation"
                    hint: "The name gathers from dots when Nitrogen starts."
                    opacity: prefs.reduce ? 0.45 : 1
                    Toggle { checked: prefs.intro && !prefs.reduce; enabled: !prefs.reduce; hint: "Opening animation"; onToggled: prefs.intro = !prefs.intro }
                }
                Setting {
                    title: "Beat ripples"
                    hint: "Rings leave the play button on strong beats."
                    opacity: prefs.reduce ? 0.45 : 1
                    Toggle { checked: prefs.ripples && !prefs.reduce; enabled: !prefs.reduce; hint: "Beat ripples"; onToggled: prefs.ripples = !prefs.ripples }
                }
            }
            Column {
                width: moves.cell
                spacing: Theme.s4
                SliderSetting {
                    title: "Scene speed"
                    hint: "Motion pauses while Nitrogen is hidden or minimized."
                    enabled: !prefs.reduce
                    opacity: enabled ? 1 : 0.45
                    from: 0.25
                    to: 3
                    stepSize: 0.05
                    value: prefs.speed
                    defaultValue: 1
                    display: value.toFixed(2) + "×"
                    onMoved: value => prefs.speed = value
                    onResetRequested: prefs.speed = 1
                }
                Item { width: 1; height: 1 }
                Setting {
                    title: "Word-by-word lyrics"
                    hint: "Lights up each word. Lyrics only carry a time per line, so the words are estimated."
                    Toggle { checked: prefs.words; hint: "Word-by-word lyrics"; onToggled: prefs.words = !prefs.words }
                }
                Setting {
                    title: "Seasonal touches"
                    hint: "Snow in December and fireworks around New Year."
                    Toggle { checked: prefs.seasons; hint: "Seasonal touches"; onToggled: prefs.seasons = !prefs.seasons }
                }
                Setting {
                    title: "Idle screen"
                    hint: "Shows a clock, the scene and the cover when nobody touches Nitrogen."
                    Segments { cell: 62; options: ["Off", "5 min", "10 min", "30 min"]; current: Math.max(0, [0, 5, 10, 30].indexOf(prefs.idle)); onPicked: index => prefs.idle = [0, 5, 10, 30][index] }
                }
            }
        }
    }
    Component {
        id: playback
        Pair {
            id: sound
            Column {
                width: sound.cell
                spacing: Theme.s6
                SliderSetting {
                    title: "Volume"
                    hint: "Nitrogen opens at this level."
                    from: 0
                    to: 1
                    stepSize: 0.01
                    value: win.now ? (win.playback.volume ?? prefs.volume) : prefs.volume
                    defaultValue: 0.6
                    display: Math.round(value * 100) + "%"
                    onMoved: value => { prefs.volume = value; win.send("volume", value) }
                    onResetRequested: { prefs.volume = 0.6; win.send("volume", 0.6) }
                }
                Setting {
                    title: "Smart shuffle"
                    hint: "Keeps songs by one artist apart."
                    Toggle { checked: prefs.spread; hint: "Smart shuffle"; onToggled: prefs.spread = !prefs.spread }
                }
                Setting {
                    title: "Endless mix"
                    hint: "Adds related songs when the queue runs out."
                    Toggle { checked: prefs.endless; hint: "Endless mix"; onToggled: prefs.endless = !prefs.endless }
                }
                Setting {
                    title: "Ask about updates"
                    hint: "Looks for a newer version when Nitrogen opens. You have " + Qt.application.version + "."
                    Toggle { checked: prefs.askUpdates; hint: "Ask about updates"; onToggled: { prefs.askUpdates = !prefs.askUpdates; if (prefs.askUpdates) updater.check() } }
                }
            }
            Column {
                width: sound.cell
                spacing: Theme.s6
                SliderSetting {
                    title: "Volume step"
                    hint: "Change made by the Up and Down keys."
                    from: 0.05
                    to: 0.25
                    stepSize: 0.05
                    value: prefs.volumeStep
                    defaultValue: 0.05
                    display: Math.round(value * 100) + "%"
                    onMoved: value => prefs.volumeStep = value
                    onResetRequested: prefs.volumeStep = 0.05
                }
                Setting {
                    title: "Seek step"
                    hint: "Jump made by the Left and Right keys."
                    Segments { cell: 64; options: ["5 s", "10 s", "15 s"]; current: Math.max(0, [5, 10, 15].indexOf(prefs.seekStep)); onPicked: index => prefs.seekStep = [5, 10, 15][index] }
                }
                Setting {
                    title: "Fade on pause"
                    hint: "The sound fades for a moment instead of stopping hard."
                    Toggle { checked: prefs.softPause; hint: "Fade on pause"; onToggled: prefs.softPause = !prefs.softPause }
                }
            }
        }
    }
}
