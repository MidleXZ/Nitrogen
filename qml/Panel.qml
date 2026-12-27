import QtQuick
import QtQuick.Effects

// Level 2 surface: frosted glass with a soft blur and wide shadow.
Item {
    id: panel
    property color color: Theme.glass
    property real borderRadius: Theme.rPanel
    property color borderColor: Theme.rim
    property bool blurred: true
    property real blurAmount: 0.55
    property bool shadowed: true
    property color shadowColor: Theme.shadow
    property real shadowBlur: Theme.shadowBlur
    property int shadowLift: Theme.shadowLift

    RectangularShadow {
        visible: panel.shadowed
        anchors.fill: shape
        radius: panel.borderRadius
        blur: panel.shadowBlur
        offset: Qt.vector2d(0, panel.shadowLift)
        color: panel.shadowColor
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
        live: false
        textureSize: Qt.size(Math.max(1, panel.width / 3), Math.max(1, panel.height / 3))
        function refresh() { if (panel.visible && panel.blurred) scheduleUpdate() }
        onSourceRectChanged: refresh()
        Connections {
            target: prefs
            function onTintChanged() { captured.refresh() }
            function onRecipeChanged() { captured.refresh() }
        }
        Connections {
            target: win.backdrop
            function onDimmerChanged() { captured.refresh() }
            function onLightChanged() { captured.refresh() }
        }
        Connections {
            target: panel
            function onVisibleChanged() { captured.refresh() }
        }
        wrapMode: ShaderEffectSource.ClampToEdge
        sourceItem: panel.blurred ? win.backdrop : null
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
        color: Theme.night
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
    }
    Rectangle {
        anchors.fill: parent
        radius: panel.borderRadius
        color: Theme.clear
        border.width: panel.borderColor.a > 0 ? 1 : 0
        border.color: panel.borderColor
    }
}
