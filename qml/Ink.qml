import QtQuick
import QtQuick.Controls

Text {
    id: ink
    property bool numeric: false
    color: Theme.ink
    font.family: Theme.family
    font.pixelSize: Theme.bodyPx
    font.weight: Font.Medium
    font.features: ink.numeric ? ({
                "tnum": 1
            }) : ({})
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
