import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Bookmarked places in songs. The song playing now comes first.
Item {
    id: moments
    readonly property var marks: {
        const all = win.library.marks || [], id = win.now?.id;
        return all.filter(m => m.song.id === id).sort((a, b) => a.at - b.at).concat(all.filter(m => m.song.id !== id));
    }
    ListView {
        id: view
        anchors.fill: parent
        clip: true
        model: moments.marks
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: VBar {}
        header: Item { width: 1; height: Theme.s4 }
        footer: Item { width: 1; height: Theme.s16 }
        delegate: AbstractButton {
            id: row
            required property var modelData
            readonly property bool here: modelData.song.id === win.now?.id
            property bool keyControl: true
            width: view.width - Theme.s3
            height: Theme.s16
            hoverEnabled: true
            Accessible.name: modelData.song.title + " at " + win.time(modelData.at)
            onClicked: win.playAt(modelData.song, modelData.at)
            background: Rectangle { radius: Theme.rButton; color: row.hovered ? Theme.inset : Theme.clear; border.width: row.visualFocus ? 2 : 0; border.color: Theme.mint }
            contentItem: RowLayout {
                spacing: Theme.s3
                Art { Layout.leftMargin: Theme.s2; Layout.preferredWidth: 44; Layout.preferredHeight: 44; rounding: Theme.rSmall; url: row.modelData.song.cover || "" }
                Column {
                    Layout.fillWidth: true
                    spacing: 2
                    Ink { width: parent.width; text: row.modelData.song.title; font.bold: true; font.pixelSize: Theme.cardPx; color: row.here ? Theme.mint : Theme.ink }
                    Ink { width: parent.width; text: row.modelData.song.artist; color: Theme.muted }
                }
                Ink { text: win.time(row.modelData.at); numeric: true; font.bold: true; font.pixelSize: Theme.cardPx }
                Act { glyph: "x"; hint: "Remove bookmark"; opacity: row.hovered || activeFocus ? 1 : 0; onClicked: { win.send("mark", row.modelData); win.toast("Bookmark removed", "mark", row.modelData) } }
            }
        }
    }
    StateMessage {
        anchors.centerIn: parent
        width: Math.min(parent.width - Theme.s8, 440)
        height: implicitHeight
        visible: !moments.marks.length
        centered: true
        art: "bookmark"
        title: "No bookmarks yet"
        message: "Keep the drop, the solo or that one line. Press Ctrl+B while a song plays."
        action: win.now ? "Bookmark this moment" : ""
        glyph: "bookmark"
        onTriggered: win.bookmark()
    }
}
