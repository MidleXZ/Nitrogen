import QtQuick

Rectangle {
    id: fade
    required property Flickable view
    readonly property real edge: Math.min(0.5, Theme.s6 / Math.max(height, 1))
    anchors.fill: view
    visible: false
    layer.enabled: true
    gradient: Gradient {
        GradientStop { position: 0; color: fade.view.atYBeginning ? Theme.mask : Theme.clear }
        GradientStop { position: fade.edge; color: Theme.mask }
        GradientStop { position: 1 - fade.edge; color: Theme.mask }
        GradientStop { position: 1; color: fade.view.atYEnd ? Theme.mask : Theme.clear }
    }
}
