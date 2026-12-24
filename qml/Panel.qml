import QtQuick
import QtQuick.Effects

Item {
    id: panel
    property color color: win.panel
    property real borderRadius: win.rounding
    property color borderColor: win.edge
    property bool blurred: true
    property real blurAmount: 0.62
    RectangularShadow {
        anchors.fill: shape
        radius: panel.borderRadius
        blur: 22
        offset: Qt.vector2d(0, 5)
        color: win.shadow
        z: -1
    }
    Rectangle {
        id: shape
        anchors.fill: parent
        radius: panel.borderRadius
        visible: false
        layer.enabled: true
    }
    ShaderEffectSource {
        id: captured
        anchors.fill: parent
        visible: false
        live: true
        wrapMode: ShaderEffectSource.ClampToEdge
        sourceItem: win.backdrop
        sourceRect: {
            if (!win.backdrop)
                return Qt.rect(0, 0, panel.width, panel.height);
            const p = panel.mapToItem(win.backdrop, 0, 0);
            return Qt.rect(p.x, p.y, panel.width, panel.height);
        }
    }
    Rectangle {
        anchors.fill: parent
        radius: panel.borderRadius
        color: win.night
        visible: !panel.blurred || !win.backdrop
    }
    MultiEffect {
        anchors.fill: parent
        visible: panel.blurred && !!win.backdrop
        source: captured
        autoPaddingEnabled: false
        blurEnabled: true
        blurMax: 20
        blur: panel.blurAmount
        maskEnabled: true
        maskSource: shape
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1
    }
    Rectangle {
        anchors.fill: parent
        radius: panel.borderRadius
        color: panel.color
        border.color: panel.borderColor
        border.width: 1
    }
}
