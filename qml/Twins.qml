import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Songs that are in one list more than once. Live takes and remixes never count as copies.
Sheet {
    id: sheet
    width: 620
    property bool asked: false
    readonly property var found: win.duplicates || []
    readonly property int extra: found.reduce((n, g) => n + g.extra.length, 0)
    function look() {
        asked = false;
        win.duplicates = null;
        win.send("duplicates");
        open();
    }
    contentItem: Column {
        spacing: Theme.s4
        Ink {
            width: parent.width
            font.bold: true
            font.pixelSize: Theme.sectionPx
            text: win.duplicates === null ? "Looking for copies…" : sheet.extra ? sheet.extra + (sheet.extra === 1 ? " extra copy" : " extra copies") : "No copies found"
        }
        Ink {
            width: parent.width
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            color: Theme.muted
            text: sheet.extra ? "The first copy of each song stays. Live takes and remixes are left alone." : "Every song is in each list only once."
        }
        ListView {
            id: view
            width: parent.width
            height: Math.min(360, contentHeight)
            visible: count > 0
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: sheet.found
            ScrollBar.vertical: VBar {}
            delegate: RowLayout {
                required property var modelData
                width: view.width - Theme.s3
                height: 56
                spacing: Theme.s3
                Art { Layout.preferredWidth: 40; Layout.preferredHeight: 40; rounding: Theme.rSmall; url: modelData.keep.cover || "" }
                Column {
                    Layout.fillWidth: true
                    Ink { width: parent.width; text: modelData.keep.title; font.bold: true }
                    Ink { width: parent.width; text: modelData.keep.artist; color: Theme.muted; font.pixelSize: Theme.smallPx }
                }
                Ink { text: modelData.name; color: Theme.muted; Layout.maximumWidth: 160 }
                Ink { text: (modelData.extra.length + 1) + "×"; numeric: true; font.bold: true; color: Theme.mint }
            }
        }
        Row {
            anchors.right: parent.right
            spacing: Theme.s2
            Act { text: sheet.extra ? "Keep everything" : "Close"; pill: true; onClicked: sheet.close() }
            Act {
                visible: sheet.extra > 0
                text: sheet.extra === 1 ? "Remove copy" : "Remove " + sheet.extra + " copies"
                primary: true
                pill: true
                onClicked: {
                    win.send("dedupe");
                    win.toast(sheet.extra === 1 ? "Removed one copy" : "Removed " + sheet.extra + " copies");
                    sheet.close();
                }
            }
        }
    }
}
