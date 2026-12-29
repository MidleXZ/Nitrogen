import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Effects

Item {
    id: home
    property alias view: scroll
    readonly property real genreOffset: genres.y - Theme.s6
    readonly property real shelfOffset: picks.y - Theme.s6
    readonly property var pick: win.recommendations.find(s => s.cover && s.title.length < 24) || win.recommendations.find(s => !!s.cover) || null
    // Without a recommendation, lead with the listener's own music.
    readonly property var kept: win.library.recent.find(s => !!s.cover) || win.library.likes.find(s => !!s.cover) || null
    readonly property var hero: pick || (win.feed.busy ? null : kept)
    readonly property var quick: win.library.recent.filter(s => !leads(s))
    // The lead song can return as a single, an edit or a "feat." title. Show it once.
    function leads(song) {
        const plain = t => (t || "").toLowerCase().replace(/\s*[(\[].*$/, "").trim()
        const first = a => (a || "").toLowerCase().split(/,|&| feat/)[0].trim()
        return !!hero && (song.id === hero.id || plain(song.title) === plain(hero.title) && first(song.artist) === first(hero.artist))
    }
    readonly property var others: {
        const covers = new Set([hero?.cover])
        const first = [], later = []
        for (const song of win.recommendations) {
            if (leads(song)) continue
            if (covers.has(song.cover)) later.push(song)
            else { covers.add(song.cover); first.push(song) }
        }
        return first.concat(later)
    }
    property date now: new Date()
    readonly property bool roomy: width > 1300
    // Pinned playlists and albums, in the order they were pinned.
    readonly property var pinned: (win.library.pins || []).map(key => {
        if (key === "liked") return { kind: "liked", title: "Liked Songs", sub: win.library.likes.length + (win.library.likes.length === 1 ? " track" : " tracks"), songs: win.library.likes }
        const album = key.startsWith("alb:")
        const at = (album ? win.library.albums : win.library.lists).findIndex(e => (album ? "alb:" : "list:") + e.key === key)
        const data = at < 0 ? null : (album ? win.library.albums : win.library.lists)[at]
        return data ? { kind: album ? "album" : "playlist", index: at, title: data.name, sub: album ? data.songs[0]?.artist || "" : data.songs.length + (data.songs.length === 1 ? " track" : " tracks"), songs: data.songs, data } : null
    }).filter(Boolean)
    function openPin(e) { e.kind === "liked" ? win.go("Liked Songs") : e.kind === "album" ? win.openAlbum(e.data, null) : win.openPlaylist(e.index) }
    Arrival { id: arrive; blocks: 11 }
    component Block: Column { spacing: Theme.s3 }
    // A section is built shortly before it scrolls into view and given back once it is far away again.
    component Later: Loader {
        id: later
        required property int turn
        property bool rises: true
        // How tall it is while it is not built.
        property real tall
        readonly property real from: y - scroll.contentY
        function near(views) { return visible && from < scroll.height * (1 + views) && from + height > -scroll.height * views }
        function check() {
            if (near(1)) {
                asynchronous = !near(0)
                active = true
            } else if (!near(2)) active = false
        }
        width: parent.width
        height: item ? item.implicitHeight : tall
        active: false
        opacity: arrive.of(turn)
        transform: Translate { y: later.rises ? (1 - arrive.of(later.turn)) * Theme.s4 : 0 }
        onHeightChanged: { if (item) tall = height; Qt.callLater(check) }
        onFromChanged: Qt.callLater(check)
        onVisibleChanged: Qt.callLater(check)
    }
    readonly property real titled: Theme.sectionLine + Theme.s3
    // The lead cover's light reaches the window's edge, behind the player and the rail.
    Echo {
        readonly property real start: Math.round(home.width * (home.roomy ? 0.36 : 0.50))
        readonly property real tail: spotlight.y + spotlight.height + Theme.s16
        x: start
        y: -win.bodyTop - Math.round(scroll.contentY)
        width: win.width - win.gap - start
        height: win.bodyTop + tail
        visible: !!home.hero && scroll.contentY < tail
        url: home.hero?.cover || ""
        place: Qt.point(win.gap + start, -Math.round(scroll.contentY))
        reach: Math.max(width, height) * 1.04
        light: 0.85 * arrive.of(1)
    }
    Timer { interval: 60000; running: home.visible; repeat: true; onTriggered: home.now = new Date() }
    ScrollPage {
        id: scroll
        anchors.fill: parent
        contentHeight: stack.height + Theme.s16
        focus: true
        Column {
            id: stack
            width: scroll.width - Theme.s3
            spacing: home.roomy ? Theme.s12 : Theme.s8
            Ink {
                id: greeting
                opacity: arrive.of(0)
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
                // Sits closer to the greeting than one section does to the next.
                readonly property int pull: parent.spacing - Theme.s4
                width: parent.width
                height: Math.round(Math.min(400, Math.max(232, win.height * 0.35))) - pull
                visible: !!home.hero || win.feed.busy
                opacity: arrive.of(1)
                Item {
                    id: stage
                    y: -spotlight.pull
                    width: parent.width
                    height: parent.height + spotlight.pull
                    RectangularShadow {
                        visible: !!home.hero
                        anchors.fill: sleeve
                        radius: Theme.rCard
                        blur: Theme.s12
                        offset: Qt.vector2d(0, Theme.s3)
                        color: Theme.shadowDeep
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
                        x: sleeve.width + (home.roomy ? Theme.s12 : Theme.s8)
                        width: Math.min(home.roomy ? 620 : 440, parent.width - x)
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.s2
                        Ink { color: Theme.mint; text: home.pick ? "Picked for you" : win.library.recent.length ? "Pick up where you left off" : "From your Liked Songs"; font.bold: true }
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
                            text: [home.hero?.artist, home.hero?.album !== home.hero?.title ? home.hero?.album : ""].filter(Boolean).join("  ·  ")
                            font.pixelSize: Theme.cardPx + 1
                            color: Theme.muted
                        }
                        Item { height: home.roomy ? Theme.s4 : Theme.s1; width: 1 }
                        Row {
                            spacing: Theme.s2
                            Act { primary: true; pill: true; glyph: "play"; text: "Play"; width: 112; height: 44; onClicked: win.send("play", home.hero) }
                            Act {
                                outlined: true
                                pill: true
                                text: "Alb"
                                glyph: chosen ? "check" : "disc-3"
                                chosen: win.albed(home.hero)
                                height: 44
                                onClicked: win.toggleAlb(home.hero, this)
                            }
                            Act { pill: true; height: 44; glyph: "list-end"; text: home.roomy ? "Add to queue" : ""; hint: "Add to queue"; onClicked: win.enqueue(home.hero) }
                        }
                    }
                }
                Row {
                    y: stage.y
                    visible: !home.hero
                    spacing: Theme.s8
                    Skeleton { width: stage.height; height: width; rounding: Theme.rCard; shape: Skeleton.Record }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.s4
                        Skeleton { width: 110; height: 14 }
                        Skeleton { width: 340; height: Theme.s8 }
                        Skeleton { width: 200; height: Theme.s4 }
                        Skeleton { width: 112; height: 44; rounding: height / 2 }
                    }
                }
            }
            StateMessage {
                width: parent.width
                height: implicitHeight
                visible: !home.pick && !win.feed.busy
                slim: !!home.hero
                grand: !slim
                art: win.feed.failed ? "audio-lines" : "headphones"
                title: win.feed.failed ? "New picks couldn’t load" : home.hero ? "Play more songs to shape your picks" : "What do you want to hear?"
                message: win.feed.failed ? "Check your connection and try again." : home.hero ? "" : "Search for a song you love. Your picks grow from there."
                action: win.feed.failed ? "Retry" : "Find songs"
                glyph: win.feed.failed ? "refresh-cw" : "search"
                onTriggered: win.feed.failed ? win.send("discover") : win.focusSearch()
            }
            Later {
                id: pins
                turn: 2
                tall: home.titled + Math.ceil(home.pinned.length / Math.max(2, Math.floor(width / 270))) * (Theme.s16 + Theme.s3)
                visible: home.pinned.length > 0
                sourceComponent: Block {
                    SectionTitle { text: "Pinned" }
                    Grid {
                        columns: Math.max(2, Math.floor(pins.width / 270))
                        spacing: Theme.s3
                        Repeater {
                            model: home.pinned
                            AbstractButton {
                                id: pin
                                required property var modelData
                                property bool keyControl: true
                                width: (pins.width + Theme.s3) / parent.columns - Theme.s3
                                height: Theme.s16
                                hoverEnabled: true
                                Accessible.name: modelData.title
                                onClicked: home.openPin(modelData)
                                background: Rectangle {
                                    radius: Theme.rButton
                                    color: pin.down ? Theme.pressed : pin.hovered ? Theme.hover : Theme.inset
                                    border.width: pin.visualFocus ? 2 : 0
                                    border.color: Theme.mint
                                    Behavior on color { ColorAnimation { duration: win.shortMs } }
                                }
                                Art { x: Theme.s1; y: x; width: 56; height: width; rounding: Theme.rSmall; visible: pin.modelData.kind === "album"; url: visible ? pin.modelData.songs[0]?.cover || "" : "" }
                                Loader {
                                    x: Theme.s1
                                    y: x
                                    width: 56
                                    height: width
                                    active: pin.modelData.kind !== "album"
                                    sourceComponent: CollectionArt { likes: pin.modelData.kind === "liked"; songs: pin.modelData.songs; cover: pin.modelData.data?.cover || "" }
                                }
                                Column {
                                    x: Theme.s16 + Theme.s2
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width - x - (pin.hovered || pinMore.activeFocus ? Theme.s12 : Theme.s4)
                                    Ink { width: parent.width; text: pin.modelData.title; font.bold: true }
                                    Ink { width: parent.width; text: pin.modelData.sub; color: Theme.muted; font.pixelSize: Theme.smallPx }
                                }
                                Act { id: pinMore; anchors.right: parent.right; anchors.rightMargin: Theme.s2; anchors.verticalCenter: parent.verticalCenter; opacity: pin.hovered || activeFocus ? 1 : 0; glyph: "ellipsis"; hint: "More actions"; onClicked: listMenu.get().openFor(pin.modelData, pinMore) }
                                HoverHandler { cursorShape: Qt.PointingHandCursor }
                            }
                        }
                    }
                }
            }
            Later {
                id: jump
                turn: 3
                tall: home.titled + Theme.s16
                visible: home.quick.length > 0
                sourceComponent: Block {
                    SectionTitle { text: "Jump back in" }
                    Row {
                        spacing: Theme.s3
                        readonly property int cols: Math.max(2, Math.floor(jump.width / 270))
                        Repeater {
                            model: home.quick.slice(0, parent.cols)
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
            }
            Later {
                turn: 4
                tall: home.titled + 236
                sourceComponent: Block {
                    SectionTitle { text: "Mixes" }
                    Mixes { width: parent.width }
                }
            }
            Later {
                id: picks
                turn: 5
                rises: false
                tall: 300
                visible: home.others.length > 0 || win.feed.busy
                sourceComponent: Shelf { title: "Songs you may like"; items: home.others; loading: win.feed.busy }
            }
            Later {
                turn: 6
                rises: false
                tall: 330
                visible: win.library.albums.length > 0
                sourceComponent: Shelf { title: "Your Alb's"; items: win.library.albums; albums: true }
            }
            Later {
                id: likedStrip
                turn: 7
                rises: false
                tall: 136
                sourceComponent: Item {
                    implicitHeight: 136
                    layer.enabled: true
                    layer.effect: Round {}
                    Field {
                        anchors.fill: parent
                        kind: 3
                        tint: Theme.blue
                        light: 0.95
                        animated: scroll.contentY + scroll.height > likedStrip.y && scroll.contentY < likedStrip.y + likedStrip.height && win.moving && prefs.animateBackground
                    }
                    Rectangle {
                        anchors.fill: parent
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0; color: Theme.night }
                            GradientStop { position: 0.34; color: Qt.alpha(Theme.night, 0.88) }
                            GradientStop { position: 0.72; color: Theme.clear }
                        }
                    }
                    CollectionArt { id: heartPrint; likes: true; beating: scroll.contentY + scroll.height > likedStrip.y && scroll.contentY < likedStrip.y + likedStrip.height; width: parent.height; height: width; rounding: 0 }
                    TapHandler { onTapped: win.go("Liked Songs") }
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    Column {
                        x: heartPrint.width + Theme.s6
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.max(140, parent.width - x - keeps.width - Theme.s8)
                        spacing: Theme.s1
                        SectionTitle { text: "Liked Songs" }
                        Ink { width: parent.width; numeric: true; text: win.library.likes.length ? win.library.likes.length + (win.library.likes.length === 1 ? " track" : " tracks") : "Tap a heart to keep a song here."; color: Theme.muted }
                        Item { width: 1; height: Theme.s1 }
                        Row {
                            spacing: Theme.s2
                            Act { visible: win.library.likes.length > 0; text: "Play all"; glyph: "play"; pill: true; primary: true; onClicked: win.send("queue", win.library.likes) }
                            Act { text: "Open"; glyph: "arrow-right"; pill: true; Accessible.name: "Open Liked Songs"; onClicked: win.go("Liked Songs") }
                        }
                    }
                    Row {
                        id: keeps
                        anchors.right: parent.right
                        anchors.rightMargin: Theme.s6
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.s3
                        Repeater {
                            model: win.library.likes.filter((s, i, all) => !!s.cover && all.findIndex(o => o.cover === s.cover) === i).slice(0, home.roomy ? 6 : 3)
                            Art { required property var modelData; width: 88; height: width; rounding: Theme.rButton; url: modelData.cover }
                        }
                    }
                }
            }
            Later {
                turn: 7
                rises: false
                tall: 136
                sourceComponent: Row {
                    spacing: Theme.s4
                    Repeater {
                        model: [["Recap", "Recap", "Your minutes, songs and artists, counted on this computer", 12], ["Map", "Artist map", "Who you play, and who is close to them", 10]]
                        AbstractButton {
                            id: view
                            required property var modelData
                            required property int index
                            property bool keyControl: true
                            width: (stack.width - Theme.s4) / 2
                            height: 136
                            hoverEnabled: true
                            Accessible.name: modelData[1]
                            onClicked: win.go(modelData[0])
                            background: Item {
                                Field { anchors.fill: parent; corner: Theme.rCard; kind: view.modelData[3]; tint: view.index ? Theme.mint : Theme.blue; animated: false; light: view.hovered ? 0.85 : 0.6 }
                                Rectangle {
                                    anchors.fill: parent
                                    radius: Theme.rCard
                                    gradient: Gradient {
                                        orientation: Gradient.Horizontal
                                        GradientStop { position: 0; color: Qt.alpha(Theme.base, 0.9) }
                                        GradientStop { position: 1; color: Qt.alpha(Theme.base, 0.1) }
                                    }
                                }
                            }
                            Rectangle { anchors.fill: parent; radius: Theme.rCard; color: view.down ? Theme.pressed : Theme.clear; border.width: view.visualFocus ? 2 : 0; border.color: Theme.mint }
                            Column {
                                x: Theme.s6
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - Theme.s12
                                Wordmark { x: -2; text: view.modelData[1]; size: 46; pitch: Math.max(2, Math.round(3 * dpr)) }
                                Ink { width: Math.min(parent.width, 330); text: view.modelData[2]; color: Theme.muted; wrapMode: Text.Wrap; maximumLineCount: 2 }
                            }
                            HoverHandler { cursorShape: Qt.PointingHandCursor }
                        }
                    }
                }
            }
            Later {
                id: genres
                turn: 8
                tall: home.titled + (width > 1000 ? 3 * 128 : 5 * 112) - Theme.s3
                sourceComponent: Block {
                    SectionTitle { text: "Music genres" }
                    Item {
                        id: prints
                        // Fixed bento plans as [column, row, width, height]. Each fits all fifteen genres.
                        readonly property int cols: width > 1500 ? 7 : width > 1000 ? 6 : 4
                        readonly property var plan: cols === 7 ? [[0,0,2,2],[2,0,1,1],[3,0,1,1],[4,0,1,1],[5,0,1,1],[6,0,1,1],[2,1,1,1],[3,1,1,1],[5,1,2,2],[4,1,1,1],[0,2,1,1],[1,2,1,1],[2,2,1,1],[3,2,1,1],[4,2,1,1]]
                            : cols === 6 ? [[0,0,2,2],[2,0,1,1],[3,0,1,1],[4,0,1,1],[5,0,1,1],[2,1,1,1],[3,1,1,1],[4,1,1,1],[5,1,1,1],[0,2,1,1],[1,2,1,1],[2,2,1,1],[3,2,1,1],[4,2,1,1],[5,2,1,1]]
                            : [[0,0,2,2],[2,0,1,1],[3,0,1,1],[2,1,1,1],[3,1,1,1],[0,2,1,1],[1,2,1,1],[2,2,2,1],[0,3,2,1],[2,3,1,1],[3,3,1,1],[0,4,1,1],[1,4,1,1],[2,4,1,1],[3,4,1,1]]
                        readonly property int rows: cols === 4 ? 5 : 3
                        readonly property real unit: (width + Theme.s3) / cols
                        readonly property real rise: cols === 4 ? 112 : 128
                        width: parent.width
                        height: rows * rise - Theme.s3
                        Repeater {
                            model: win.genres
                            AbstractButton {
                                id: genre
                                required property int index
                                required property var modelData
                                readonly property var spot: prints.plan[index] || [0, 0, 1, 1]
                                readonly property bool big: spot[3] > 1
                                property bool keyControl: true
                                property real drift: 21 + index * 3
                                x: Math.round(spot[0] * prints.unit)
                                y: spot[1] * prints.rise
                                width: Math.round(spot[2] * prints.unit - Theme.s3)
                                height: spot[3] * prints.rise - Theme.s3
                                hoverEnabled: true
                                Accessible.name: modelData[0]
                                onClicked: win.artistPage(modelData.slice(1).join("|"), modelData[0])
                                FrameAnimation { running: genre.hovered && win.moving; onTriggered: genre.drift += Math.min(frameTime, 0.05) * 1.6 }
                                background: Item {
                                    Field {
                                        anchors.fill: parent
                                        corner: Theme.rCard
                                        kind: genre.index
                                        tint: Theme.blueJade[genre.index][1]
                                        animated: false
                                        phase: genre.drift
                                        pitch: Math.max(3, Math.round(4 * dpr))
                                        light: genre.hovered ? 1 : 0.82
                                    }
                                    Rectangle {
                                        anchors.fill: parent
                                        radius: Theme.rCard
                                        gradient: Gradient {
                                            GradientStop { position: genre.big ? 0.45 : 0.1; color: Theme.clear }
                                            GradientStop { position: 1; color: Qt.alpha(Theme.base, 0.92) }
                                        }
                                    }
                                }
                                Rectangle { anchors.fill: parent; radius: Theme.rCard; color: genre.down ? Theme.pressed : Theme.clear; border.width: genre.visualFocus ? 2 : 0; border.color: Theme.mint }
                                Ink {
                                    anchors.left: parent.left
                                    anchors.leftMargin: Theme.s4
                                    anchors.bottom: parent.bottom
                                    anchors.bottomMargin: Theme.s3
                                    width: parent.width - Theme.s6
                                    text: genre.modelData[0]
                                    font.pixelSize: genre.big ? Theme.titlePx : Theme.cardPx + 3
                                    font.bold: true
                                }
                            }
                        }
                    }
                }
            }
            Later {
                turn: 9
                tall: home.titled + 352
                sourceComponent: Block {
                    SectionTitle { text: "Hidden Gems" }
                    StateMessage {
                        width: parent.width
                        visible: !win.gems.length && !win.feed.busy
                        height: implicitHeight
                        slim: true
                        title: win.feed.failed ? "Related artists couldn’t load" : "No smaller related artists found yet"
                        action: "Try again"
                        glyph: "refresh-cw"
                        onTriggered: win.send("discover")
                    }
                    Grid {
                        visible: win.feed.busy && !win.gems.length
                        columns: gemGrid.columns
                        width: parent.width
                        spacing: gemGrid.spacing
                        Repeater {
                            model: parent.visible ? gemGrid.columns : 0
                            Item {
                                width: (gemGrid.width + gemGrid.spacing) / gemGrid.columns - gemGrid.spacing
                                height: 160
                                Skeleton { width: 160; height: 160; rounding: Theme.rCard; shape: Skeleton.Record }
                                Column {
                                    x: 160 + Theme.s6
                                    y: Theme.s6
                                    width: parent.width - x
                                    spacing: Theme.s3
                                    Skeleton { width: parent.width * 0.7; height: 22 }
                                    Skeleton { width: parent.width * 0.4; height: 14 }
                                    Skeleton { width: parent.width * 0.85; height: 14 }
                                }
                            }
                        }
                    }
                    Grid {
                        id: gemGrid
                        columns: Math.max(2, Math.floor(width / 480))
                        width: parent.width
                        spacing: Theme.s8
                        readonly property var found: win.gems.filter((s, i, list) => !!s.why && !home.leads(s) && list.findIndex(other => other.cover === s.cover) === i)
                        // Whole rows only, so no card is left alone.
                        readonly property int shown: found.length < columns ? found.length : Math.min(2, Math.floor(found.length / columns)) * columns
                        Repeater {
                            model: gemGrid.found.slice(0, gemGrid.shown)
                            RowLayout {
                                id: gem
                                required property var modelData
                                width: (gemGrid.width + gemGrid.spacing) / gemGrid.columns - gemGrid.spacing
                                height: 160
                                spacing: Theme.s6
                                Art {
                                    Layout.preferredWidth: 160
                                    Layout.preferredHeight: 160
                                    url: gem.modelData.cover || ""
                                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                                    TapHandler { onTapped: win.send("play", gem.modelData) }
                                }
                                Column {
                                    Layout.fillWidth: true
                                    spacing: Theme.s1
                                    Ink { width: parent.width; text: gem.modelData.title; font.bold: true; font.pixelSize: Theme.sectionPx }
                                    Ink { width: parent.width; text: gem.modelData.artist; color: Theme.muted }
                                    Ink { width: parent.width; text: gem.modelData.why; color: Theme.mint; wrapMode: Text.Wrap; maximumLineCount: 2 }
                                    Item { width: 1; height: Theme.s1 }
                                    Row {
                                        x: -Theme.s2
                                        Act { glyph: "play"; hint: "Play " + gem.modelData.title; onClicked: win.send("play", gem.modelData) }
                                        TrackActions { song: gem.modelData }
                                    }
                                }
                            }
                        }
                    }
                }
            }
            Later {
                id: history
                turn: 10
                tall: Theme.sectionLine + Theme.s4 + 56 * Math.min(12, win.library.recent.length) / (width >= 1480 ? 2 : 1)
                visible: win.library.recent.length > 0
                sourceComponent: Block {
                    spacing: 0
                    SectionTitle { text: "Recently played"; bottomPadding: Theme.s2; height: implicitHeight + Theme.s2 }
                    // Very wide windows read down two columns, so a row never stretches across the screen.
                    Grid {
                        id: log
                        readonly property var songs: win.library.recent.slice(0, 12)
                        readonly property int lanes: history.width >= 1480 ? 2 : 1
                        flow: Grid.TopToBottom
                        rows: Math.ceil(songs.length / lanes)
                        columnSpacing: Theme.s8
                        Repeater {
                            model: log.songs
                            SongRow {
                                required property var modelData
                                required property int index
                                song: modelData
                                position: index
                                width: (history.width - (log.lanes - 1) * log.columnSpacing) / log.lanes
                                dense: true
                            }
                        }
                    }
                }
            }
        }
    }
}
