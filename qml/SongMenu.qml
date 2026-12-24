import QtQuick
import QtQuick.Controls

Popup {
    id: menu
    property var song
    parent: Overlay.overlay
    modal: false
    focus: true
    padding: Theme.s2
    width: 264
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    background: Rectangle {
        radius: Theme.rCard
        color: Theme.overlay
        border.color: Theme.edge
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
            width: parent.width - Theme.s4
            leftPadding: Theme.s2
            height: Theme.s8
            color: Theme.muted
            font.pixelSize: Theme.smallPx
            font.bold: true
            text: menu.song ? menu.song.title + "  ·  " + menu.song.artist : ""
        }
        Rectangle {
            width: parent.width
            height: 1
            color: Theme.edge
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
                win.toast("Added to queue · " + menu.song.title, "remove", win.queue.length);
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
            color: Theme.edge
        }
        Act {
            width: parent.width
            alignLeft: true
            glyph: win.liked(menu.song) ? "check" : "heart"
            text: win.liked(menu.song) ? "Unlike" : "Like"
            onClicked: {
                const adding = !!menu.song && !win.liked(menu.song);
                win.send("like", menu.song);
                menu.close();
                if (adding)
                    win.toast("Added to Liked Songs", "like", menu.song);
            }
        }
        Act {
            width: parent.width
            alignLeft: true
            text: win.albed(menu.song) ? "Remove from Alb's" : "Alb this song"
            glyph: win.albed(menu.song) ? "check" : "disc-3"
            onClicked: {
                const adding = !!menu.song && !win.albed(menu.song);
                win.send("alb", menu.song);
                menu.close();
                if (adding)
                    win.toast("Added to your Alb's", "alb", menu.song);
            }
        }
        Rectangle {
            width: parent.width
            height: 1
            color: Theme.edge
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
