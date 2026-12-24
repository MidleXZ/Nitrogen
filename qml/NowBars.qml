import QtQuick

Item {
    id: bars
    property bool active: false
    property bool playing: false
    visible: active
    implicitWidth: 18
    implicitHeight: 18
    Row {
        anchors.centerIn: parent
        spacing: 2.5
        Repeater {
            model: [0.55, 1.0, 0.7]
            Rectangle {
                id: stem
                required property real modelData
                required property int index
                anchors.bottom: parent.bottom
                width: 3
                radius: 1.5
                color: win.accent
                height: bars.active && bars.playing && win.moving ? 4 : 4 + modelData * 10
                SequentialAnimation on height {
                    running: bars.active && bars.playing && win.moving && bars.visible
                    loops: Animation.Infinite
                    NumberAnimation {
                        from: 4
                        to: 4 + stem.modelData * 14
                        duration: 380 + stem.index * 90
                        easing.type: Easing.InOutSine
                    }
                    NumberAnimation {
                        from: 4 + stem.modelData * 14
                        to: 4
                        duration: 380 + stem.index * 90
                        easing.type: Easing.InOutSine
                    }
                }
            }
        }
    }
}
