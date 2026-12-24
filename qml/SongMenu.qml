import QtQuick
import QtQuick.Controls

Popup {
    id: menu
    property var song
    parent: Overlay.overlay
    modal: false
    focus: true
    padding: 6
    width: 250
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    background: Rectangle {
        radius: 14
        color: "#f20a1830"
        border.color: win.edge
        border.width: 1
    }
    function openAt(s, sx, sy) {
        song = s;
        const layer = menu.parent;
        menu.x = Math.max(8, Math.min(layer ? layer.width - menu.width - 8 : sx, sx));
        menu.y = Math.max(8, Math.min(layer ? layer.height - menu.implicitHeight - 8 : sy, sy));
        menu.open();
    }
    contentItem: Column {
        spacing: 2
        Ink {
            width: parent.width - 16
            leftPadding: 10
            height: 32
            color: win.muted
            font.pixelSize: 12
            font.bold: true
            text: menu.song ? menu.song.title + "  ·  " + menu.song.artist : ""
        }
        Rectangle {
            width: parent.width
            height: 1
            color: win.edge
        }
        Act {
            width: parent.width
            alignLeft: true
            glyph: "list-end"
            text: "Play next"
            onClicked: {
                win.send("playNext", menu.song);
                menu.close();
            }
        }
        Act {
            width: parent.width
            alignLeft: true
            glyph: "list-plus"
            text: "Add to queue"
            onClicked: {
                win.send("enqueue", menu.song);
                win.toast("Added to queue · " + menu.song.title);
                menu.close();
            }
        }
        Act {
            width: parent.width
            alignLeft: true
            glyph: "plus"
            text: "Add to playlist…"
            onClicked: {
                menu.close();
                win.options(menu.song);
            }
        }
        Rectangle {
            width: parent.width
            height: 1
            color: win.edge
        }
        Act {
            width: parent.width
            alignLeft: true
            glyph: win.liked(menu.song) ? "check" : "heart"
            text: win.liked(menu.song) ? "Unlike" : "Like"
            onClicked: {
                win.send("like", menu.song);
                menu.close();
            }
        }
        Act {
            width: parent.width
            alignLeft: true
            text: win.albed(menu.song) ? "Remove from Alb's" : "Alb this song"
            glyph: win.albed(menu.song) ? "check" : "disc-3"
            onClicked: {
                win.send("alb", menu.song);
                menu.close();
            }
        }
        Rectangle {
            width: parent.width
            height: 1
            color: win.edge
        }
        Act {
            width: parent.width
            alignLeft: true
            glyph: "mic-vocal"
            text: "Go to artist"
            onClicked: {
                menu.close();
                win.artistPage(menu.song.artist, menu.song.artist);
            }
        }
        Act {
            width: parent.width
            alignLeft: true
            glyph: "disc-3"
            text: "Go to album"
            enabled: !!menu.song && menu.song.album.trim().length > 0
            onClicked: {
                const s = menu.song;
                menu.close();
                win.albumFor(s);
            }
        }
    }
}
