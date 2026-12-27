import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs
import QtQuick.Effects

// Cover for one playlist: the mosaic of its songs, a picture or a dotted scene.
Sheet {
    id: sheet
    property int index: -1
    readonly property var list: win.library.lists[index] || null
    width: 620
    function choose(cover) {
        win.send("cover", { index: index, cover: cover });
        close();
    }
    FileDialog {
        id: files
        title: "Choose a picture"
        nameFilters: ["Pictures (*.png *.jpg *.jpeg *.webp *.bmp *.gif)"]
        onAccepted: {
            const kept = desktop.keepPicture(selectedFile);
            if (kept) sheet.choose(kept);
            else win.toast("This picture couldn’t be opened.");
        }
    }
    contentItem: Column {
        spacing: Theme.s4
        Ink { width: parent.width; font.bold: true; font.pixelSize: Theme.sectionPx; text: "Cover for “" + (sheet.list?.name || "") + "”" }
        Row {
            spacing: Theme.s2
            Act { text: "Choose a picture…"; glyph: "image"; primary: true; pill: true; onClicked: files.open() }
            Act { text: "Use song covers"; glyph: "layout-grid"; outlined: true; pill: true; enabled: !!sheet.list?.cover; onClicked: sheet.choose("") }
        }
        Grid {
            columns: 5
            spacing: Theme.s2
            Repeater {
                model: sheet.visible ? 15 : 0
                AbstractButton {
                    id: tile
                    required property int index
                    readonly property bool chosen: sheet.list?.cover === "scene:" + index
                    property bool keyControl: true
                    width: Math.floor((sheet.availableWidth + Theme.s2) / 5 - Theme.s2)
                    height: 84
                    hoverEnabled: true
                    Accessible.name: win.names[index] + " cover"
                    onClicked: sheet.choose("scene:" + index)
                    background: Item {
                        layer.enabled: true
                        layer.effect: MultiEffect { maskEnabled: true; maskSource: cut; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
                        Rectangle { id: cut; anchors.fill: parent; radius: Theme.rButton; visible: false; layer.enabled: true }
                        Field { anchors.fill: parent; kind: tile.index; tint: Theme.blueJade[tile.index][1]; animated: false; pitch: Math.max(3, Math.round(3 * dpr)) }
                    }
                    Rectangle { anchors.fill: parent; radius: Theme.rButton; color: Theme.clear; border.width: tile.chosen || tile.hovered || tile.visualFocus ? 2 : 0; border.color: tile.visualFocus ? Theme.ink : tile.chosen ? Theme.mint : Theme.edgeStrong }
                }
            }
        }
        Act { anchors.right: parent.right; text: "Cancel"; pill: true; onClicked: sheet.close() }
    }
}
