import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Effects

Item {
    id: home
    property alias view: scroll
    readonly property real genreOffset: genres.y - Theme.s6
    readonly property real shelfOffset: picks.y - Theme.s6
    readonly property var hero: win.recommendations.find(s => s.cover && s.title.length < 24) || win.recommendations.find(s => !!s.cover) || win.recommendations[0] || null
    readonly property var others: {
        const covers = new Set([hero?.cover])
        const first = [], later = []
        for (const song of win.recommendations) {
            if (song.id === hero?.id) continue
            if (covers.has(song.cover)) later.push(song)
            else { covers.add(song.cover); first.push(song) }
        }
        return first.concat(later)
    }
    property date now: new Date()
    readonly property var blocks: [greeting, spotlight, jump, picks, albs, likedStrip, genres, gemsCol, history]
    function settleBlocks() {
        enter.stop();
        for (const block of blocks)
            if (block)
                block.opacity = 1;
    }
    Connections {
        target: win
        function onMovingChanged() { if (!win.moving) home.settleBlocks(); }
    }
    Component.onCompleted: {
        if (!win.moving)
            return;
        for (const block of blocks)
            if (block)
                block.opacity = 0;
        enter.start();
    }
    ParallelAnimation {
        id: enter
        SequentialAnimation { PauseAnimation { duration: 0 } NumberAnimation { target: greeting; property: "opacity"; from: 0; to: 1; duration: Theme.transitionMs; easing.type: Easing.OutCubic } }
        SequentialAnimation { PauseAnimation { duration: Theme.staggerMs * 1 } NumberAnimation { target: spotlight; property: "opacity"; from: 0; to: 1; duration: Theme.transitionMs; easing.type: Easing.OutCubic } }
        SequentialAnimation { PauseAnimation { duration: Theme.staggerMs * 2 } NumberAnimation { target: jump; property: "opacity"; from: 0; to: 1; duration: Theme.transitionMs; easing.type: Easing.OutCubic } }
        SequentialAnimation { PauseAnimation { duration: Theme.staggerMs * 3 } NumberAnimation { target: picks; property: "opacity"; from: 0; to: 1; duration: Theme.transitionMs; easing.type: Easing.OutCubic } }
        SequentialAnimation { PauseAnimation { duration: Theme.staggerMs * 4 } NumberAnimation { target: albs; property: "opacity"; from: 0; to: 1; duration: Theme.transitionMs; easing.type: Easing.OutCubic } }
        SequentialAnimation { PauseAnimation { duration: Theme.staggerMs * 5 } NumberAnimation { target: likedStrip; property: "opacity"; from: 0; to: 1; duration: Theme.transitionMs; easing.type: Easing.OutCubic } }
        SequentialAnimation { PauseAnimation { duration: Theme.staggerMs * 6 } NumberAnimation { target: genres; property: "opacity"; from: 0; to: 1; duration: Theme.transitionMs; easing.type: Easing.OutCubic } }
        SequentialAnimation { PauseAnimation { duration: Theme.staggerMs * 7 } NumberAnimation { target: gemsCol; property: "opacity"; from: 0; to: 1; duration: Theme.transitionMs; easing.type: Easing.OutCubic } }
        SequentialAnimation { PauseAnimation { duration: Theme.staggerMs * 8 } NumberAnimation { target: history; property: "opacity"; from: 0; to: 1; duration: Theme.transitionMs; easing.type: Easing.OutCubic } }
    }
    Timer { interval: 60000; running: home.visible; repeat: true; onTriggered: home.now = new Date() }
    ScrollPage {
        id: scroll
        anchors.fill: parent
        contentHeight: stack.height + Theme.s16
        Column {
            id: stack
            width: scroll.width - Theme.s3
            spacing: Theme.s6
            Ink {
                id: greeting
                height: Theme.titleLine
                font.pixelSize: Theme.titlePx
                font.bold: true
                text: {
                    const h = home.now.getHours()
                    return h < 5 ? "Good night" : h < 12 ? "Good morning" : h < 18 ? "Good afternoon" : "Good evening"
                }
            }
            Item {
                id: spotlight
                width: parent.width
                height: Math.round(Math.min(320, Math.max(212, win.height * 0.29)))
                visible: !!home.hero || win.feed.busy
                Matrix {
                    anchors.right: parent.right
                    width: parent.width * (parent.width < 1200 ? 0.28 : 0.47)
                    height: parent.height + Theme.s8
                    y: -Theme.s4
                    visible: !!home.hero && scroll.contentY < spotlight.y + spotlight.height
                    opacity: 1
                }
                Art {
                    id: sleeve
                    width: parent.height
                    height: width
                    visible: !!home.hero
                    url: home.hero?.cover || ""
                }
                Column {
                    visible: !!home.hero
                    x: sleeve.width + (stack.width > 1200 ? Theme.s12 : Theme.s8)
                    width: Math.min(760, parent.width - x - Math.max(120, parent.width * (parent.width < 1200 ? 0.25 : 0.34)))
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.s2
                    Ink {
                        color: Theme.mint
                        text: "Picked for you"
                        font.bold: true
                    }
                    Ink {
                        width: parent.width
                        text: home.hero?.title || ""
                        font.pixelSize: Theme.heroPx
                        font.bold: true
                        font.letterSpacing: -1
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        lineHeightMode: Text.FixedHeight
                        lineHeight: Theme.displayLine
                    }
                    Ink {
                        width: parent.width
                        text: [home.hero?.artist, home.hero?.album].filter(Boolean).join("  ·  ")
                        font.pixelSize: Theme.cardPx
                        color: Theme.muted
                    }
                    Item { height: spotlight.height > 230 ? Theme.s2 : 0; width: 1 }
                    Row {
                        spacing: Theme.s2
                        Act {
                            primary: true
                            pill: true
                            glyph: "play"
                            text: "Play"
                            width: 112
                            height: 44
                            onClicked: win.send("play", home.hero)
                        }
                        Act {
                            outlined: true
                            pill: true
                            text: "Alb"
                            glyph: chosen ? "check" : "disc-3"
                            chosen: win.albed(home.hero)
                            height: 44
                            onClicked: win.toggleAlb(home.hero, this)
                        }
                        Act {
                            pill: true
                            height: 44
                            glyph: "list-end"
                            text: "Add to queue"
                            onClicked: win.enqueue(home.hero)
                        }
                    }
                }
                Row {
                    visible: !home.hero
                    spacing: Theme.s8
                    Skeleton { width: spotlight.height; height: width; radius: Theme.rCard }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.s4
                        Skeleton { width: 310; height: Theme.s8 }
                        Skeleton { width: 200; height: Theme.s4 }
                    }
                }
            }
            StateMessage {
                width: parent.width
                visible: !home.hero && !win.feed.busy
                message: win.feed.failed ? "Recommendations couldn’t load. Check your connection." : "Find some music to start shaping your picks."
                action: win.feed.failed ? "Retry" : "Find songs"
                glyph: win.feed.failed ? "refresh-cw" : "search"
                onTriggered: win.feed.failed ? win.send("discover") : win.focusSearch()
            }
            Column {
                id: jump
                width: parent.width
                visible: win.library.recent.length > 0
                spacing: Theme.s3
                SectionTitle { text: "Jump back in" }
                Row {
                    spacing: Theme.s3
                    readonly property int cols: Math.max(2, Math.floor(jump.width / 260))
                    Repeater {
                        model: win.library.recent.slice(0, parent.cols)
                        AbstractButton {
                            id: quick
                            required property var modelData
                            width: (jump.width + Theme.s3) / parent.cols - Theme.s3
                            height: Theme.s16
                            hoverEnabled: true
                            property bool keyControl: true
                            Accessible.name: modelData.title + ", " + modelData.artist
                            onClicked: win.send("play", modelData)
                            background: Rectangle {
                                id: quickBg
                                radius: Theme.rButton
                                color: quick.down ? Theme.pressed : quick.hovered ? Theme.hover : Theme.inset
                                border.width: quick.visualFocus ? 2 : 0
                                border.color: Theme.mint
                                HoverHandler { id: quickHover; cursorShape: Qt.PointingHandCursor }
                                HoverLight {
                                    anchors.fill: parent
                                    visible: opacity > 0.01
                                    corner: Theme.rButton
                                    strength: 0.36
                                    opacity: quick.hovered ? 1 : 0
                                    pointer: Qt.vector2d(quickHover.point.position.x / Math.max(1, quickBg.width), quickHover.point.position.y / Math.max(1, quickBg.height))
                                    Behavior on opacity { NumberAnimation { duration: win.shortMs } }
                                }
                            }
                            Art { x: Theme.s1; y: x; width: 56; height: width; rounding: Theme.rSmall; url: quick.modelData.cover || "" }
                            Column {
                                x: Theme.s16 + Theme.s2
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - x - Theme.s4
                                Ink { width: parent.width; text: quick.modelData.title; font.bold: true }
                                Ink { width: parent.width; text: quick.modelData.artist; color: Theme.muted; font.pixelSize: Theme.smallPx }
                            }
                            TapHandler { acceptedButtons: Qt.RightButton; onTapped: point => win.showSongMenu(quick.modelData, point.scenePosition.x, point.scenePosition.y) }
                        }
                    }
                }
            }
            Shelf { id: picks; title: "Songs you may like"; items: home.others; loading: win.feed.busy && !!home.hero }
            Shelf { id: albs; title: "Your Alb's"; items: win.library.albums; albums: true }
            Rectangle {
                id: likedStrip
                width: parent.width
                height: 104
                radius: Theme.rCard
                color: Theme.inset
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: Theme.s3
                    spacing: Theme.s4
                    CollectionArt { likes: true; Layout.preferredWidth: 80; Layout.preferredHeight: 80; rounding: Theme.rSmall }
                    Column {
                        Layout.fillWidth: true
                        SectionTitle { text: "Liked Songs" }
                        Ink { numeric: true; text: win.library.likes.length ? win.library.likes.length + (win.library.likes.length === 1 ? " track" : " tracks") : "Tap a heart to keep a song here."; color: Theme.muted }
                    }
                    Act { visible: win.library.likes.length > 0; text: "Play all"; glyph: "play"; pill: true; outlined: true; onClicked: win.send("queue", win.library.likes) }
                    Act { glyph: "arrow-right"; hint: "Open Liked Songs"; onClicked: win.go("Liked Songs") }
                }
            }
            Column {
                id: genres
                width: parent.width
                spacing: Theme.s3
                SectionTitle { text: "Music genres" }
                Flow {
                    id: prints
                    width: parent.width
                    spacing: Theme.s3
                    readonly property int cols: width > 1650 ? 9 : width > 1050 ? 6 : 4
                    readonly property real unit: (width + spacing) / cols
                    Repeater {
                        model: win.genres
                        AbstractButton {
                            id: genre
                            required property int index
                            required property var modelData
                            property bool keyControl: true
                            width: prints.unit * ((prints.cols === 4 ? index === 0 : index % 5 === 0) ? 2 : 1) - prints.spacing
                            height: 108
                            hoverEnabled: true
                            Accessible.name: modelData[0]
                            onClicked: win.artistPage(modelData.slice(1).join("|"), modelData[0])
                            background: Item {
                                layer.enabled: true
                                layer.effect: MultiEffect { maskEnabled: true; maskSource: cutout; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
                                Rectangle { id: cutout; anchors.fill: parent; visible: false; layer.enabled: true; radius: Theme.rCard }
                                Field {
                                    anchors.fill: parent
                                    kind: genre.index
                                    tint: Theme.blueJade[genre.index][1]
                                    animated: genre.hovered && win.moving && prefs.animateBackground
                                }
                                Rectangle {
                                    anchors.fill: parent
                                    gradient: Gradient {
                                        orientation: Gradient.Horizontal
                                        GradientStop { position: 0; color: Theme.night }
                                        GradientStop { position: 1; color: Theme.clear }
                                    }
                                }
                            }
                            Rectangle { anchors.fill: parent; radius: Theme.rCard; color: genre.down ? Theme.pressed : Theme.clear; border.width: genre.visualFocus ? 2 : 0; border.color: Theme.mint }
                            Ink { x: Theme.s4; anchors.verticalCenter: parent.verticalCenter; text: genre.modelData[0]; font.pixelSize: Theme.sectionPx; font.bold: true }
                        }
                    }
                }
            }
            Column {
                id: gemsCol
                width: parent.width
                spacing: Theme.s3
                SectionTitle { text: "Hidden Gems" }
                StateMessage {
                    width: parent.width
                    visible: !win.gems.length && !win.feed.busy
                    message: win.feed.failed ? "Couldn’t load related artists." : "No smaller related artists found yet."
                    action: "Try again"
                    glyph: "refresh-cw"
                    onTriggered: win.send("discover")
                }
                Skeleton { width: parent.width; height: 120; visible: win.feed.busy && !win.gems.length }
                Grid {
                    id: gemGrid
                    columns: Math.max(2, Math.floor(width / 420))
                    width: parent.width
                    spacing: Theme.s4
                    Repeater {
                        model: win.gems.filter((s, i, list) => !!s.why && s.id !== home.hero?.id && list.findIndex(other => other.cover === s.cover) === i).slice(0, gemGrid.columns * 2)
                        RowLayout {
                            id: gem
                            required property var modelData
                            width: (gemGrid.width + Theme.s4) / gemGrid.columns - Theme.s4
                            height: 144
                            spacing: Theme.s4
                            Art { Layout.preferredWidth: 136; Layout.preferredHeight: 136; url: gem.modelData.cover || "" }
                            Column {
                                Layout.fillWidth: true
                                spacing: Theme.s1
                                Ink { width: parent.width; text: gem.modelData.title; font.bold: true; font.pixelSize: Theme.cardPx }
                                Ink { width: parent.width; text: gem.modelData.artist; color: Theme.muted }
                                Ink { width: parent.width; text: gem.modelData.why; color: Theme.mint; font.pixelSize: Theme.smallPx; wrapMode: Text.Wrap; maximumLineCount: 2 }
                                Row {
                                    Act { glyph: "play"; hint: "Play " + gem.modelData.title; onClicked: win.send("play", gem.modelData) }
                                    TrackActions { song: gem.modelData }
                                }
                            }
                        }
                    }
                }
            }
            Column {
                id: history
                visible: win.library.recent.length > 0
                width: parent.width
                spacing: Theme.s1
                SectionTitle { text: "Recently played" }
                Repeater {
                    model: win.library.recent.slice(0, 12)
                    SongRow {
                        required property var modelData
                        required property int index
                        song: modelData
                        position: index
                        width: history.width
                        dense: true
                    }
                }
            }
        }
    }
}
