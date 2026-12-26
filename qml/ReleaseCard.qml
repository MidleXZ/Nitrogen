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
    property bool artist: false
    property bool keyControl: true
    property alias art: art
    property alias tools: tools.data
    property bool hasTools: false
    readonly property bool hot: hover.hovered || activeFocus
    readonly property real round: artist ? width / 2 : Theme.rCard
    signal opened()
    signal play()
    implicitHeight: width + (stacked ? Theme.s4 : Theme.s2) + (detail ? 80 : 60)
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
        y: (card.stacked ? Theme.s4 : Theme.s2) - (card.hot && win.moving ? Theme.s1 : 0)
        Behavior on y { enabled: win.moving; NumberAnimation { duration: win.moving ? Theme.transitionMs : 0; easing.type: Easing.OutCubic } }
        RectangularShadow {
            anchors.fill: parent
            radius: card.round
            blur: Theme.cardBlur
            color: Theme.aura
            opacity: card.hot ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: win.shortMs } }
        }
        Repeater {
            model: card.stacked ? 2 : 0
            Rectangle {
                required property int index
                x: (2 - index) * Theme.s2
                y: -(2 - index) * Theme.s1
                width: parent.width - 2 * x
                height: parent.height / 2
                radius: Theme.rCard
                color: index ? Theme.selectedSolid : Theme.raisedSolid
                border.color: Theme.edge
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
            sourceComponent: CollectionArt { likes: card.likes; songs: card.songs }
        }
        Rectangle {
            anchors.fill: parent
            radius: card.round
            color: Theme.clear
            border.width: card.activeFocus ? 2 : 0
            border.color: Theme.mint
        }
        Act {
            id: play
            visible: opacity > 0
            opacity: card.hot && !card.artist && (!card.playlist && !card.likes || card.songs.length > 0) ? 1 : 0
            primary: true
            circle: true
            implicitHeight: 44
            implicitWidth: height
            glyph: "play"
            hint: "Play " + card.title
            anchors.right: parent.right
            anchors.rightMargin: Theme.s3
            y: parent.height - height - Theme.s3 + (card.hot || !win.moving ? 0 : Theme.s4)
            onClicked: card.play()
            Behavior on y { enabled: win.moving; NumberAnimation { duration: win.moving ? Theme.transitionMs : 0; easing.type: Easing.OutCubic } }
            Behavior on opacity { NumberAnimation { duration: win.shortMs } }
        }
    }
    Matrix {
        visible: card.hot
        anchors.top: coverBox.bottom
        width: parent.width
        height: Theme.s2
        mode: 3
        pointer: Qt.vector2d(hover.point.position.x / width, 0.5)
    }
    Column {
        width: parent.width
        anchors.top: coverBox.bottom
        anchors.topMargin: Theme.s2
        spacing: 1
        Ink { width: parent.width; text: card.title; font.bold: true; font.pixelSize: Theme.cardPx }
        Ink { width: parent.width; text: card.subtitle; color: Theme.muted }
        Ink { width: parent.width; visible: !!text; text: card.detail; color: Theme.muted; numeric: true; font.pixelSize: Theme.smallPx }
    }
    Rectangle {
        visible: card.hasTools && card.hot
        x: Theme.s2
        y: coverBox.y + Theme.s2
        width: tools.implicitWidth
        height: Theme.control
        color: Theme.overlay
        radius: Theme.rButton
        Row { id: tools }
    }
}
