import QtQuick
import QtQuick.Effects

Rectangle {
    radius: win.rounding
    color: win.panel
    border.color: win.edge
    RectangularShadow {
        z: -1
        anchors.fill: parent
        radius: parent.radius
        blur: 22
        offset: Qt.vector2d(0, 5)
        color: win.shadow
    }
}
