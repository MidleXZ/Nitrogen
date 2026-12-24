import QtQuick
import QtQuick.Controls

Text {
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
    ToolTip.visible: truncated && hover.hovered
    ToolTip.text: text
    ToolTip.delay: 500
}
