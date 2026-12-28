import QtQuick
import QtQuick.Controls

Text {
    id: ink
    property bool numeric: false
    color: Theme.ink
    font.family: Theme.family
    font.pixelSize: Theme.bodyPx
    // A number is applied before font.bold of the text that uses this. Font.Medium would come after it and win.
    font.weight: 500
    font.features: ink.numeric ? ({
                "tnum": 1
            }) : ({})
    elide: Text.ElideRight
    verticalAlignment: Text.AlignVCenter
    textFormat: Text.PlainText
    Accessible.name: text
    font.preferTypoLineMetrics: true
}
