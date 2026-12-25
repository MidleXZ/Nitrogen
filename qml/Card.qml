import QtQuick
import QtQuick.Effects

// Level 3 surface: raised card with a soft gradient and wide shadow.
Item {
    id: card
    property real radius: Theme.rCard
    property color topColor: Theme.raisedTop
    property color bottomColor: Theme.raisedLow
    property bool shadowed: true
    property color borderColor: Theme.clear
    property bool interactive: false
    default property alias content: holder.data

    RectangularShadow {
        visible: card.shadowed
        anchors.fill: fill
        radius: card.radius
        blur: Theme.cardBlur
        offset: Qt.vector2d(0, Theme.cardLift)
        color: Theme.shadowSoft
    }
    Rectangle {
        id: fill
        anchors.fill: parent
        radius: card.radius
        gradient: Gradient {
            GradientStop {
                position: 0
                color: card.topColor
            }
            GradientStop {
                position: 0.42
                color: card.bottomColor
            }
            GradientStop {
                position: 1
                color: card.bottomColor
            }
        }
        border.width: card.borderColor.a > 0 ? 1 : 0
        border.color: card.borderColor
    }
    Item {
        id: holder
        anchors.fill: parent
    }
}
