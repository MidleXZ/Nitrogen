import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts

// Home: greeting, hero recommendation, recent quick tiles, shelves, genre bento grid and editorial gems.
Item {
    id: homeRoot
    property alias view: scroll
    Flickable {
    id: scroll
    anchors.fill: parent
    clip: true
    layer.enabled: contentHeight > height + 1
    layer.effect: MultiEffect {
        maskEnabled: true
        maskSource: homeMask
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1
    }
    contentWidth: width
    contentHeight: stack.height + Theme.s8
    boundsBehavior: Flickable.StopAtBounds
    ScrollBar.vertical: VBar {}
    property var hero: win.recommendations[0] || null
    property string greeting: {
        const h = new Date().getHours();
        return h < 5 ? "Good night" : h < 12 ? "Good morning" : h < 18 ? "Good afternoon" : "Good evening";
    }
    property var recentTiles: {
        const cols = scroll.width >= 1020 ? 4 : scroll.width >= 760 ? 3 : 2;
        return (win.library.recent || []).slice(0, cols * 2);
    }
    property int recentCols: scroll.width >= 1020 ? 4 : scroll.width >= 760 ? 3 : 2
    property date now: new Date()
    Timer {
        interval: 60000
        repeat: true
        running: true
        onTriggered: scroll.now = new Date()
    }
    Column {
        id: stack
        width: scroll.width - Theme.s3
        spacing: Theme.s6
        // Greeting
        Item {
            width: parent.width
            height: greetCol.height
            Column {
                id: greetCol
                spacing: Theme.s1
                Ink {
                    text: scroll.greeting
                    font.pixelSize: Theme.titlePx
                    font.bold: true
                }
                Ink {
                    text: win.recommendations.length || win.library.recent.length ? "Fresh picks built from what you listen to." : "Search for a song to start listening."
                    color: Theme.muted
                    font.pixelSize: Theme.bodyPx
                }
            }
        }
        // Hero recommendation
        Card {
            id: heroCard
            width: parent.width
            height: 284
            radius: Theme.rPanel
            visible: !!scroll.hero || win.feed.busy
            Item {
                anchors.fill: parent
                anchors.margins: Theme.s4
                visible: !!scroll.hero
                Item {
                    id: heroArtBox
                    width: 252
                    height: 252
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    Art {
                        id: heroArt
                        anchors.fill: parent
                        rounding: Theme.rCard
                        url: scroll.hero?.cover || ""
                        pattern: 1
                    }
                    Rectangle {
                        anchors.fill: parent
                        radius: Theme.rCard
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop {
                                position: 0.45
                                color: "transparent"
                            }
                            GradientStop {
                                position: 1
                                color: Qt.rgba(Theme.raisedSolid.r, Theme.raisedSolid.g, Theme.raisedSolid.b, 0.92)
                            }
                        }
                    }
                    Item {
                        id: ditherZone
                        x: parent.width * 0.58
                        width: parent.width * 0.42
                        height: parent.height
                        layer.enabled: true
                        layer.effect: MultiEffect {
                            maskEnabled: true
                            maskSource: ditherMask
                            maskThresholdMin: 0.5
                            maskSpreadAtMin: 1
                        }
                        Rectangle {
                            id: ditherMask
                            anchors.fill: parent
                            visible: false
                            layer.enabled: true
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop {
                                    position: 0
                                    color: "transparent"
                                }
                                GradientStop {
                                    position: 0.55
                                    color: "#ffffff"
                                }
                                GradientStop {
                                    position: 1
                                    color: "transparent"
                                }
                            }
                        }
                        Field {
                            anchors.fill: parent
                            kind: 5
                            animated: win.moving
                            tint: Theme.spectrum(0.8)
                        }
                    }
                }
                Column {
                    id: heroCol
                    anchors.left: heroArtBox.right
                    anchors.leftMargin: Theme.s8
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.s2
                    Row {
                        spacing: Theme.s2
                        Rectangle {
                            width: 8
                            height: 8
                            radius: 4
                            color: Theme.mint
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Ink {
                            text: "TOP PICK FOR YOU"
                            color: Theme.mint
                            font.pixelSize: Theme.smallPx
                            font.bold: true
                            font.letterSpacing: 1.2
                        }
                    }
                    Ink {
                        width: parent.width
                        text: scroll.hero?.title || ""
                        font.pixelSize: Theme.titlePx
                        font.bold: true
                    }
                    Ink {
                        width: parent.width
                        text: {
                            if (!scroll.hero)
                                return "";
                            const bits = [scroll.hero.artist];
                            if (scroll.hero.album)
                                bits.push(scroll.hero.album);
                            return bits.join("  ·  ");
                        }
                        color: Theme.muted
                        font.pixelSize: Theme.cardPx
                    }
                    Ink {
                        visible: !!scroll.hero?.why
                        width: parent.width
                        text: scroll.hero?.why || ""
                        color: Theme.muted
                        font.pixelSize: Theme.bodyPx
                    }
                    Item {
                        width: 1
                        height: Theme.s1
                    }
                    Row {
                        spacing: Theme.s3
                        Act {
                            text: "Play"
                            glyph: "play"
                            primary: true
                            implicitHeight: 44
                            onClicked: if (scroll.hero)
                                win.send("play", scroll.hero)
                        }
                        Act {
                            text: win.albed(scroll.hero) ? "In Alb's" : "Alb"
                            glyph: win.albed(scroll.hero) ? "check" : "disc-3"
                            outlined: true
                            chosen: win.albed(scroll.hero)
                            implicitHeight: 44
                            enabled: !!scroll.hero
                            onClicked: {
                                if (!scroll.hero)
                                    return;
                                const adding = !win.albed(scroll.hero);
                                win.send("alb", scroll.hero);
                                if (adding)
                                    win.toast("Added to your Alb's", "alb", scroll.hero);
                                else
                                    win.toast("Removed from your Alb's", "alb", scroll.hero);
                            }
                        }
                        Act {
                            text: "Add to queue"
                            glyph: "list-end"
                            outlined: true
                            implicitHeight: 44
                            enabled: !!scroll.hero
                            onClicked: win.enqueue(scroll.hero)
                        }
                    }
                }
            }
            Row {
                anchors.centerIn: parent
                spacing: Theme.s4
                visible: !scroll.hero && win.feed.busy
                Skeleton {
                    width: 252
                    height: 252
                    radius: Theme.rCard
                }
                Column {
                    spacing: Theme.s3
                    anchors.verticalCenter: parent.verticalCenter
                    Skeleton {
                        width: 120
                        height: 12
                        radius: 6
                    }
                    Skeleton {
                        width: 360
                        height: 34
                        radius: 10
                    }
                    Skeleton {
                        width: 260
                        height: 18
                        radius: 8
                    }
                    Skeleton {
                        width: 180
                        height: 44
                        radius: Theme.rButton
                    }
                }
            }
        }
        // Shelves
        Shelf {
            title: "Songs you may like"
            items: win.recommendations
            loading: win.feed.busy
            failed: !!win.feed.failed
            retry: true
            message: "No new suggestions yet. Try a genre below or refresh."
        }
        Shelf {
            title: "Your Alb's"
            kind: "albums"
            items: win.library.albums
            message: "Choose Alb on a song to save it here with its album."
            symbol: "disc-3"
        }
        Shelf {
            title: "Liked Songs"
            items: win.library.likes
            symbol: "heart"
            message: "Tap the heart on a song to keep it here."
        }
        // Music genres bento grid
        Column {
            id: genresSection
            width: parent.width
            spacing: Theme.s3
            Ink {
                text: "Music genres"
                font.pixelSize: Theme.sectionPx
                font.bold: true
            }
            Item {
                id: bento
                width: parent.width
                property int cols: width >= 900 ? 4 : width >= 640 ? 3 : 2
                property real gap: Theme.s3
                property real unitH: 104
                height: (cols === 4 ? 5 : cols === 3 ? 6 : 10) * unitH + ((cols === 4 ? 5 : cols === 3 ? 6 : 10) - 1) * gap
                function slot(i, cols) {
                    const table = cols === 4 ? [
                        [0, 0, 2, 2], [2, 0, 1, 1], [3, 0, 1, 1], [2, 1, 2, 1],
                        [0, 2, 1, 1], [1, 2, 1, 1], [2, 2, 1, 1], [3, 2, 1, 1],
                        [0, 3, 1, 1], [1, 3, 1, 1], [2, 3, 1, 1], [3, 3, 1, 1],
                        [0, 4, 1, 1], [1, 4, 1, 1], [2, 4, 2, 1]
                    ] : cols === 3 ? [
                        [0, 0, 2, 2], [2, 0, 1, 1], [2, 1, 1, 1],
                        [0, 2, 1, 1], [1, 2, 1, 1], [2, 2, 1, 1],
                        [0, 3, 1, 1], [1, 3, 1, 1], [2, 3, 1, 1],
                        [0, 4, 1, 1], [1, 4, 1, 1], [2, 4, 1, 1],
                        [0, 5, 1, 1], [1, 5, 1, 1], [2, 5, 1, 1]
                    ] : (() => {
                        const rows = [];
                        for (let r = 0; r < 10; r++)
                            for (let c = 0; c < 2; c++)
                                rows.push([c, r, 1, 1]);
                        return rows;
                    })();
                    const s = table[i % table.length] || [0, 0, 1, 1];
                    const unitW = (bento.width - (bento.cols - 1) * bento.gap) / bento.cols;
                    return {
                        x: s[0] * (unitW + bento.gap),
                        y: s[1] * (bento.unitH + bento.gap),
                        w: s[2] * unitW + (s[2] - 1) * bento.gap,
                        h: s[3] * bento.unitH + (s[3] - 1) * bento.gap,
                        big: s[2] > 1 || s[3] > 1
                    };
                }
                Repeater {
                    model: win.genres
                    Item {
                        id: genreTile
                        required property var modelData
                        required property int index
                        property var box: bento.slot(index, bento.cols)
                        property var pair: Theme.blueJade[index % Theme.blueJade.length]
                        x: box.x
                        y: box.y
                        width: box.w
                        height: box.h
                        opacity: 0
                        transform: Translate {
                            id: genreSlide
                            y: 14
                        }
                        Component.onCompleted: {
                            if (win.moving)
                                genreIntro.restart();
                            else {
                                genreTile.opacity = 1;
                                genreSlide.y = 0;
                            }
                        }
                        SequentialAnimation {
                            id: genreIntro
                            PauseAnimation {
                                duration: win.moving ? Math.min(genreTile.index, 8) * 28 : 0
                            }
                            ParallelAnimation {
                                NumberAnimation {
                                    target: genreTile
                                    property: "opacity"
                                    to: 1
                                    duration: win.pageMs
                                    easing.type: Easing.OutCubic
                                }
                                NumberAnimation {
                                    target: genreSlide
                                    property: "y"
                                    to: 0
                                    duration: win.pageMs
                                    easing.type: Easing.OutCubic
                                }
                            }
                        }
                        Rectangle {
                            id: genreShape
                            anchors.fill: parent
                            radius: Theme.rCard
                            visible: false
                            layer.enabled: true
                        }
                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: -6
                            radius: Theme.rCard
                            color: Theme.shadowSoft
                            visible: genreHover.hovered
                            opacity: 0.8
                        }
                        Item {
                            anchors.fill: parent
                            layer.enabled: true
                            layer.effect: MultiEffect {
                                maskEnabled: true
                                maskSource: genreShape
                                maskThresholdMin: 0.5
                                maskSpreadAtMin: 1
                            }
                            Field {
                                anchors.fill: parent
                                kind: 5 + (index * 7) % 10
                                animated: false
                                tint: genreTile.pair[1]
                                strength: 0.85
                            }
                            Rectangle {
                                anchors.fill: parent
                                gradient: Gradient {
                                    GradientStop {
                                        position: 0
                                        color: Qt.rgba(genreTile.pair[0].r, genreTile.pair[0].g, genreTile.pair[0].b, 0.15)
                                    }
                                    GradientStop {
                                        position: 1
                                        color: Qt.rgba(Theme.night.r, Theme.night.g, Theme.night.b, 0.86)
                                    }
                                }
                            }
                        }
                        Rectangle {
                            anchors.fill: parent
                            radius: Theme.rCard
                            color: Theme.clear
                            border.width: genreHover.hovered || genreTap.activeFocus ? 2 : 0
                            border.color: Theme.mint
                        }
                        // Own dot-pattern badge
                        Item {
                            visible: genreTile.box.big
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: Theme.s3
                            width: 92
                            height: 92
                            layer.enabled: true
                            layer.effect: MultiEffect {
                                maskEnabled: true
                                maskSource: badgeMask
                                maskThresholdMin: 0.5
                                maskSpreadAtMin: 1
                            }
                            Rectangle {
                                id: badgeMask
                                anchors.fill: parent
                                radius: Theme.rPill
                                visible: false
                                layer.enabled: true
                            }
                            Field {
                                anchors.fill: parent
                                kind: 5 + (index * 3) % 10
                                animated: false
                                tint: Theme.spectrum(0.15 + (index % 5) * 0.18)
                                strength: 1.0
                            }
                        }
                        Ink {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.leftMargin: Theme.s4
                            anchors.rightMargin: Theme.s4
                            anchors.bottomMargin: Theme.s3
                            text: genreTile.modelData[0]
                            font.pixelSize: genreTile.box.big ? Theme.sectionPx + 2 : Theme.cardPx
                            font.bold: true
                        }
                        HoverHandler {
                            id: genreHover
                            cursorShape: Qt.PointingHandCursor
                        }
                        Act {
                            id: genreTap
                            anchors.fill: parent
                            opacity: 0
                            hint: ""
                            Accessible.name: "Open " + genreTile.modelData[0]
                            onClicked: win.artistPage(genreTile.modelData.slice(1).join("|"), genreTile.modelData[0])
                        }
                    }
                }
            }
        }
        // Hidden Gems editorial cards
        Column {
            id: gemsSection
            width: parent.width
            spacing: Theme.s3
            RowLayout {
                width: parent.width
                spacing: Theme.s2
                Ink {
                    text: "Hidden Gems"
                    font.pixelSize: Theme.sectionPx
                    font.bold: true
                    Layout.fillWidth: true
                }
                Act {
                    glyph: "refresh-cw"
                    visible: !!win.feed.failed || !win.gems.length
                    hint: "Refresh recommendations"
                    onClicked: win.send("discover")
                }
            }
            Card {
                width: parent.width
                height: 64
                radius: Theme.rCard
                shadowed: false
                visible: !win.gems.length && !win.feed.busy
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: Theme.s3
                    spacing: Theme.s3
                    Image {
                        source: "qrc:/icons/sparkles.svg"
                        sourceSize: Qt.size(44, 44)
                        Layout.preferredWidth: 22
                        Layout.preferredHeight: 22
                    }
                    Ink {
                        Layout.fillWidth: true
                        text: win.feed.failed ? "Couldn't load recommendations. Check your connection and try again." : "No smaller related artists found yet. Try another song."
                        color: Theme.muted
                    }
                    Act {
                        text: win.feed.failed ? "Retry" : "Try again"
                        outlined: true
                        glyph: "refresh-cw"
                        onClicked: win.send("discover")
                    }
                }
            }
            Grid {
                id: gemGrid
                visible: win.gems.length > 0
                width: parent.width
                columns: width >= 980 ? 2 : 1
                columnSpacing: Theme.s4
                rowSpacing: Theme.s3
                Repeater {
                    model: win.gems.slice(0, 6)
                    Card {
                        id: gem
                        required property var modelData
                        required property int index
                        property bool hot: gemHover.hovered || gemPlay.activeFocus || gemActions.focusedChild !== null
                        width: (gemGrid.width - (gemGrid.columns - 1) * gemGrid.columnSpacing) / gemGrid.columns
                        height: 156
                        opacity: 0
                        transform: Translate {
                            id: gemSlide
                            y: 14
                        }
                        Component.onCompleted: {
                            if (win.moving)
                                gemIntro.restart();
                            else {
                                gem.opacity = 1;
                                gemSlide.y = 0;
                            }
                        }
                        SequentialAnimation {
                            id: gemIntro
                            PauseAnimation {
                                duration: win.moving ? Math.min(gem.index, 8) * 36 : 0
                            }
                            ParallelAnimation {
                                NumberAnimation {
                                    target: gem
                                    property: "opacity"
                                    to: 1
                                    duration: win.pageMs
                                    easing.type: Easing.OutCubic
                                }
                                NumberAnimation {
                                    target: gemSlide
                                    property: "y"
                                    to: 0
                                    duration: win.pageMs
                                    easing.type: Easing.OutCubic
                                }
                            }
                        }
                        radius: Theme.rCard
                        borderColor: gem.hot ? Theme.edgeStrong : Theme.clear
                        topColor: gem.hot ? Qt.rgba(Theme.edge.r, Theme.edge.g, Theme.edge.b, 0.14) : Theme.raisedTop
                        Row {
                            anchors.fill: parent
                            anchors.margins: Theme.s3
                            spacing: Theme.s4
                            Art {
                                width: 124
                                height: 124
                                rounding: Theme.rButton
                                anchors.verticalCenter: parent.verticalCenter
                                url: gem.modelData.cover || ""
                                pattern: gem.index
                            }
                            Column {
                                id: gemText
                                width: parent.width - 124 - Theme.s4
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: Theme.s1
                                Ink {
                                    text: "HIDDEN GEM"
                                    color: Theme.mint
                                    font.pixelSize: 11
                                    font.bold: true
                                    font.letterSpacing: 1.1
                                }
                                Ink {
                                    width: parent.width
                                    text: gem.modelData.title
                                    font.pixelSize: Theme.cardPx + 2
                                    font.bold: true
                                }
                                Ink {
                                    width: parent.width
                                    text: gem.modelData.artist
                                    color: Theme.muted
                                    font.pixelSize: Theme.bodyPx
                                }
                                Ink {
                                    width: parent.width
                                    text: gem.modelData.why || "Top track from a smaller related artist"
                                    color: Theme.muted
                                    font.pixelSize: Theme.smallPx
                                    wrapMode: Text.WordWrap
                                    maximumLineCount: 2
                                    elide: Text.ElideRight
                                }
                                Item {
                                    width: 1
                                    height: Theme.s1
                                }
                                Row {
                                    spacing: Theme.s1
                                    Act {
                                        id: gemPlay
                                        text: "Play"
                                        glyph: "play"
                                        primary: true
                                        implicitHeight: 32
                                        onClicked: win.send("play", gem.modelData)
                                    }
                                    TrackActions {
                                        id: gemActions
                                        song: gem.modelData
                                        revealed: gem.hot
                                    }
                                }
                            }
                        }
                        HoverHandler {
                            id: gemHover
                            cursorShape: Qt.PointingHandCursor
                        }
                        TapHandler {
                            acceptedButtons: Qt.RightButton
                            onTapped: (eventPoint) => win.showSongMenu(gem.modelData, eventPoint.scenePosition.x, eventPoint.scenePosition.y)
                        }
                    }
                }
            }
            Row {
                visible: win.feed.busy && !win.gems.length
                spacing: Theme.s4
                Repeater {
                    model: 2
                    Card {
                        required property int index
                        width: (gemsSection.width - Theme.s4) / 2
                        height: 156
                        radius: Theme.rCard
                        Row {
                            anchors.fill: parent
                            anchors.margins: Theme.s3
                            spacing: Theme.s4
                            Skeleton {
                                width: 124
                                height: 124
                                radius: Theme.rButton
                            }
                            Column {
                                spacing: Theme.s2
                                Skeleton {
                                    width: 90
                                    height: 11
                                    radius: 5
                                }
                                Skeleton {
                                    width: 200
                                    height: 20
                                    radius: 8
                                }
                                Skeleton {
                                    width: 140
                                    height: 14
                                    radius: 7
                                }
                                Skeleton {
                                    width: 240
                                    height: 12
                                    radius: 6
                                }
                            }
                        }
                    }
                }
            }
        }
        // Quick access: recently played
        Column {
            width: parent.width
            spacing: Theme.s3
            Ink {
                text: "Recently played"
                font.pixelSize: Theme.sectionPx
                font.bold: true
            }
            Card {
                width: parent.width
                height: 64
                radius: Theme.rCard
                shadowed: false
                visible: scroll.recentTiles.length === 0
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: Theme.s3
                    spacing: Theme.s3
                    Image {
                        source: "qrc:/icons/history.svg"
                        sourceSize: Qt.size(44, 44)
                        Layout.preferredWidth: 22
                        Layout.preferredHeight: 22
                    }
                    Ink {
                        Layout.fillWidth: true
                        text: "Songs you play show up here for quick access."
                        color: Theme.muted
                    }
                    Act {
                        text: "Search"
                        glyph: "search"
                        outlined: true
                        onClicked: win.focusSearch()
                    }
                }
            }
            Grid {
                id: recentGrid
                visible: scroll.recentTiles.length > 0
                width: parent.width
                columns: scroll.recentCols
                columnSpacing: Theme.s3
                rowSpacing: Theme.s2
                Repeater {
                    model: scroll.recentTiles
                    Item {
                        id: tile
                        required property var modelData
                        required property int index
                        property bool keyControl: true
                        width: (recentGrid.width - (scroll.recentCols - 1) * recentGrid.columnSpacing) / scroll.recentCols
                        height: 54
                        activeFocusOnTab: true
                        Accessible.role: Accessible.Button
                        Accessible.name: "Play " + tile.modelData.title + " by " + tile.modelData.artist
                        Keys.onSpacePressed: win.send("play", tile.modelData)
                        Keys.onReturnPressed: win.send("play", tile.modelData)
                        Keys.onEnterPressed: win.send("play", tile.modelData)
                        Rectangle {
                            anchors.fill: parent
                            radius: Theme.rButton
                            color: tileHover.hovered || tile.activeFocus ? Theme.hover : Theme.inset
                            border.width: tile.activeFocus ? 2 : 0
                            border.color: Theme.mint
                            Behavior on color {
                                ColorAnimation {
                                    duration: win.shortMs
                                }
                            }
                        }
                        Row {
                            anchors.fill: parent
                            anchors.leftMargin: Theme.s2
                            anchors.rightMargin: Theme.s3
                            spacing: Theme.s3
                            Art {
                                width: 40
                                height: 40
                                rounding: Theme.rSmall
                                anchors.verticalCenter: parent.verticalCenter
                                url: tile.modelData.cover || ""
                                pattern: tile.index
                            }
                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 40 - Theme.s3
                                spacing: 0
                                Ink {
                                    width: parent.width
                                    text: tile.modelData.title
                                    font.pixelSize: Theme.bodyPx
                                    font.bold: true
                                }
                                Ink {
                                    width: parent.width
                                    text: tile.modelData.artist
                                    color: Theme.muted
                                    font.pixelSize: Theme.smallPx
                                }
                            }
                        }
                        HoverHandler {
                            id: tileHover
                            cursorShape: Qt.PointingHandCursor
                        }
                        TapHandler {
                            onTapped: win.send("play", tile.modelData)
                        }
                        TapHandler {
                            acceptedButtons: Qt.RightButton
                            onTapped: (eventPoint) => win.showSongMenu(tile.modelData, eventPoint.scenePosition.x, eventPoint.scenePosition.y)
                        }
                    }
                }
            }
        }
    }
    }
    Rectangle {
        id: homeMask
        anchors.fill: parent
        visible: false
        layer.enabled: true
        gradient: Gradient {
            GradientStop {
                position: 0
                color: scroll.atYBeginning ? "#ffffff" : "transparent"
            }
            GradientStop {
                position: 0.08
                color: "#ffffff"
            }
            GradientStop {
                position: 1 - Math.min(0.5, Theme.s6 / Math.max(1, homeMask.height))
                color: "#ffffff"
            }
            GradientStop {
                position: 1
                color: scroll.atYEnd ? "#ffffff" : "transparent"
            }
        }
    }
}
