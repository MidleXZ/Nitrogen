import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Dialogs

Item {
    id: settingsRoot
    property alias view: viewport
    Flickable {
    id: viewport
    anchors.fill: parent
    clip: true
    layer.enabled: contentHeight > height + 1
    layer.effect: MultiEffect {
        maskEnabled: true
        maskSource: viewportMask
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1
    }
    contentWidth: width
    contentHeight: stack.height + Theme.s8
    boundsBehavior: Flickable.StopAtBounds
    ScrollBar.vertical: VBar {}
    function hexOf(c) {
        return String(c).toUpperCase();
    }
    function applyHex() {
        const raw = hex.text.trim().replace(/^#/, "");
        if (/^[0-9a-fA-F]{6}$/.test(raw)) {
            prefs.tint = "#" + raw.toUpperCase();
            hex.error = false;
        } else {
            hex.error = true;
        }
    }
    Column {
        id: stack
        width: viewport.width - Theme.s3
        spacing: Theme.s6
        RowLayout {
            width: parent.width
            spacing: Theme.s2
            Act {
                glyph: "arrow-left"
                hint: "Back"
                onClicked: win.back()
            }
            Ink {
                text: "Settings"
                font.bold: true
                font.pixelSize: Theme.titlePx
                Layout.fillWidth: true
            }
            Ink {
                text: "Reduce Motion"
                color: Theme.muted
                font.pixelSize: Theme.bodyPx
            }
            Rectangle {
                id: motionSwitch
                Layout.preferredWidth: 48
                Layout.preferredHeight: 28
                radius: Theme.rPill
                color: prefs.reduce ? Theme.jade : Theme.knobOff
                border.width: motionSwitch.activeFocus ? 2 : 1
                border.color: motionSwitch.activeFocus ? Theme.ink : Theme.edge
                activeFocusOnTab: true
                Accessible.role: Accessible.CheckBox
                Accessible.name: "Reduce Motion"
                Accessible.checked: prefs.reduce
                Rectangle {
                    width: 22
                    height: 22
                    radius: Theme.rPill
                    anchors.verticalCenter: parent.verticalCenter
                    x: prefs.reduce ? parent.width - width - 3 : 3
                    color: Theme.ink
                    Behavior on x {
                        enabled: win.moving
                        NumberAnimation {
                            duration: Theme.hoverMs + 20
                            easing.type: Easing.OutCubic
                        }
                    }
                }
                Behavior on color {
                    ColorAnimation {
                        duration: win.shortMs
                    }
                }
                HoverHandler {
                    cursorShape: Qt.PointingHandCursor
                }
                TapHandler {
                    onTapped: prefs.reduce = !prefs.reduce
                }
                Keys.onSpacePressed: prefs.reduce = !prefs.reduce
                Keys.onReturnPressed: prefs.reduce = !prefs.reduce
            }
        }
        Column {
            width: parent.width
            spacing: Theme.s3
            RowLayout {
                width: parent.width
                spacing: Theme.s2
                Ink {
                    text: "Background"
                    color: Theme.muted
                    font.pixelSize: Theme.bodyPx
                }
                Ink {
                    text: win.backgroundName
                    color: Theme.mint
                    font.bold: true
                    Layout.fillWidth: true
                }
                Ink {
                    text: "Color"
                    color: Theme.muted
                    font.pixelSize: Theme.bodyPx
                }
                Repeater {
                    model: Theme.swatches
                    Item {
                        id: swatch
                        required property string modelData
                        property bool picked: viewport.hexOf(prefs.tint) === viewport.hexOf(modelData)
                        Layout.preferredWidth: 34
                        Layout.preferredHeight: 34
                        activeFocusOnTab: true
                        Accessible.role: Accessible.RadioButton
                        Accessible.name: "Background color " + modelData
                        Accessible.checked: picked
                        Rectangle {
                            anchors.centerIn: parent
                            width: 28
                            height: 28
                            radius: Theme.rPill
                            color: swatch.modelData
                            border.color: Theme.edge
                            border.width: 1
                        }
                        Rectangle {
                            anchors.fill: parent
                            radius: Theme.rPill
                            color: Theme.clear
                            border.width: swatch.picked || swatch.activeFocus ? 2 : 0
                            border.color: swatch.activeFocus ? Theme.ink : Theme.ink
                            scale: swatch.picked ? 1 : 0.92
                            opacity: swatch.picked || swatch.activeFocus ? 1 : 0
                            Behavior on opacity {
                                NumberAnimation {
                                    duration: win.shortMs
                                }
                            }
                        }
                        Image {
                            anchors.centerIn: parent
                            visible: swatch.picked
                            width: 16
                            height: 16
                            sourceSize: Qt.size(32, 32)
                            source: "qrc:/icons/check.svg"
                        }
                        HoverHandler {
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
                    hint: "Choose a custom color"
                    onClicked: picker.open()
                }
                ColorDialog {
                    id: picker
                    title: "Choose background tint"
                    selectedColor: prefs.tint
                    onAccepted: prefs.tint = selectedColor
                }
            }
            RowLayout {
                width: parent.width
                spacing: Theme.s3
                Ink {
                    text: "Custom color"
                    color: Theme.muted
                    font.pixelSize: Theme.bodyPx
                }
                Rectangle {
                    Layout.preferredWidth: 32
                    Layout.preferredHeight: 32
                    radius: Theme.rButton
                    color: prefs.tint
                    border.color: Theme.edge
                    border.width: 1
                }
                TextField {
                    id: hex
                    property bool error: false
                    Layout.preferredWidth: 132
                    implicitHeight: 38
                    text: viewport.hexOf(prefs.tint)
                    color: Theme.ink
                    font.family: Theme.family
                    font.pixelSize: Theme.bodyPx
                    font.weight: Font.Bold
                    leftPadding: Theme.s3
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
                    onEditingFinished: viewport.applyHex()
                    onAccepted: viewport.applyHex()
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
                            if (!hex.activeFocus)
                                hex.text = viewport.hexOf(prefs.tint);
                        }
                    }
                }
                Act {
                    text: "Apply"
                    outlined: true
                    onClicked: viewport.applyHex()
                }
                Ink {
                    visible: hex.error
                    text: "Enter a hex color like #3B82F6"
                    color: Theme.rose
                    font.pixelSize: Theme.smallPx
                }
                Item {
                    Layout.fillWidth: true
                }
            }
            RowLayout {
                width: parent.width
                spacing: Theme.s6
                Repeater {
                    model: ["Dot size", "Dither strength", "Animation speed"]
                    ColumnLayout {
                        Layout.fillWidth: true
                        required property string modelData
                        required property int index
                        spacing: Theme.s1
                        Ink {
                            text: modelData
                            color: Theme.muted
                            font.pixelSize: Theme.bodyPx
                        }
                        Bar {
                            Layout.fillWidth: true
                            Accessible.name: modelData
                            from: index === 0 ? 2 : 0
                            to: index === 0 ? 12 : index === 1 ? 1 : 3
                            reading: index === 0 ? prefs.dots : index === 1 ? prefs.strength : prefs.speed
                            onMoved: {
                                if (index === 0)
                                    prefs.dots = value;
                                else if (index === 1)
                                    prefs.strength = value;
                                else
                                    prefs.speed = value;
                            }
                        }
                    }
                }
            }
            Grid {
                id: grid
                width: parent.width
                columns: 5
                columnSpacing: Theme.s3
                rowSpacing: Theme.s2
                Repeater {
                    model: win.names
                    Item {
                        id: thumb
                        required property int index
                        required property string modelData
                        property bool chosen: prefs.kind === thumb.index
                        width: (grid.width - grid.columnSpacing * 4) / 5
                        height: Math.round(width * 0.56) + 34
                        activeFocusOnTab: true
                        Accessible.role: Accessible.RadioButton
                        Accessible.name: modelData + " background"
                        Accessible.checked: chosen
                        Item {
                            id: preview
                            anchors.fill: parent
                            anchors.bottomMargin: 34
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
                            }
                        }
                        Rectangle {
                            anchors.fill: preview
                            radius: Theme.rCard
                            color: Theme.clear
                            border.width: thumb.chosen || thumb.activeFocus || hover.hovered ? 2 : 0
                            border.color: thumb.chosen ? Theme.mint : Theme.ink
                        }
                        Rectangle {
                            visible: thumb.chosen
                            anchors.right: preview.right
                            anchors.rightMargin: Theme.s2
                            anchors.top: preview.top
                            anchors.topMargin: Theme.s2
                            width: 24
                            height: 24
                            radius: Theme.rPill
                            color: Theme.mint
                            Image {
                                anchors.centerIn: parent
                                width: 14
                                height: 14
                                sourceSize: Qt.size(28, 28)
                                source: "qrc:/icons/check.svg"
                            }
                        }
                        Ink {
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: Theme.s1
                            text: thumb.modelData
                            font.bold: thumb.chosen
                            color: thumb.chosen ? Theme.mint : Theme.ink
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
    }
    Rectangle {
        id: viewportMask
        anchors.fill: viewport
        visible: false
        layer.enabled: true
        gradient: Gradient {
            GradientStop {
                position: 0
                color: viewport.atYBeginning ? "#ffffff" : "transparent"
            }
            GradientStop {
                position: 0.08
                color: "#ffffff"
            }
            GradientStop {
                position: 1 - Math.min(0.5, Theme.s6 / Math.max(1, viewportMask.height))
                color: "#ffffff"
            }
            GradientStop {
                position: 1
                color: viewport.atYEnd ? "#ffffff" : "transparent"
            }
        }
    }
}
