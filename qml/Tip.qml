import QtQuick

// Asks the shared bubble to explain a control.
QtObject {
    property Item target
    property string label
    property bool wanted: false
    onWantedChanged: wanted ? win.bubble.show(target, label) : win.bubble.hide(target)
    onLabelChanged: if (wanted) win.bubble.label = label
    Component.onDestruction: if (wanted) win.bubble.hide(target)
}
