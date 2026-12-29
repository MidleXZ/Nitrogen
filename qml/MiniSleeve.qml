import QtQuick

// What the mini player shows beside its controls: the cover, a small record or a cassette.
Item {
    id: sleeve
    required property bool playing
    readonly property real part: win.playback.duration ? Math.min(1, win.position / win.playback.duration) : 0
    property real turn: 0
    FrameAnimation {
        running: prefs.miniStyle > 0 && prefs.miniStyle < 3 && sleeve.visible && sleeve.playing && win.moving
        onTriggered: sleeve.turn = (sleeve.turn + Math.min(frameTime, 0.05) * 120) % 360
    }
    Art { anchors.fill: parent; visible: prefs.miniStyle === 0 || prefs.miniStyle === 3; url: win.now?.cover || "" }
    Loader {
        anchors.fill: parent
        active: prefs.miniStyle === 1 || prefs.miniStyle === 2
        sourceComponent: prefs.miniStyle === 1 ? record : tape
    }
    Component {
        id: record
        Rectangle {
            radius: width / 2
            color: Theme.base
            border.width: 1
            border.color: Theme.edgeStrong
            Repeater {
                model: 3
                Rectangle { required property int index; anchors.centerIn: parent; width: parent.width * (0.9 - index * 0.13); height: width; radius: width / 2; color: Theme.clear; border.width: 1; border.color: Theme.edge }
            }
            Art { id: label; anchors.centerIn: parent; width: Math.round(parent.width * 0.5); height: width; rounding: width / 2; url: win.now?.cover || ""; rotation: sleeve.turn }
            Rectangle { anchors.centerIn: parent; width: Math.max(6, parent.width * 0.06); height: width; radius: width / 2; color: Theme.base }
        }
    }
    Component {
        id: tape
        Item {
            Rectangle {
                id: shell
                anchors.centerIn: parent
                width: parent.width
                height: width * 0.66
                radius: width * 0.07
                color: Theme.surface
                border.width: 1
                border.color: Theme.edgeStrong
                Art { x: parent.width * 0.07; y: x; width: parent.width - 2 * x; height: parent.height * 0.34; rounding: parent.radius * 0.6; url: win.now?.cover || "" }
                Rectangle {
                    x: parent.width * 0.16
                    width: parent.width - 2 * x
                    y: parent.height * 0.48
                    height: parent.height * 0.36
                    radius: height / 2
                    color: Theme.base
                    // The tape winds from the left reel to the right one as the song plays.
                    Repeater {
                        model: 2
                        Item {
                            id: reel
                            required property int index
                            readonly property real full: index ? sleeve.part : 1 - sleeve.part
                            width: parent.height
                            height: width
                            x: index ? parent.width - width : 0
                            rotation: sleeve.turn
                            Rectangle { anchors.centerIn: parent; width: parent.width * (0.56 + 0.4 * reel.full); height: width; radius: width / 2; color: Theme.stackLow }
                            Repeater {
                                model: 6
                                Rectangle {
                                    required property int index
                                    readonly property real angle: index * Math.PI / 3
                                    width: Math.max(2, reel.width * 0.13)
                                    height: width
                                    radius: width / 2
                                    color: Theme.mint
                                    x: reel.width / 2 + Math.cos(angle) * reel.width * 0.19 - width / 2
                                    y: reel.width / 2 + Math.sin(angle) * reel.width * 0.19 - width / 2
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
