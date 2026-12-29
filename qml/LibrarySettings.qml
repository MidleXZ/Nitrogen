import QtQuick
import QtQuick.Dialogs

Pair {
    id: page
    readonly property int hidden: (win.library.hidden || []).length
    FileDialog {
        id: saver
        title: "Save a backup"
        fileMode: FileDialog.SaveFile
        nameFilters: ["Nitrogen backup (*.json)"]
        defaultSuffix: "json"
        currentFile: "file:Nitrogen library " + new Date().toLocaleDateString(Qt.locale(), "yyyy-MM-dd") + ".json"
        onAccepted: win.send("backup", desktop.path(selectedFile))
    }
    FileDialog {
        id: opener
        title: "Choose a backup"
        nameFilters: ["Nitrogen backup (*.json)"]
        onAccepted: { sure.file = desktop.path(selectedFile); sure.open() }
    }
    Sheet {
        id: sure
        property string file
        width: 460
        onAboutToShow: win.openPop = sure
        onClosed: win.openPop = null
        contentItem: Column {
            spacing: Theme.s4
            Ink { width: parent.width; font.bold: true; font.pixelSize: Theme.sectionPx; text: "Replace your library?" }
            Ink { width: parent.width; color: Theme.muted; wrapMode: Text.Wrap; elide: Text.ElideNone; text: "Everything saved now is replaced by the backup. A copy of the current library stays in the data folder as library-before-restore.json." }
            Row {
                anchors.right: parent.right
                spacing: Theme.s2
                Act { text: "Cancel"; pill: true; onClicked: sure.close() }
                Act { text: "Replace library"; primary: true; pill: true; onClicked: { win.send("restore", sure.file); sure.close() } }
            }
        }
    }
    Column {
        width: page.cell
        spacing: Theme.s6
        Setting {
            title: "Back up your library"
            hint: "Saves likes, albums, playlists, folders and bookmarks to one file."
            Act { text: "Save…"; glyph: "download"; outlined: true; pill: true; onClicked: saver.open() }
        }
        Setting {
            title: "Restore a backup"
            hint: "Puts back everything from a saved file."
            Act { text: "Choose…"; glyph: "upload"; outlined: true; pill: true; onClicked: opener.open() }
        }
        Setting {
            title: "Transfer music"
            hint: "Brings music from your files, other services, apps and computers."
            Act { text: "Open…"; glyph: "arrow-right-left"; outlined: true; pill: true; onClicked: win.transferDialog.get().open() }
        }
    }
    Column {
        width: page.cell
        spacing: Theme.s6
        Setting {
            title: "Copy to another computer"
            hint: "Sends your likes, albums and playlists over Wi-Fi."
            Act { text: "Send…"; glyph: "upload"; outlined: true; pill: true; onClicked: win.transferDialog.get().share() }
        }
        Setting {
            title: "Find copies"
            hint: "Looks for songs that are in the same list twice."
            Act { text: "Look"; glyph: "copy"; outlined: true; pill: true; onClicked: twins.get().look() }
        }
        Setting {
            title: "Songs you don’t want"
            hint: page.hidden ? page.hidden + (page.hidden === 1 ? " song is" : " songs are") + " left out of recommendations and mixes." : "Choose “Not for me” in a song’s menu to leave it out of recommendations."
            Act { text: "Suggest again"; glyph: "rotate-ccw"; outlined: true; pill: true; enabled: page.hidden > 0; onClicked: { win.send("showHidden"); win.toast("Every song can be suggested again") } }
        }
    }
}
