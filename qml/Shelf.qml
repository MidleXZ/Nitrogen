import QtQuick
import QtQuick.Effects
import QtQuick.Layouts

// Horizontal shelf with drag, wheel and trackpad scrolling, faded edges, hover-revealed actions and a rising cover play button.
Column {
    id: shelf
    required property string title
    property var items: []
    property string kind: "songs"
    property string message
    property string symbol: "disc-3"
    property bool loading: false
    property bool retry: false
    property bool failed: false
    spacing: Theme.s3
    width: parent.width
    RowLayout {
        width: parent.width
        spacing: Theme.s2
        Ink {
            text: shelf.title
            font.pixelSize: Theme.sectionPx
            font.bold: true
            Layout.fillWidth: true
        }
        Act {
            glyph: "refresh-cw"
            visible: shelf.retry
            hint: "Refresh recommendations"
            onClicked: win.send("discover")
        }
        Act {
            glyph: "chevron-left"
            visible: strip.contentWidth > strip.width + 1
            enabled: !strip.atXBeginning
            hint: "Scroll left"
            onClicked: strip.flick(1600, 0)
        }
        Act {
            glyph: "chevron-right"
            visible: strip.contentWidth > strip.width + 1
            enabled: !strip.atXEnd
            hint: "Scroll right"
            onClicked: strip.flick(-1600, 0)
        }
    }
    Card {
        width: parent.width
        height: 64
        radius: Theme.rCard
        shadowed: false
        topEdge: false
        visible: !shelf.items.length && !shelf.loading
        RowLayout {
            anchors.fill: parent
            anchors.margins: Theme.s3
            spacing: Theme.s3
            Image {
                source: "qrc:/icons/" + shelf.symbol + ".svg"
                sourceSize: Qt.size(44, 44)
                Layout.preferredWidth: 22
                Layout.preferredHeight: 22
            }
            Ink {
                Layout.fillWidth: true
                text: shelf.failed && shelf.retry ? "Couldn't load recommendations. Check your connection and try again." : shelf.message
                color: Theme.muted
            }
            Act {
                text: shelf.failed && shelf.retry ? "Retry" : shelf.retry ? "Try again" : "Search"
                outlined: shelf.failed || shelf.retry
                glyph: shelf.retry ? "refresh-cw" : "search"
                onClicked: shelf.retry ? win.send("discover") : win.focusSearch()
            }
        }
    }
    Row {
        visible: shelf.loading && !shelf.items.length
        spacing: Theme.s4
        Repeater {
            model: 4
            Column {
                required property int index
                spacing: Theme.s2 + 1
                width: Math.max(120, (shelf.width - Theme.s12) / 4)
                Skeleton {
                    width: parent.width
                    height: width
                    radius: Theme.rCard
                }
                Skeleton {
                    width: parent.width * 0.72
                    height: 15
                    radius: 7
                }
                Skeleton {
                    width: parent.width * 0.46
                    height: 12
                    radius: 6
                }
            }
        }
    }
    Item {
        id: viewport
        property int cols: Math.max(3, Math.floor((Math.max(width, 400) + 16) / 198))
        property real tile: (Math.max(width, 400) - (cols - 1) * 16) / cols
        width: parent.width
        height: tile + 86
        visible: strip.count > 0
        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: (event) => {
                const px = event.pixelDelta.x !== 0 ? event.pixelDelta.x : event.pixelDelta.y;
                const d = px !== 0 ? px : event.angleDelta.x !== 0 ? event.angleDelta.x : event.angleDelta.y;
                strip.contentX = Math.max(0, Math.min(Math.max(0, strip.contentWidth - strip.width), strip.contentX - d));
            }
        }
        ListView {
            id: strip
            anchors.fill: parent
            orientation: ListView.Horizontal
            property real tile: viewport.tile
            property bool overflow: contentWidth > width + 1
            spacing: 16
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: shelf.items
            layer.enabled: overflow
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: fadeMask
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1
            }
            delegate: Item {
                id: card
                required property var modelData
                required property int index
                property bool album: shelf.kind === "albums"
                property var song: album ? modelData.songs[0] : modelData
                property bool hot: hover.hovered || playAct.activeFocus || actions.focusedChild !== null
                width: strip.tile
                height: strip.tile + 86
                opacity: 0
                transform: Translate {
                    id: slide
                    y: 14
                }
                function open() {
                    if (card.album)
                        win.openAlbum(card.modelData, cover);
                    else if (card.song)
                        win.send("play", card.song);
                }
                Component.onCompleted: {
                    if (win.moving)
                        intro.restart();
                    else {
                        card.opacity = 1;
                        slide.y = 0;
                    }
                }
                SequentialAnimation {
                    id: intro
                    PauseAnimation {
                        duration: win.moving ? Math.min(card.index, 8) * 36 : 0
                    }
                    ParallelAnimation {
                        NumberAnimation {
                            target: card
                            property: "opacity"
                            to: 1
                            duration: win.pageMs
                            easing.type: Easing.OutCubic
                        }
                        NumberAnimation {
                            target: slide
                            property: "y"
                            to: 0
                            duration: win.pageMs
                            easing.type: Easing.OutCubic
                        }
                    }
                }
                TapHandler {
                    acceptedButtons: Qt.RightButton
                    enabled: !!card.song
                    onTapped: (eventPoint) => win.showSongMenu(card.song, eventPoint.scenePosition.x, eventPoint.scenePosition.y)
                }
                Item {
                    id: coverBox
                    width: parent.width
                    height: width
                    clip: true
                    scale: card.hot && win.moving ? 1.012 : 1
                    Behavior on scale {
                        NumberAnimation {
                            duration: win.shortMs
                            easing.type: Easing.OutCubic
                        }
                    }
                    Art {
                        id: cover
                        anchors.top: parent.top
                        anchors.left: parent.left
                        width: parent.width
                        height: parent.width
                        url: card.song?.cover || ""
                        pattern: card.index
                    }
                    Rectangle {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        width: parent.width
                        height: parent.width
                        radius: Theme.rCard
                        color: Theme.clear
                        border.width: card.hot ? 1 : 0
                        border.color: Theme.edgeStrong
                    }
                    Act {
                        id: playAct
                        primary: true
                        circle: true
                        glyph: card.album ? "arrow-right" : "play"
                        size: 18
                        implicitWidth: 44
                        implicitHeight: 44
                        anchors.right: parent.right
                        anchors.rightMargin: Theme.s3
                        y: card.hot || activeFocus ? coverBox.height - height - Theme.s3 : coverBox.height - Theme.s2
                        opacity: card.hot || activeFocus ? 1 : 0
                        scale: card.hot || activeFocus ? 1 : 0.7
                        hint: card.album ? "Open " + card.modelData.name : "Play " + (card.song?.title || "")
                        onClicked: card.open()
                        Behavior on opacity {
                            NumberAnimation {
                                duration: win.shortMs
                                easing.type: Easing.OutCubic
                            }
                        }
                        Behavior on y {
                            NumberAnimation {
                                duration: win.shortMs
                                easing.type: Easing.OutCubic
                            }
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: card.open()
                    }
                    HoverHandler {
                        id: hover
                        cursorShape: Qt.PointingHandCursor
                    }
                }
                Column {
                    width: parent.width
                    y: coverBox.height + Theme.s2
                    spacing: 1
                    Item {
                        width: parent.width
                        height: titleInk.implicitHeight + 1 + artistInk.implicitHeight
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: card.open()
                        }
                        Column {
                            spacing: 1
                            Ink {
                                id: titleInk
                                width: card.width
                                text: card.album ? card.modelData.name : card.song?.title || ""
                                font.pixelSize: Theme.cardPx
                                font.bold: true
                            }
                            Ink {
                                id: artistInk
                                width: card.width
                                color: Theme.muted
                                font.pixelSize: Theme.bodyPx
                                text: card.album ? (card.modelData.all?.length > 1 ? card.modelData.all.length + " tracks" : "Album") : card.song?.artist || ""
                            }
                        }
                    }
                    TrackActions {
                        id: actions
                        song: card.song
                        revealed: card.hot
                        width: parent.width
                    }
                }
            }
        }
        Rectangle {
            id: fadeMask
            anchors.fill: parent
            visible: false
            layer.enabled: true
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop {
                    position: 0
                    color: strip.atXBeginning ? "#ffffff" : "transparent"
                }
                GradientStop {
                    position: 0.055
                    color: "#ffffff"
                }
                GradientStop {
                    position: 0.945
                    color: "#ffffff"
                }
                GradientStop {
                    position: 1
                    color: strip.atXEnd ? "#ffffff" : "transparent"
                }
            }
        }
    }
}
