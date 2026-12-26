import QtQuick

// One pattern for empty and failed content: a dotted picture, what happened, and the next step.
Item {
    id: state
    required property string title
    property string message
    property string action: "Find songs"
    property string glyph: "search"
    property string art: "music"
    property bool centered: false
    property bool slim: false
    property bool grand: false
    signal triggered()
    implicitHeight: slim ? Theme.control : centered ? picture.height + Theme.s4 + words.height : Math.max(picture.height, words.height)
    Accessible.role: Accessible.StaticText
    Accessible.name: title + ". " + message

    DotGlyph {
        id: picture
        visible: !state.slim
        width: state.grand ? 232 : state.centered ? 176 : 128
        height: width
        x: state.centered ? (state.width - width) / 2 : -Theme.s2
        glyph: state.art
    }
    Column {
        id: words
        visible: !state.slim
        x: state.centered ? (state.width - width) / 2 : picture.x + picture.width + (state.grand ? Theme.s8 : Theme.s4)
        y: state.centered ? picture.height + Theme.s4 : Math.max(0, (picture.height - height) / 2)
        width: Math.min(state.grand ? 560 : 420, state.width - (state.centered ? 0 : x))
        spacing: state.grand ? Theme.s2 : Theme.s1
        Ink {
            width: parent.width
            text: state.title
            font.letterSpacing: state.grand ? -1 : 0
            font.pixelSize: state.grand ? Theme.heroPx : state.centered ? Theme.sectionPx : Theme.cardPx + 2
            font.bold: true
            horizontalAlignment: state.centered ? Text.AlignHCenter : Text.AlignLeft
            maximumLineCount: 2
            wrapMode: Text.Wrap
        }
        Ink {
            width: parent.width
            visible: text !== ""
            text: state.message
            color: Theme.muted
            font.pixelSize: state.grand ? Theme.cardPx + 1 : Theme.bodyPx
            horizontalAlignment: state.centered ? Text.AlignHCenter : Text.AlignLeft
            elide: Text.ElideNone
            wrapMode: Text.Wrap
        }
        Item { width: 1; height: Theme.s2; visible: !!state.action }
        Act {
            anchors.horizontalCenter: state.centered ? parent.horizontalCenter : undefined
            visible: !!state.action
            text: state.action
            glyph: state.glyph
            primary: state.grand
            outlined: !state.grand
            height: state.grand ? 44 : Theme.control
            pill: true
            onClicked: state.triggered()
        }
    }
    Row {
        visible: state.slim
        height: parent.height
        spacing: Theme.s4
        Ink {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, state.width - (next.visible ? next.width + Theme.s4 : 0))
            text: [state.title, state.message].filter(Boolean).join(". ")
            color: Theme.muted
        }
        Act {
            id: next
            visible: !!state.action
            text: state.action
            glyph: state.glyph
            outlined: true
            pill: true
            onClicked: state.triggered()
        }
    }
}
