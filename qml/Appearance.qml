import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Dialogs

// Settings: a live, unobstructed scene preview beside four focused sections.
Item {
    id: settingsRoot
    property alias view: viewport
    property int tab: 0
    readonly property bool wide: width >= 1080
    readonly property real column: wide ? Math.max(300, Math.min(540, width * 0.36)) : width
    readonly property real previewH: wide ? Math.max(180, Math.min(340, column * 0.56)) : Math.max(148, Math.min(200, height * 0.28))
    readonly property var sceneNotes: [
        "A low sun over water, with cloud shelves and a broken reflection column.",
        "Banded cloud above a bright waterline, with swell and a glitter path.",
        "Three raking shafts from the upper left, drifting motes and soft mist.",
        "A wide woven ribbon riding a slow wave, with companion threads.",
        "A large luminous disc with corona rings, slow rays and a quiet bloom.",
        "Three lifted curtains with vertical striations over a calm horizon.",
        "A drifting caustic web, two swell bands and a fine foaming crest.",
        "Five smooth silhouettes receding into a softly glowing sky.",
        "Three tilted rings around a bright core, each carrying a slow bead.",
        "Two offset wave sources whose rings cross and fade.",
        "A linked chain of bright nodes above a quiet field of distant stars.",
        "Two layers of slanted streaks over a lamp glow and low splash rings.",
        "Jagged mountain ridges in atmospheric perspective under a high glow.",
        "Folded cloud volumes, a bright core, a dark dust lane and scattered stars.",
        "Layered eight-petal rosette with veins, stamen beads and a bright heart."
    ]

    function hexOf(c) {
        return String(c).toUpperCase();
    }
    function applyHex() {
        const raw = hex.text.trim().replace(/^#/, "");
        if (/^[0-9a-fA-F]{6}$/.test(raw)) {
            prefs.tint = "#" + raw.toUpperCase();
            hex.error = false;
            hex.text = hexOf(prefs.tint);
        } else {
            hex.error = true;
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: Theme.s4
        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.s3
            Act {
                glyph: "arrow-left"
                hint: "Back"
                onClicked: win.back()
            }
            Ink {
                Layout.fillWidth: true
                text: "Settings"
                font.bold: true
                font.pixelSize: Theme.titlePx
            }
            Ink {
                text: "Saved on this device"
                color: Theme.muted
                font.pixelSize: Theme.smallPx
            }
        }
        Item {
            id: bodyArea
            Layout.fillWidth: true
            Layout.fillHeight: true
            Column {
                id: previewCol
                width: settingsRoot.wide ? settingsRoot.column : bodyArea.width
                spacing: Theme.s2
                RowLayout {
                    width: parent.width
                    spacing: Theme.s2
                    Ink {
                        text: "Live preview"
                        font.bold: true
                        font.pixelSize: Theme.cardPx + 1
                        Layout.fillWidth: true
                    }
                    Ink {
                        text: win.names[prefs.kind]
                        color: Theme.mint
                        font.bold: true
                    }
                }
                Item {
                    id: previewCard
                    width: parent.width
                    height: settingsRoot.previewH
                    layer.enabled: true
                    layer.effect: MultiEffect {
                        maskEnabled: true
                        maskSource: previewMask
                        maskThresholdMin: 0.5
                        maskSpreadAtMin: 1
                    }
                    Rectangle {
                        id: previewMask
                        anchors.fill: parent
                        radius: Theme.rCard
                        visible: false
                        layer.enabled: true
                    }
                    Field {
                        anchors.fill: parent
                        kind: prefs.kind
                        tint: prefs.tint
                        animated: prefs.animateBackground && !prefs.reduce && win.moving
                    }
                    Rectangle {
                        anchors.fill: parent
                        color: Theme.sceneShade
                    }
                    Rectangle {
                        anchors.fill: parent
                        radius: Theme.rCard
                        color: Theme.clear
                        border.width: 1
                        border.color: Theme.edge
                    }
                }
                Ink {
                    width: parent.width
                    text: settingsRoot.sceneNotes[prefs.kind] || ""
                    color: Theme.muted
                    font.pixelSize: Theme.smallPx
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                    maximumLineCount: 2
                }
            }
            ColumnLayout {
                id: controlsCol
                x: settingsRoot.wide ? previewCol.width + Theme.s8 : 0
                y: settingsRoot.wide ? 0 : previewCol.height + Theme.s4
                width: settingsRoot.wide ? Math.min(bodyArea.width - (previewCol.width + Theme.s8), 900) : bodyArea.width
                height: settingsRoot.wide ? bodyArea.height : bodyArea.height - y
                spacing: Theme.s4
                Segments {
                    id: tabs
                    options: ["Appearance", "Background", "Motion", "Playback"]
                    current: settingsRoot.tab
                    onPicked: index => {
                        if (index === settingsRoot.tab)
                            return;
                        contentLoader.opacity = win.moving ? 0 : 1;
                        settingsRoot.tab = index;
                        viewport.contentY = 0;
                    }
                    Connections {
                        target: win
                        function onMovingChanged() {
                            if (!win.moving) {
                                tabReveal.stop();
                                contentLoader.opacity = 1;
                            }
                        }
                    }
                }
                Flickable {
                    id: viewport
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    contentWidth: width
                    contentHeight: (contentLoader.item ? contentLoader.item.height : 0) + Theme.s16
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.vertical: VBar {}
                    layer.enabled: contentHeight > height + 1
                    layer.effect: MultiEffect {
                        maskEnabled: true
                        maskSource: settingsMask
                        maskThresholdMin: 0.5
                        maskSpreadAtMin: 1
                    }
                    Loader {
                        id: contentLoader
                        width: viewport.width - Theme.s3
                        sourceComponent: settingsRoot.tab === 0 ? appearancePage : settingsRoot.tab === 1 ? backgroundPage : settingsRoot.tab === 2 ? motionPage : playbackPage
                        onLoaded: {
                            if (win.moving && opacity < 1)
                                tabReveal.restart();
                            else
                                opacity = 1;
                        }
                    }
                    NumberAnimation {
                        id: tabReveal
                        target: contentLoader
                        property: "opacity"
                        from: 0
                        to: 1
                        duration: win.moving ? Theme.transitionMs : 0
                        easing.type: Easing.OutCubic
                    }
                }
            }
        }
    }

    Rectangle {
        id: settingsMask
        parent: viewport
        anchors.fill: parent
        visible: false
        layer.enabled: true
        gradient: Gradient {
            GradientStop {
                position: 0
                color: viewport.atYBeginning ? Theme.mask : Theme.clear
            }
            GradientStop {
                position: Math.min(0.5, Theme.s6 / Math.max(1, viewport.height))
                color: Theme.mask
            }
            GradientStop {
                position: 1 - Math.min(0.5, Theme.s6 / Math.max(1, viewport.height))
                color: Theme.mask
            }
            GradientStop {
                position: 1
                color: viewport.atYEnd ? Theme.mask : Theme.clear
            }
        }
    }

    ColorDialog {
        id: picker
        title: "Custom tint"
        selectedColor: prefs.tint
        onAccepted: prefs.tint = selectedColor
    }

    Component {
        id: appearancePage
        Column {
            width: viewport.width - Theme.s3
            spacing: Theme.s6
            Column {
                width: parent.width
                spacing: Theme.s2
                RowLayout {
                    width: parent.width
                    Ink {
                        text: "Color"
                        font.bold: true
                        font.pixelSize: Theme.cardPx + 1
                        Layout.fillWidth: true
                    }
                    Ink {
                        numeric: true
                        text: settingsRoot.hexOf(prefs.tint)
                        color: Theme.muted
                        font.pixelSize: Theme.smallPx
                        font.bold: true
                    }
                }
                Row {
                    spacing: Theme.s2
                    Repeater {
                        model: Theme.swatches
                        Item {
                            id: swatch
                            required property string modelData
                            property bool picked: settingsRoot.hexOf(prefs.tint) === settingsRoot.hexOf(modelData)
                            width: 34
                            height: 34
                            activeFocusOnTab: true
                            Accessible.role: Accessible.RadioButton
                            Accessible.name: "Tint " + modelData
                            Accessible.checked: picked
                            Rectangle {
                                anchors.centerIn: parent
                                width: hover.hovered ? 28 : 26
                                height: width
                                radius: width / 2
                                color: swatch.modelData
                                border.width: 1
                                border.color: Theme.edge
                                Behavior on width {
                                    NumberAnimation {
                                        duration: win.shortMs
                                        easing.type: Easing.OutCubic
                                    }
                                }
                            }
                            Rectangle {
                                anchors.fill: parent
                                radius: Theme.rPill
                                color: Theme.clear
                                border.width: swatch.picked || swatch.activeFocus ? 2 : 0
                                border.color: swatch.picked ? Theme.mint : Theme.ink
                            }
                            Image {
                                anchors.centerIn: parent
                                visible: swatch.picked
                                width: 15
                                height: 15
                                sourceSize: Qt.size(30, 30)
                                source: "qrc:/icons/check.svg"
                            }
                            HoverHandler {
                                id: hover
                                cursorShape: Qt.PointingHandCursor
                            }
                            TapHandler {
                                onTapped: prefs.tint = swatch.modelData
                            }
                            Keys.onSpacePressed: prefs.tint = swatch.modelData
                            Keys.onReturnPressed: prefs.tint = swatch.modelData
                        }
                    }
                    Act {
                        glyph: "palette"
                        hint: "Custom color"
                        outlined: true
                        pill: true
                        implicitWidth: 36
                        implicitHeight: 36
                        onClicked: {
                            picker.selectedColor = prefs.tint;
                            picker.open();
                        }
                    }
                    TextField {
                        id: hex
                        property bool error: false
                        width: 100
                        height: 36
                        text: settingsRoot.hexOf(prefs.tint)
                        color: Theme.ink
                        font.family: Theme.family
                        font.pixelSize: Theme.bodyPx
                        font.weight: Font.Bold
                        leftPadding: Theme.s3
                        rightPadding: Theme.s2
                        maximumLength: 7
                        selectByMouse: true
                        Accessible.name: "Hex color"
                        placeholderText: "#RRGGBB"
                        placeholderTextColor: Theme.muted
                        background: Rectangle {
                            radius: Theme.rButton
                            color: Theme.inset
                            border.width: hex.activeFocus ? 2 : 1
                            border.color: hex.error ? Theme.rose : hex.activeFocus ? Theme.mint : Theme.edge
                        }
                        onEditingFinished: settingsRoot.applyHex()
                        onAccepted: settingsRoot.applyHex()
                        onActiveFocusChanged: if (visible)
                            win.typing = activeFocus
                        onTextEdited: {
                            hex.error = false;
                            const raw = text.trim().replace(/^#/, "");
                            if (/^[0-9a-fA-F]{6}$/.test(raw))
                                prefs.tint = "#" + raw.toUpperCase();
                        }
                        Connections {
                            target: prefs
                            function onTintChanged() {
                                if (!hex.activeFocus || hex.error) {
                                    hex.error = false;
                                    hex.text = settingsRoot.hexOf(prefs.tint);
                                }
                            }
                        }
                    }
                }
                Ink {
                    visible: hex.error
                    width: parent.width
                    text: "Use a six-digit hex color, like #3B82F6"
                    color: Theme.rose
                    font.pixelSize: Theme.smallPx
                }
            }
            Column {
                width: parent.width
                spacing: Theme.s4
                Ink {
                    text: "Texture"
                    font.bold: true
                    font.pixelSize: Theme.cardPx + 1
                }
                SliderSetting {
                    title: "Dot size"
                    hint: "Diameter of the ordered dot matrix."
                    from: 2
                    to: 8
                    stepSize: 0.5
                    value: prefs.dots
                    defaultValue: 4
                    display: value.toFixed(1) + " px"
                    onMoved: value => prefs.dots = value
                    onResetRequested: prefs.dots = 4
                }
                SliderSetting {
                    title: "Dither strength"
                    hint: "Ordered grain mixed into the light."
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
        id: backgroundPage
        Column {
            width: viewport.width - Theme.s3
            spacing: Theme.s3
            RowLayout {
                width: parent.width
                spacing: Theme.s2
                Ink {
                    text: "Scene"
                    font.bold: true
                    font.pixelSize: Theme.cardPx + 1
                    Layout.fillWidth: true
                }
                Ink {
                    numeric: true
                    text: (prefs.kind + 1) + " of " + win.names.length
                    color: Theme.muted
                    font.pixelSize: Theme.smallPx
                    font.bold: true
                }
            }
            Ink {
                width: parent.width
                text: "Fifteen layered scenes built from the same ordered dot material."
                color: Theme.muted
                font.pixelSize: Theme.smallPx
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
            Grid {
                id: gallery
                width: parent.width
                readonly property int cols: width >= 780 ? 5 : width >= 560 ? 4 : 3
                columns: cols
                columnSpacing: Theme.s4
                rowSpacing: Theme.s4
                Repeater {
                    model: win.names
                    Item {
                        id: thumb
                        required property int index
                        required property string modelData
                        property bool chosen: prefs.kind === thumb.index
                        width: (gallery.width - gallery.columnSpacing * (gallery.cols - 1)) / gallery.cols
                        height: Math.round(width * 0.5625) + 30
                        activeFocusOnTab: true
                        Accessible.role: Accessible.RadioButton
                        Accessible.name: modelData + " background"
                        Accessible.checked: chosen
                        Item {
                            id: frame
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: Math.round(thumb.width * 0.5625)
                            layer.enabled: true
                            layer.effect: MultiEffect {
                                maskEnabled: true
                                maskSource: cutout
                                maskThresholdMin: 0.5
                                maskSpreadAtMin: 1
                            }
                            Rectangle {
                                id: cutout
                                anchors.fill: parent
                                radius: Theme.rCard
                                visible: false
                                layer.enabled: true
                            }
                            Field {
                                anchors.fill: parent
                                kind: thumb.index
                                tint: prefs.tint
                                animated: false
                            }
                            Rectangle {
                                anchors.fill: parent
                                color: Theme.sceneShade
                            }
                        }
                        Rectangle {
                            anchors.fill: frame
                            radius: Theme.rCard
                            color: Theme.clear
                            border.width: thumb.chosen || thumb.activeFocus || hover.hovered ? 2 : 0
                            border.color: thumb.chosen ? Theme.mint : hover.hovered ? Theme.ink : Theme.ink
                        }
                        Rectangle {
                            visible: thumb.chosen
                            anchors.right: frame.right
                            anchors.rightMargin: Theme.s2
                            anchors.top: frame.top
                            anchors.topMargin: Theme.s2
                            width: 22
                            height: 22
                            radius: Theme.rPill
                            color: Theme.mint
                            Image {
                                anchors.centerIn: parent
                                width: 13
                                height: 13
                                sourceSize: Qt.size(26, 26)
                                source: "qrc:/icons/check.svg"
                            }
                        }
                        Ink {
                            anchors.top: frame.bottom
                            anchors.topMargin: 7
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: thumb.modelData
                            font.pixelSize: Theme.smallPx + 1
                            font.bold: thumb.chosen
                            color: thumb.chosen ? Theme.mint : Theme.ink
                            elide: Text.ElideNone
                            wrapMode: Text.NoWrap
                        }
                        HoverHandler {
                            id: hover
                            cursorShape: Qt.PointingHandCursor
                        }
                        TapHandler {
                            onTapped: prefs.kind = thumb.index
                        }
                        Keys.onSpacePressed: prefs.kind = thumb.index
                        Keys.onReturnPressed: prefs.kind = thumb.index
                    }
                }
            }
        }
    }

    Component {
        id: motionPage
        Column {
            width: viewport.width - Theme.s3
            spacing: Theme.s6
            Column {
                width: parent.width
                spacing: Theme.s4
                RowLayout {
                    width: parent.width
                    spacing: Theme.s4
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        Ink {
                            text: "Reduce motion"
                            font.bold: true
                            Layout.fillWidth: true
                        }
                        Ink {
                            text: "Still backgrounds, short fades and no page shifts."
                            color: Theme.muted
                            font.pixelSize: Theme.smallPx
                            wrapMode: Text.Wrap
                            elide: Text.ElideNone
                            Layout.fillWidth: true
                        }
                    }
                    Toggle {
                        checked: prefs.reduce
                        hint: "Reduce Motion"
                        onToggled: prefs.reduce = !prefs.reduce
                    }
                }
                RowLayout {
                    width: parent.width
                    spacing: Theme.s4
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        Ink {
                            text: "Animate background"
                            font.bold: true
                            Layout.fillWidth: true
                        }
                        Ink {
                            text: "Slow drift, rays and orbiting light."
                            color: Theme.muted
                            font.pixelSize: Theme.smallPx
                            wrapMode: Text.Wrap
                            elide: Text.ElideNone
                            Layout.fillWidth: true
                        }
                    }
                    Toggle {
                        checked: prefs.animateBackground && !prefs.reduce
                        enabled: !prefs.reduce
                        opacity: enabled ? 1 : 0.45
                        hint: "Animate background"
                        onToggled: prefs.animateBackground = !prefs.animateBackground
                    }
                }
            }
            SliderSetting {
                title: "Animation speed"
                hint: "Pace of scene drift, ripples and pulses."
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
            Ink {
                width: parent.width
                text: "Motion pauses while Nitrogen is hidden or minimized."
                color: Theme.muted
                font.pixelSize: Theme.smallPx
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
        }
    }

    Component {
        id: playbackPage
        Column {
            width: viewport.width - Theme.s3
            spacing: Theme.s6
            SliderSetting {
                title: "Volume"
                hint: "Level used by playback and the transport slider."
                from: 0
                to: 1
                stepSize: 0.01
                value: win.now ? (win.playback.volume ?? prefs.volume) : prefs.volume
                defaultValue: 0.6
                display: Math.round(value * 100) + "%"
                onMoved: value => {
                    prefs.volume = value;
                    win.send("volume", value);
                }
                onResetRequested: {
                    prefs.volume = 0.6;
                    win.send("volume", 0.6);
                }
            }
            SliderSetting {
                title: "Volume step"
                hint: "How far the Up and Down keys change the volume."
                from: 0.05
                to: 0.25
                stepSize: 0.05
                value: prefs.volumeStep
                defaultValue: 0.05
                display: Math.round(value * 100) + "%"
                onMoved: value => prefs.volumeStep = value
                onResetRequested: prefs.volumeStep = 0.05
            }
            RowLayout {
                width: parent.width
                spacing: Theme.s4
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    Ink {
                        text: "Seek step"
                        font.bold: true
                        Layout.fillWidth: true
                    }
                    Ink {
                        text: "Distance moved by the Left and Right keys."
                        color: Theme.muted
                        font.pixelSize: Theme.smallPx
                        wrapMode: Text.Wrap
                        elide: Text.ElideNone
                        Layout.fillWidth: true
                    }
                }
                Segments {
                    options: ["5 s", "10 s", "15 s"]
                    current: Math.max(0, [5, 10, 15].indexOf(prefs.seekStep))
                    onPicked: index => prefs.seekStep = [5, 10, 15][index]
                }
            }
            Ink {
                width: parent.width
                text: "Playback preferences stay on this device and apply to keyboard and transport controls."
                color: Theme.muted
                font.pixelSize: Theme.smallPx
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
        }
    }
}
