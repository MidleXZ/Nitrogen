import QtQuick
import QtQuick.Controls

Text {
    id: ink
    color: win.ice
    font.family: "Manrope"
    font.pixelSize: 14
    font.weight: Font.Medium
    elide: Text.ElideRight
    verticalAlignment: Text.AlignVCenter
    textFormat: Text.PlainText
    HoverHandler {
        id: hover
    }
    Tip {
        target: ink
        label: ink.text
        wanted: ink.truncated && hover.hovered && ink.visible
    }
}
