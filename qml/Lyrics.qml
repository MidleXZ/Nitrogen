import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

ColumnLayout {
    RowLayout {
        Act {
            glyph: "arrow-left"
            hint: "Back"
            onClicked: win.back()
        }
        Ink {
            Layout.fillWidth: true
            font.pixelSize: 22
            font.bold: true
            text: win.now?.title || "Lyrics"
        }
    }
    ListView {
        id: lines
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        spacing: 14
        visible: count > 0
        model: win.lyrics.lines || []
        currentIndex: win.playback.line ?? -1
        preferredHighlightBegin: height * 0.38
        preferredHighlightEnd: height * 0.55
        highlightRangeMode: ListView.ApplyRange
        highlightMoveDuration: win.moving ? 300 : 0
        highlightMoveVelocity: -1
        delegate: Ink {
            required property var modelData
            width: lines.width
            wrapMode: Text.Wrap
            horizontalAlignment: Text.AlignHCenter
            font.pixelSize: 26
            font.bold: true
            text: modelData.text || "♪"
            color: ListView.isCurrentItem ? win.mint : win.muted
            TapHandler {
                onTapped: win.send("seek", modelData.time)
            }
        }
    }
    Flickable {
        visible: !lines.count
        Layout.fillHeight: true
        Layout.fillWidth: true
        clip: true
        contentHeight: plain.height
        Ink {
            id: plain
            width: parent.width
            wrapMode: Text.Wrap
            horizontalAlignment: Text.AlignHCenter
            font.pixelSize: 20
            text: win.now ? (win.lyrics.plain || win.lyrics.message || "Looking for lyrics…") : "Play a song to follow its lyrics."
        }
    }
    Ink {
        Layout.alignment: Qt.AlignHCenter
        color: win.muted
        text: win.lyrics.credit || ""
    }
}
