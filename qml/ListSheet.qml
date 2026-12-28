import QtQuick
import QtQuick.Controls

// Names a playlist or folder, deletes a playlist, or adds songs to one.
Sheet {
    id: dialog
    width: 420
    property alias text: input.text
    function ask(text) {
        input.text = text;
        open();
        input.forceActiveFocus();
    }
    // A folder without a name takes the playlist out of its folder.
    readonly property bool canSubmit: win.mode === "delete" || win.mode === "folder" || input.text.trim().length > 0
    function submit() {
        if (!canSubmit)
            return;
        if (win.mode.startsWith("create"))
            win.send("create", { name: input.text, songs: win.chosenSongs, rule: win.smartRule });
        else
            win.send(win.mode, { name: input.text, index: win.listIndex });
        // The page of a deleted playlist would show the next one.
        if (win.mode === "delete" && win.page === "Playlist")
            win.go("Library");
        close();
    }
    contentItem: Column {
        spacing: Theme.s4
        Ink {
            width: parent.width
            font.bold: true
            font.pixelSize: Theme.sectionPx
            text: win.mode === "add" ? win.chosenSongs.length === 1 ? win.chosenSongs[0].title : win.chosenSongs.length + " songs" : win.mode === "delete" ? "Delete \u201c" + (win.playlist?.name || "") + "\u201d?" : win.mode === "rename" ? "Rename playlist" : win.mode === "folder" ? "Folder for \u201c" + (win.playlist?.name || "") + "\u201d" : "New playlist"
        }
        TextField {
            id: input
            width: parent.width
            height: 40
            visible: !["add", "delete"].includes(win.mode)
            placeholderText: win.mode === "folder" ? "Folder name" : "Playlist name"
            Accessible.name: placeholderText
            placeholderTextColor: Theme.muted
            color: Theme.ink
            font.family: Theme.family
            font.pixelSize: Theme.bodyPx
            leftPadding: Theme.s3
            maximumLength: 100
            background: Rectangle {
                radius: Theme.rButton
                color: Theme.inset
                border.width: input.activeFocus ? 2 : 1
                border.color: input.activeFocus ? Theme.mint : Theme.edge
            }
            onAccepted: dialog.submit()
            onActiveFocusChanged: if (visible)
                win.typing = activeFocus
        }
        // Folders that already exist.
        Flow {
            id: folders
            readonly property var names: [...new Set(win.library.lists.map(l => l.folder).filter(Boolean))]
            width: parent.width
            spacing: Theme.s2
            visible: win.mode === "folder" && names.length > 0
            Repeater {
                model: folders.names
                Act {
                    required property string modelData
                    text: modelData
                    glyph: "folder"
                    pill: true
                    outlined: true
                    chosen: input.text === modelData
                    onClicked: input.text = chosen ? "" : modelData
                }
            }
        }
        Ink {
            visible: win.mode === "folder"
            width: parent.width
            color: Theme.muted
            text: "Leave the name empty to keep the playlist outside every folder."
            wrapMode: Text.Wrap
        }
        // A smart playlist fills itself.
        Column {
            width: parent.width
            visible: win.mode === "create"
            spacing: Theme.s2
            Ink { text: "Or let it fill itself"; color: Theme.muted }
            Flow {
                width: parent.width
                spacing: Theme.s2
                Repeater {
                    model: [["month", "Liked this month"], ["most", "Most played"], ["week", "Top of the week"], ["forgotten", "Forgotten favourites"]]
                    Act {
                        required property var modelData
                        text: modelData[1]
                        glyph: chosen ? "check" : "wand-sparkles"
                        pill: true
                        outlined: true
                        chosen: win.smartRule === modelData[0]
                        onClicked: {
                            const named = !input.text || input.text === win.smartName;
                            win.smartRule = chosen ? "" : modelData[0];
                            win.smartName = win.smartRule ? modelData[1] : "";
                            if (named)
                                input.text = win.smartName;
                        }
                    }
                }
            }
        }
        Act {
            visible: win.mode === "add"
            glyph: "list-end"
            text: "Add to queue"
            onClicked: {
                if (win.chosenSongs.length === 1)
                    win.enqueue(win.chosenSongs[0], this);
                else {
                    win.send("enqueueAll", win.chosenSongs);
                    win.toast("Added " + win.chosenSongs.length + " songs to the queue");
                }
                dialog.close();
            }
        }
        ListView {
            width: parent.width
            height: Math.min(240, count * 40)
            clip: true
            visible: win.mode === "add" && count > 0
            // Smart playlists choose their own songs.
            model: win.library.lists.map((l, i) => ({ name: l.name, songs: l.songs, at: i, smart: !!l.rule })).filter(l => !l.smart)
            ScrollBar.vertical: VBar {}
            delegate: Act {
                id: choice
                required property var modelData
                readonly property bool holds: win.chosenSongs.length > 0 && win.chosenSongs.every(s => win.has(modelData.songs, s.id))
                width: parent ? parent.width : 0
                alignLeft: true
                glyph: holds ? "check" : "plus"
                text: fontMetrics.elidedText(modelData.name, Qt.ElideRight, width - 60)
                FontMetrics {
                    id: fontMetrics
                    font.pixelSize: 16
                }
                onClicked: {
                    const fresh = win.chosenSongs.filter(s => !win.has(modelData.songs, s.id));
                    const data = { index: modelData.at, songs: holds ? win.chosenSongs : fresh };
                    win.send(holds ? "removeAll" : "addAll", data);
                    win.toast((holds ? "Removed from " : "Added to ") + modelData.name, holds ? "addAll" : "removeAll", data);
                    dialog.close();
                }
            }
        }
        Row {
            anchors.right: parent.right
            spacing: Theme.s2
            Act {
                text: "Cancel"
                pill: true
                onClicked: dialog.close()
            }
            Act {
                text: win.mode === "add" ? "New playlist" : win.mode === "delete" ? "Delete playlist" : "Save"
                primary: true
                pill: true
                enabled: win.mode === "add" || dialog.canSubmit
                onClicked: win.mode === "add" ? win.edit("createWith") : dialog.submit()
            }
        }
    }
}
