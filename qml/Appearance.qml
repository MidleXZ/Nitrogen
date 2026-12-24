import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs

Flickable {
    id: viewport
    clip: true
    contentWidth: width
    contentHeight: stack.height + 32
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
        width: viewport.width - 10
        spacing: 16
        RowLayout {
            width: parent.width
            spacing: 8
            Act {
                glyph: "arrow-left"
                hint: "Back"
                onClicked: win.back()
            }
            Ink {
                text: "Settings"
                font.bold: true
                font.pixelSize: 24
                Layout.fillWidth: true
            }
            Ink {
                text: "Reduce Motion"
                color: win.muted
                font.pixelSize: 13
            }
            Rectangle {
                id: motionSwitch
                Layout.preferredWidth: 46
                Layout.preferredHeight: 26
                radius: 13
                color: prefs.reduce ? win.mint : "#475f7c"
                border.color: motionSwitch.activeFocus ? win.ice : win.edge
                border.width: 1
                activeFocusOnTab: true
                Accessible.role: Accessible.CheckBox
                Accessible.name: "Reduce Motion"
                Accessible.checked: prefs.reduce
                Rectangle {
                    width: 20
                    height: 20
                    radius: 10
                    anchors.verticalCenter: parent.verticalCenter
                    x: prefs.reduce ? parent.width - width - 3 : 3
                    color: win.ice
                    Behavior on x {
                        enabled: win.moving
                        NumberAnimation {
                            duration: 170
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
            }
        }
        RowLayout {
            width: parent.width
            spacing: 10
            Ink {
                text: "Background"
                color: win.muted
                font.pixelSize: 13
            }
            Ink {
                text: win.backgroundName
                color: win.mint
                font.bold: true
                Layout.fillWidth: true
            }
            Ink {
                text: "Color"
                color: win.muted
                font.pixelSize: 13
            }
            Repeater {
                model: win.colors
                Item {
                    id: swatch
                    required property string modelData
                    property bool picked: viewport.hexOf(prefs.tint) === viewport.hexOf(modelData)
                    Layout.preferredWidth: 34
                    Layout.preferredHeight: 34
                    Rectangle {
                        anchors.centerIn: parent
                        width: 28
                        height: 28
                        radius: 14
                        color: swatch.modelData
                        border.color: "#33eaf4ff"
                        border.width: 1
                    }
                    Rectangle {
                        anchors.fill: parent
                        radius: 17
                        color: win.clear
                        border.color: swatch.picked ? win.ice : swatch.activeFocus ? win.mint : win.clear
                        border.width: 2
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
            spacing: 10
            Ink {
                text: "Custom color"
                color: win.muted
                font.pixelSize: 13
            }
            Rectangle {
                Layout.preferredWidth: 30
                Layout.preferredHeight: 30
                radius: 9
                color: prefs.tint
                border.color: win.edge
                border.width: 1
            }
            TextField {
                id: hex
                property bool error: false
                Layout.preferredWidth: 128
                implicitHeight: 36
                text: viewport.hexOf(prefs.tint)
                color: win.ice
                font.family: "Manrope"
                font.pixelSize: 14
                font.weight: Font.Bold
                maximumLength: 7
                selectByMouse: true
                Accessible.name: "Hex color"
                placeholderText: "#RRGGBB"
                placeholderTextColor: win.muted
                background: Rectangle {
                    radius: 10
                    color: win.inset
                    border.color: hex.error ? "#e27087" : hex.activeFocus ? win.mint : win.edge
                    border.width: 1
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
                color: "#f2a3b1"
                font.pixelSize: 13
            }
            Item {
                Layout.fillWidth: true
            }
        }
        RowLayout {
            width: parent.width
            spacing: 20
            Repeater {
                model: ["Dot size", "Dither strength", "Animation speed"]
                ColumnLayout {
                    Layout.fillWidth: true
                    required property string modelData
                    required property int index
                    Ink {
                        text: modelData
                        color: win.muted
                        font.pixelSize: 13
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
            spacing: 12
            Repeater {
                model: win.names
                Item {
                    id: thumb
                    required property int index
                    required property string modelData
                    property bool chosen: prefs.kind === thumb.index
                    width: (grid.width - grid.spacing * 4) / 5
                    height: Math.round(width * 0.56) + 32
                    Field {
                        anchors.fill: parent
                        anchors.bottomMargin: 32
                        kind: thumb.index
                    }
                    Rectangle {
                        anchors.fill: parent
                        anchors.bottomMargin: 32
                        radius: 6
                        color: win.clear
                        border.color: thumb.chosen || hover.hovered ? (thumb.chosen ? win.mint : win.ice) : win.clear
                        border.width: 2
                    }
                    Rectangle {
                        visible: thumb.chosen
                        anchors.right: parent.right
                        anchors.rightMargin: 7
                        y: 7
                        width: 22
                        height: 22
                        radius: 11
                        color: win.mint
                        Image {
                            anchors.centerIn: parent
                            width: 13
                            height: 13
                            sourceSize: Qt.size(26, 26)
                            source: "qrc:/icons/check.svg"
                        }
                    }
                    Ink {
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 5
                        text: thumb.modelData
                        font.bold: thumb.chosen
                        color: thumb.chosen ? win.mint : win.ice
                    }
                    HoverHandler {
                        id: hover
                        cursorShape: Qt.PointingHandCursor
                    }
                    TapHandler {
                        onTapped: prefs.kind = thumb.index
                    }
                }
            }
        }
    }
}
