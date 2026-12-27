import QtQuick

Pop {
    id: menu
    property var song
    readonly property bool hidden: !!song && win.has(win.library.hidden || [], song.id)
    function openAt(s, sx, sy) {
        song = s;
        show(sx, sy);
    }
    contentItem: Column {
        spacing: 2
        Pop.Head { text: menu.song ? menu.song.title + "  ·  " + menu.song.artist : "" }
        Pop.Line {}
        Pop.Entry { glyph: "list-end"; text: "Play next"; onClicked: { win.toss(menu.song, this, win.queueButton); win.send("playNext", menu.song) } }
        Pop.Entry { id: later; glyph: "list-plus"; text: "Add to queue"; onClicked: win.enqueue(menu.song, later) }
        Pop.Entry { glyph: "plus"; text: "Add to playlist…"; onClicked: win.options(menu.song) }
        Pop.Entry { glyph: "radio"; text: "Start song radio"; onClicked: win.radio(menu.song) }
        Pop.Line {}
        Pop.Entry {
            glyph: win.liked(menu.song) ? "check" : "heart"
            text: win.liked(menu.song) ? "Unlike" : "Like"
            onClicked: {
                const adding = !!menu.song && !win.liked(menu.song);
                win.send("like", menu.song);
                if (adding)
                    win.toast("Added to Liked Songs", "like", menu.song);
            }
        }
        Pop.Entry {
            text: win.albed(menu.song) ? "Remove from Alb's" : "Alb this song"
            glyph: win.albed(menu.song) ? "check" : "disc-3"
            onClicked: {
                const adding = !!menu.song && !win.albed(menu.song);
                win.send("alb", menu.song);
                if (adding)
                    win.toast("Added to your Alb's", "alb", menu.song);
            }
        }
        Pop.Entry {
            glyph: menu.hidden ? "check" : "eye-off"
            text: menu.hidden ? "Suggest this again" : "Not for me"
            onClicked: {
                win.send("hide", menu.song);
                win.toast(menu.hidden ? "This song can be suggested again" : "This song won’t be suggested again", "hide", menu.song);
            }
        }
        Pop.Line {}
        Pop.Entry { glyph: "mic-vocal"; text: "Go to artist"; onClicked: win.artistPage(menu.song.artist, menu.song.artist) }
        Pop.Entry { glyph: "disc-3"; text: "Go to album"; enabled: !!menu.song && menu.song.album.trim().length > 0; onClicked: win.albumFor(menu.song) }
    }
}
