import QtQuick
import QtQuick.Layouts

RowLayout {
    id: state
    required property string message
    property string action: "Find songs"
    property string glyph: "search"
    signal triggered()
    spacing: Theme.s4
    Ink {
        Layout.fillWidth: true
        text: state.message
        color: Theme.muted
        elide: Text.ElideNone
        wrapMode: Text.Wrap
    }
    Act {
        visible: !!state.action
        text: state.action
        glyph: state.glyph
        outlined: true
        pill: true
        onClicked: state.triggered()
    }
}
