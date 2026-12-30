import QtQuick
import QtQuick.Controls
import QtQuick.Effects

FocusScope {
    id: card
    required property string title
    required property string subtitle
    required property string cover
    property string detail
    property var song
    property var songs: []
    property bool stacked: false
    property bool likes: false
    property bool playlist: false
    property bool pinned: false
    // Cover chosen for a playlist. See CollectionArt.
    property string own
    property bool artist: false
    property bool keyControl: true
    property alias art: art
    property Component tools: null
    readonly property bool hot: hover.hovered || activeFocus
    // Light, play button and tools are only built while the card is hot or still fading.
    property real glow: hot ? 1 : 0
    Behavior on glow { NumberAnimation { duration: win.shortMs } }
    readonly property real round: artist ? width / 2 : Theme.rCard
    signal opened()
    signal play()
    implicitHeight: width + (stacked ? Theme.s6 : Theme.s2) + (detail ? 80 : 60)
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: title + ", " + subtitle
    Accessible.onPressAction: opened()
    Keys.onReturnPressed: opened()
    Keys.onEnterPressed: opened()
    Keys.onSpacePressed: play()
    Keys.onPressed: event => {
        if (song && (event.key === Qt.Key_Menu || (event.key === Qt.Key_F10 && event.modifiers & Qt.ShiftModifier))) {
            const p = mapToItem(Overlay.overlay, Theme.s4, height / 2)
            win.showSongMenu(song, p.x, p.y)
            event.accepted = true
        }
    }
    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
    TapHandler { onTapped: card.opened() }
    TapHandler {
        enabled: !!card.song
        acceptedButtons: Qt.RightButton
        onTapped: point => win.showSongMenu(card.song, point.scenePosition.x, point.scenePosition.y)
    }
    Item {
        id: coverBox
        width: parent.width
        height: width
        y: (card.stacked ? Theme.s6 : Theme.s2) - (card.hot && win.moving ? Theme.s1 : 0)
        Behavior on y { enabled: win.moving; NumberAnimation { duration: win.moving ? Theme.transitionMs : 0; easing.type: Easing.OutCubic } }
        Loader {
            anchors.fill: parent
            active: card.hot || card.glow > 0
            opacity: card.glow
            sourceComponent: Item {
                RectangularShadow {
                    anchors.fill: parent
                    radius: card.round
                    blur: Theme.cardBlur
                    color: Theme.aura
                }
                // Dots light up around the sleeve near the pointer, never on it.
                HoverLight {
                    anchors.fill: parent
                    anchors.margins: -Theme.s4
                    corner: card.round + Theme.s4
                    strength: 0.85
                    reach: Theme.s16 * 2 * Screen.devicePixelRatio
                    visible: opacity > 0.01
                    opacity: hover.hovered || !card.activeFocus ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: win.shortMs } }
                    pointer: Qt.vector2d((hover.point.position.x + Theme.s4) / Math.max(1, width), (hover.point.position.y - coverBox.y + Theme.s4) / Math.max(1, height))
                }
            }
        }
        // Two sleeves fan out behind an album.
        Repeater {
            model: card.stacked ? 2 : 0
            Rectangle {
                required property int index
                readonly property real side: index ? 1 : -1
                width: parent.width - Theme.s6
                height: width
                x: Theme.s3 + side * 3
                radius: Theme.rCard
                antialiasing: true
                color: index ? Theme.selectedSolid : Theme.stackLow
                transformOrigin: Item.Bottom
                rotation: side * (card.hot ? 4.6 : 2.6)
                y: (index ? -Theme.s2 : -Theme.s3) - (card.hot ? Theme.s1 : 0)
                Behavior on rotation { enabled: win.moving; SpringAnimation { spring: Theme.spring; damping: Theme.damping; epsilon: 0.01 } }
            }
        }
        Art {
            id: art
            anchors.fill: parent
            visible: !card.likes && !card.playlist
            url: visible ? card.cover : ""
            rounding: card.round
        }
        Loader {
            anchors.fill: parent
            active: card.likes || card.playlist
            sourceComponent: CollectionArt { likes: card.likes; songs: card.songs; cover: card.own }
        }
        Rectangle {
            visible: card.pinned
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Theme.s2
            width: Theme.target
            height: width
            radius: width / 2
            color: Theme.overlay
            Accessible.ignored: true
            Image { anchors.centerIn: parent; width: 15; height: 15; sourceSize: Qt.size(30, 30); source: "qrc:/icons/pin-on.svg" }
        }
        Rectangle {
            anchors.fill: parent
            radius: card.round
            color: Theme.clear
            border.width: card.activeFocus ? 2 : 0
            border.color: Theme.mint
        }
        Loader {
            anchors.fill: parent
            active: (card.hot || card.glow > 0) && !card.artist && (!card.playlist && !card.likes || card.songs.length > 0)
            opacity: card.glow
            sourceComponent: Item {
                Act {
                    property bool up: false
                    Component.onCompleted: up = true
                    primary: true
                    circle: true
                    implicitHeight: 44
                    implicitWidth: height
                    glyph: "play"
                    hint: "Play " + card.title
                    anchors.right: parent.right
                    anchors.rightMargin: Theme.s3
                    y: parent.height - height - Theme.s3 + (card.hot && up || !win.moving ? 0 : Theme.s4)
                    onClicked: card.play()
                    Behavior on y { enabled: win.moving; NumberAnimation { duration: win.moving ? Theme.transitionMs : 0; easing.type: Easing.OutCubic } }
                }
            }
        }
    }
    Column {
        width: parent.width
        anchors.top: coverBox.bottom
        anchors.topMargin: Theme.s3
        spacing: 2
        Ink { width: parent.width; text: card.title; font.bold: true; font.pixelSize: Theme.cardPx }
        Ink { width: parent.width; text: card.subtitle; color: Theme.muted }
        Ink { width: parent.width; visible: !!text; text: card.detail; color: Theme.muted; numeric: true; font.pixelSize: Theme.smallPx }
    }
    Loader {
        x: Theme.s2
        y: coverBox.y + Theme.s2
        active: !!card.tools && card.hot
        sourceComponent: Rectangle {
            width: tools.implicitWidth
            height: Theme.control
            color: Theme.overlay
            radius: Theme.rButton
            Loader { id: tools; sourceComponent: card.tools }
        }
    }
}
