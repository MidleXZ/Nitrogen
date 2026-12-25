import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

ColumnLayout {
    readonly property alias lyricView: lyricPane
    spacing: 10
    RowLayout {
        Layout.fillWidth: true
        spacing: 10
        Act {
            glyph: "arrow-left"
            hint: "Back"
            onClicked: win.back()
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            Ink {
                Layout.fillWidth: true
                font.pixelSize: 22
                font.bold: true
                text: win.now?.title || "Lyrics"
            }
            Ink {
                Layout.fillWidth: true
                visible: !!win.now
                color: Theme.muted
                font.pixelSize: 13
                text: win.now?.artist || ""
            }
        }
        Act {
            visible: !!win.now
            glyph: "list-music"
            text: "Now Playing"
            outlined: true
            hint: "Open the Now Playing view"
            onClicked: win.go("Now")
        }
    }
    LyricsView {
        id: lyricPane
        Layout.fillWidth: true
        Layout.fillHeight: true
    }
    Ink {
        Layout.alignment: Qt.AlignHCenter
        color: Theme.muted
        font.pixelSize: 12
        text: {
            const bits = [];
            if (win.lyrics.credit)
                bits.push(win.lyrics.credit);
            if (win.lyrics.plain && !(win.lyrics.lines || []).length)
                bits.push("Scroll for the full lyrics");
            return bits.join("  ·  ");
        }
        visible: text.length > 0
    }
}
