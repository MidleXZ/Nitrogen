import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs

Flickable {
    id: viewport
    clip: true
    contentWidth: width
    contentHeight: stack.height
    ScrollBar.vertical: ScrollBar {
        width: 6
    }
    Column {
        id: stack
        width: viewport.width - 10
        spacing: 16
        RowLayout {
            width: parent.width
            Act {
                glyph: "arrow-left"
                hint: "Back"
                onClicked: win.back()
            }
            Ink {
                text: "Background"
                font.bold: true
                font.pixelSize: 23
                Layout.fillWidth: true
            }
            Act {
                text: "Reduce Motion"
                glyph: prefs.reduce ? "check" : ""
                chosen: prefs.reduce
                onClicked: prefs.reduce = !prefs.reduce
            }
        }
        RowLayout {
            width: parent.width
            spacing: 12
            Act {
                text: "Choose color"
                onClicked: picker.open()
            }
            ColorDialog {
                id: picker
                selectedColor: prefs.tint
                onAccepted: prefs.tint = selectedColor
            }
            Repeater {
                model: win.colors
                Act {
                    required property string modelData
                    hint: modelData
                    onClicked: prefs.tint = modelData
                    background: Rectangle {
                        radius: 18
                        color: modelData
                        border.color: parent.visualFocus || prefs.tint == modelData ? win.ice : win.edge
                        border.width: 3
                    }
                }
            }
            Item {
                Layout.fillWidth: true
            }
            Ink {
                text: win.backgroundName
                color: win.mint
                font.bold: true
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
                    width: (grid.width - grid.spacing * 4) / 5
                    height: Math.min(145, width * 0.52, Math.max(54, (viewport.height - 188) / 3 - 32)) + 32
                    Field {
                        anchors.fill: parent
                        anchors.bottomMargin: 32
                        kind: thumb.index
                    }
                    Ink {
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 5
                        text: thumb.modelData
                        font.bold: prefs.kind === thumb.index
                        color: font.bold ? win.mint : win.ice
                    }
                    Act {
                        anchors.fill: parent
                        hint: thumb.modelData
                        onClicked: prefs.kind = thumb.index
                        background: Rectangle {
                            radius: 5
                            color: parent.hovered ? win.hover : win.clear
                            border.color: prefs.kind === thumb.index || parent.visualFocus ? win.mint : win.clear
                            border.width: 2
                        }
                    }
                }
            }
        }
    }
}
