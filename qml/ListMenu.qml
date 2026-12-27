import QtQuick

// Actions for one playlist or album.
Pop {
    id: menu
    // {kind: "playlist" | "album" | "liked", index, title, data}
    property var entry: null
    readonly property bool list: entry?.kind === "playlist"
    readonly property bool ordered: list && prefs.libSort === "custom"
    readonly property string key: win.pinKey(entry)
    readonly property bool pinned: (win.library.pins || []).includes(key)
    function openFor(e, anchor) {
        entry = e;
        under(anchor);
    }
    contentItem: Column {
        spacing: 2
        Pop.Head { text: menu.entry?.title || "" }
        Pop.Line {}
        Pop.Entry { glyph: "play"; text: "Play"; enabled: (menu.entry?.data?.songs || win.library.likes).length > 0; onClicked: win.send("queue", menu.entry.data?.songs || win.library.likes) }
        Pop.Entry { glyph: menu.pinned ? "pin-off" : "pin"; text: menu.pinned ? "Unpin" : "Pin to Home"; onClicked: win.send("pin", menu.key) }
        Pop.Line { visible: menu.list }
        Pop.Entry { visible: menu.list; glyph: "pencil"; text: "Rename"; onClicked: win.edit("rename", menu.entry.index) }
        Pop.Entry { visible: menu.list; glyph: "image"; text: "Change cover…"; onClicked: win.chooseCover(menu.entry.index) }
        Pop.Entry { visible: menu.list; glyph: "folder"; text: menu.entry?.data?.folder ? "Change folder…" : "Move to folder…"; onClicked: win.edit("folder", menu.entry.index) }
        Pop.Entry { visible: menu.ordered; glyph: "arrow-up"; text: "Move up"; enabled: menu.entry?.index > 0; onClicked: win.send("move", { index: menu.entry.index, to: menu.entry.index - 1 }) }
        Pop.Entry { visible: menu.ordered; glyph: "arrow-down"; text: "Move down"; enabled: menu.entry?.index < win.library.lists.length - 1; onClicked: win.send("move", { index: menu.entry.index, to: menu.entry.index + 1 }) }
        Pop.Line { visible: menu.list }
        Pop.Entry { visible: menu.list; glyph: "trash-2"; text: "Delete…"; onClicked: win.edit("delete", menu.entry.index) }
    }
}
