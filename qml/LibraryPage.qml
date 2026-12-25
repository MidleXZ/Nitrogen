import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts

// Library: filter chips, sort menu, grid/list toggle, then Playlists, Alb's and Liked Songs.
Item {
    id: root
    property alias scroller: scroll
    readonly property string filter: prefs.libFilter
    readonly property string sort: prefs.libSort
    readonly property bool gridMode: prefs.libView === "grid"
    readonly property bool showPlaylists: filter === "all" || filter === "playlists"
    readonly property bool showAlbs: filter === "all" || filter === "albs"
    readonly property bool showLiked: filter === "liked"
    readonly property var lists: sortedLists()
    readonly property var albums: sortedAlbums()
    readonly property var liked: sortedLiked()
    readonly property var empty: (showPlaylists ? lists.length : 0) + (showAlbs ? albums.length : 0) + (showLiked ? liked.length : 0) === 0
    readonly property var chips: [
        {
            key: "all",
            label: "All"
        },
        {
            key: "playlists",
            label: "Playlists"
        },
        {
            key: "albs",
            label: "Alb's"
        },
        {
            key: "liked",
            label: "Liked"
        }
    ]
    readonly property var sorts: [
        {
            key: "custom",
            label: "Custom order",
            hint: "Saved order"
        },
        {
            key: "name",
            label: "Name A–Z",
            hint: "Title A–Z"
        },
        {
            key: "artist",
            label: "Artist A–Z",
            hint: "Artist A–Z"
        },
        {
            key: "songs",
            label: "Most songs",
            hint: "Most tracks first"
        }
    ]
    readonly property string sortLabel: {
        for (const s of sorts)
            if (s.key === sort)
                return s.label;
        return "Sort";
    }

    function sortedLists() {
        const arr = win.library.lists.map((l, i) => ({
                kind: "playlist",
                title: l.name,
                sub: l.songs.length + (l.songs.length === 1 ? " track" : " tracks"),
                cover: (l.songs[0] || {}).cover || "",
                index: i,
                count: l.songs.length,
                artist: "",
                data: l
            }));
        if (sort === "name")
            arr.sort((a, b) => a.title.localeCompare(b.title));
        else if (sort === "songs")
            arr.sort((a, b) => b.count - a.count);
        const likes = win.library.likes;
        arr.unshift({
            kind: "liked", title: "Liked Songs", index: 0,
            sub: likes.length + (likes.length === 1 ? " track" : " tracks"),
            cover: likes[0]?.cover || "", count: likes.length
        });
        return arr;
    }
    function sortedAlbums() {
        const arr = win.library.albums.map((a, i) => {
            const first = a.songs[0] || {};
            const rest = a.all && a.all.length ? a.all : a.songs;
            const artist = first.artist || (rest[0] || {}).artist || "";
            const n = rest.length;
            return {
                kind: "album",
                title: a.name,
                sub: win.savedCount(a),
                cover: first.cover || (rest[0] || {}).cover || "",
                index: i,
                count: n,
                artist: artist,
                data: a
            };
        });
        if (sort === "name")
            arr.sort((a, b) => a.title.localeCompare(b.title));
        else if (sort === "artist")
            arr.sort((a, b) => a.artist.localeCompare(b.artist) || a.title.localeCompare(b.title));
        else if (sort === "songs")
            arr.sort((a, b) => b.count - a.count);
        return arr;
    }
    function sortedLiked() {
        const arr = win.library.likes.map((s, i) => ({
                kind: "song",
                title: s.title,
                sub: s.artist || "",
                cover: s.cover || "",
                index: i,
                count: 1,
                artist: s.artist || "",
                data: s
            }));
        if (sort === "name")
            arr.sort((a, b) => a.title.localeCompare(b.title));
        else if (sort === "artist")
            arr.sort((a, b) => a.artist.localeCompare(b.artist) || a.title.localeCompare(b.title));
        return arr;
    }
    function openEntry(e, cover) {
        if (!e)
            return;
        if (e.kind === "liked")
            win.go("Liked Songs");
        else if (e.kind === "playlist")
            win.openPlaylist(e.index);
        else if (e.kind === "album")
            win.openAlbum(e.data, cover && cover.loaded ? cover : null);
        else if (e.kind === "song")
            win.send("play", e.data);
    }
    function kindLabel(kind) {
        return kind === "playlist" || kind === "liked" ? "Playlist" : kind === "album" ? "Album" : "Song";
    }
    function entrySong(e) {
        if (!e)
            return null;
        if (e.kind === "song")
            return e.data;
        if (e.kind === "album")
            return e.data.songs[0] || (e.data.all || [])[0] || null;
        return null;
    }
    function tileWidth(w) {
        const cols = Math.max(2, Math.min(6, Math.floor((w + Theme.s4) / 156)));
        return (w - (cols - 1) * Theme.s4) / cols;
    }
    function tileCols(w) {
        return Math.max(2, Math.min(6, Math.floor((w + Theme.s4) / 156)));
    }

    // Hover-revealed grid card for playlists, albums and liked songs.
    component EntryCard: Item {
        id: tile
        required property var entry
        readonly property bool songCard: entry.kind === "song"
        readonly property bool playlistCard: entry.kind === "playlist"
        property bool hot: hover.hovered || playAct.activeFocus || listActs.hasFocus || (songActions.focusedChild !== null && songActions.focusedChild !== undefined)
        width: root.tileWidth(stack.width)
        height: width + Theme.s2 + 20 + 20 + 44
        opacity: 0
        transform: Translate {
            id: rise
            y: 14
        }
        Component.onCompleted: {
            if (win.moving)
                intro.restart();
            else {
                tile.opacity = 1;
                rise.y = 0;
            }
        }
        SequentialAnimation {
            id: intro
            PauseAnimation {
                duration: win.moving ? Math.min(tile.entry.index, 8) * 32 : 0
            }
            ParallelAnimation {
                NumberAnimation {
                    target: tile
                    property: "opacity"
                    to: 1
                    duration: win.pageMs
                    easing.type: Easing.OutCubic
                }
                NumberAnimation {
                    target: rise
                    property: "y"
                    to: 0
                    duration: win.pageMs
                    easing.type: Easing.OutCubic
                }
            }
        }
        TapHandler {
            acceptedButtons: Qt.RightButton
            enabled: !tile.playlistCard
            onTapped: (eventPoint) => {
                const s = root.entrySong(tile.entry);
                if (s)
                    win.showSongMenu(s, eventPoint.scenePosition.x, eventPoint.scenePosition.y);
            }
        }
        Item {
            id: coverBox
            width: parent.width
            height: width
            clip: true
            scale: tile.hot && win.moving ? 1.012 : 1
            Behavior on scale {
                NumberAnimation {
                    duration: win.shortMs
                    easing.type: Easing.OutCubic
                }
            }
            Art {
                id: cover
                anchors.fill: parent
                url: tile.entry.cover || ""
                pattern: tile.entry.index + 1
            }
            Rectangle {
                visible: tile.entry.kind === "liked"
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.margins: Theme.s3
                width: Theme.s8
                height: width
                radius: width / 2
                color: Theme.primary
                Image {
                    anchors.centerIn: parent
                    width: Theme.s4
                    height: width
                    source: "qrc:/icons/heart.svg"
                }
            }
            Rectangle {
                anchors.fill: parent
                radius: Theme.rCard
                color: Theme.clear
                border.width: tile.hot ? 1 : 0
                border.color: Theme.edgeStrong
            }
            Act {
                id: playAct
                primary: true
                circle: true
                glyph: tile.songCard ? "play" : "arrow-right"
                size: 18
                implicitWidth: 44
                implicitHeight: 44
                anchors.right: parent.right
                anchors.rightMargin: Theme.s3
                y: tile.hot || activeFocus ? coverBox.height - height - Theme.s3 : coverBox.height - Theme.s2
                opacity: tile.hot || activeFocus ? 1 : 0
                scale: tile.hot || activeFocus ? 1 : 0.7
                hint: tile.songCard ? "Play " + tile.entry.title : "Open " + tile.entry.title
                onClicked: root.openEntry(tile.entry, cover)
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
                onClicked: root.openEntry(tile.entry, cover)
            }
            HoverHandler {
                id: hover
                cursorShape: Qt.PointingHandCursor
            }
        }
        Ink {
            id: titleInk
            y: coverBox.height + Theme.s2
            width: parent.width
            text: tile.entry.title
            font.pixelSize: Theme.bodyPx
            font.bold: true
        }
        Ink {
            y: titleInk.y + 20
            width: parent.width
            text: tile.entry.sub
            color: Theme.muted
            font.pixelSize: Theme.smallPx
        }
        TrackActions {
            id: songActions
            visible: tile.songCard
            revealed: tile.hot
            y: titleInk.y + 40
            song: tile.songCard ? tile.entry.data : null
            width: parent.width
        }
        Row {
            id: listActs
            readonly property bool hasFocus: {
                for (let i = 0; i < children.length; i++)
                    if (children[i].activeFocus)
                        return true;
                return false;
            }
            visible: tile.playlistCard && tile.hot
            y: titleInk.y + 38
            x: -Theme.s1
            spacing: 0
            Act {
                glyph: "arrow-up"
                hint: "Move up"
                visible: root.sort === "custom"
                enabled: tile.entry.index > 0
                onClicked: win.send("move", {
                    index: tile.entry.index,
                    to: tile.entry.index - 1
                })
            }
            Act {
                glyph: "arrow-down"
                hint: "Move down"
                visible: root.sort === "custom"
                enabled: tile.entry.index + 1 < win.library.lists.length
                onClicked: win.send("move", {
                    index: tile.entry.index,
                    to: tile.entry.index + 1
                })
            }
            Act {
                glyph: "pencil"
                hint: "Rename playlist"
                onClicked: win.edit("rename", tile.entry.index)
            }
            Act {
                glyph: "trash-2"
                hint: "Delete playlist"
                onClicked: win.edit("delete", tile.entry.index)
            }
        }
    }

    // Compact list row for playlists, albums and liked songs.
    component EntryRow: Rectangle {
        id: lr
        required property var entry
        width: parent ? parent.width : 0
        height: 60
        radius: Theme.rButton
        color: rowHover.hovered ? Theme.inset : Theme.clear
        Behavior on color {
            ColorAnimation {
                duration: win.shortMs
            }
        }
        HoverHandler {
            id: rowHover
        }
        TapHandler {
            acceptedButtons: Qt.RightButton
            enabled: lr.entry.kind !== "playlist"
            onTapped: (eventPoint) => {
                const s = root.entrySong(lr.entry);
                if (s)
                    win.showSongMenu(s, eventPoint.scenePosition.x, eventPoint.scenePosition.y);
            }
        }
        MouseArea {
            anchors.fill: parent
            onClicked: root.openEntry(lr.entry, art)
        }
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Theme.s2
            anchors.rightMargin: Theme.s2
            spacing: Theme.s3
            Art {
                id: art
                Layout.preferredWidth: 44
                Layout.preferredHeight: 44
                rounding: Theme.rButton
                url: lr.entry.cover || ""
                pattern: lr.entry.index + 1
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                Ink {
                    Layout.fillWidth: true
                    text: lr.entry.title
                    font.pixelSize: Theme.bodyPx + 1
                    font.bold: true
                }
                Ink {
                    Layout.fillWidth: true
                    text: lr.entry.sub
                    color: Theme.muted
                    font.pixelSize: Theme.smallPx
                }
            }
            Ink {
                text: root.kindLabel(lr.entry.kind)
                color: Theme.muted
                font.pixelSize: Theme.smallPx
                font.bold: true
            }
            Act {
                glyph: "arrow-up"
                hint: "Move up"
                visible: lr.entry.kind === "playlist" && root.sort === "custom"
                enabled: lr.entry.index > 0
                onClicked: win.send("move", {
                    index: lr.entry.index,
                    to: lr.entry.index - 1
                })
            }
            Act {
                glyph: "arrow-down"
                hint: "Move down"
                visible: lr.entry.kind === "playlist" && root.sort === "custom"
                enabled: lr.entry.index + 1 < win.library.lists.length
                onClicked: win.send("move", {
                    index: lr.entry.index,
                    to: lr.entry.index + 1
                })
            }
            Act {
                glyph: "pencil"
                hint: "Rename playlist"
                visible: lr.entry.kind === "playlist"
                onClicked: win.edit("rename", lr.entry.index)
            }
            Act {
                glyph: "trash-2"
                hint: "Delete playlist"
                visible: lr.entry.kind === "playlist"
                onClicked: win.edit("delete", lr.entry.index)
            }
            Act {
                glyph: "play"
                hint: "Play " + lr.entry.title
                visible: lr.entry.kind === "song"
                onClicked: win.send("play", lr.entry.data)
            }
            TrackActions {
                visible: lr.entry.kind === "song"
                song: lr.entry.kind === "song" ? lr.entry.data : null
            }
            Act {
                glyph: "arrow-right"
                hint: "Open " + lr.entry.title
                visible: lr.entry.kind !== "song"
                onClicked: root.openEntry(lr.entry, art)
            }
        }
    }

    // Empty hint for a section.
    component EmptyCard: Card {
        id: emptyCard
        property string message
        property string buttonText
        property string buttonGlyph: "search"
        signal action()
        width: parent ? parent.width : 0
        height: 64
        radius: Theme.rCard
        shadowed: false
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
                text: emptyCard.message
                color: Theme.muted
            }
            Act {
                text: emptyCard.buttonText
                glyph: emptyCard.buttonGlyph
                outlined: true
                onClicked: emptyCard.action()
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: Theme.s4
        // Fixed header: title, counts, filter chips, sort and view toggle.
        ColumnLayout {
            Layout.fillWidth: true
            spacing: Theme.s3
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Ink {
                    Layout.fillWidth: true
                    text: "Your Library"
                    font.pixelSize: Theme.titlePx
                    font.bold: true
                }
                Ink {
                    Layout.fillWidth: true
                    text: root.lists.length + (root.lists.length === 1 ? " playlist" : " playlists") + " · " + win.library.albums.length + (win.library.albums.length === 1 ? " saved album" : " saved albums") + " · " + win.library.likes.length + " liked"
                    color: Theme.muted
                    font.pixelSize: Theme.smallPx
                }
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.s2
                Repeater {
                    model: root.chips
                    Act {
                        required property var modelData
                        pill: true
                        text: modelData.label
                        chosen: root.filter === modelData.key
                        implicitHeight: 34
                        hint: "Show " + modelData.label
                        onClicked: prefs.libFilter = modelData.key
                    }
                }
                Item {
                    Layout.fillWidth: true
                }
                Act {
                    id: sortButton
                    text: root.sortLabel
                    glyph: "arrow-up-down"
                    outlined: true
                    implicitHeight: 34
                    hint: "Sort library"
                    onClicked: sortMenu.opened ? sortMenu.close() : sortMenu.openAt(sortButton)
                }
                Rectangle {
                    implicitWidth: 82
                    implicitHeight: 34
                    radius: Theme.rButton
                    color: Theme.inset
                    border.width: 1
                    border.color: Theme.edge
                    Row {
                        anchors.fill: parent
                        anchors.margins: 2
                        spacing: 0
                        Act {
                            width: 38
                            height: 28
                            glyph: "layout-grid"
                            bare: true
                            chosen: root.gridMode
                            hint: "Grid view"
                            onClicked: prefs.libView = "grid"
                        }
                        Act {
                            width: 38
                            height: 28
                            glyph: "list"
                            bare: true
                            chosen: !root.gridMode
                            hint: "List view"
                            onClicked: prefs.libView = "list"
                        }
                    }
                }
            }
        }
        // Scrollable sections with faded top and bottom edges.
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Flickable {
                id: scroll
                anchors.fill: parent
                clip: true
                contentWidth: width
                contentHeight: stack.height + Theme.s8
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: VBar {}
                layer.enabled: contentHeight > height + 1
                layer.effect: MultiEffect {
                    maskEnabled: true
                    maskSource: fadeMask
                    maskThresholdMin: 0.5
                    maskSpreadAtMin: 1
                }
                Column {
                    id: stack
                    width: scroll.width - 12
                    spacing: Theme.s6
                    // Playlists
                    Column {
                        width: parent.width
                        spacing: Theme.s3
                        visible: root.showPlaylists
                        RowLayout {
                            width: parent.width
                            spacing: Theme.s2
                            Ink {
                                text: "Playlists"
                                font.pixelSize: Theme.sectionPx
                                font.bold: true
                            }
                            Ink {
                                text: root.lists.length + (root.lists.length === 1 ? " playlist" : " playlists")
                                color: Theme.muted
                                font.pixelSize: Theme.smallPx
                                Layout.fillWidth: true
                            }
                            Act {
                                glyph: "plus"
                                text: "New playlist"
                                primary: true
                                implicitHeight: 36
                                onClicked: win.edit("create")
                            }
                        }
                        Grid {
                            visible: root.gridMode && root.lists.length > 0
                            width: parent.width
                            columns: root.tileCols(parent.width)
                            columnSpacing: Theme.s4
                            rowSpacing: Theme.s4
                            Repeater {
                                model: root.lists
                                EntryCard {
                                    required property var modelData
                                    entry: modelData
                                }
                            }
                        }
                        Card {
                            visible: !root.gridMode && root.lists.length > 0
                            width: parent.width
                            height: listCol1.height + Theme.s2
                            Column {
                                id: listCol1
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: Theme.s1
                                Repeater {
                                    model: root.lists
                                    EntryRow {
                                        required property var modelData
                                        entry: modelData
                                    }
                                }
                            }
                        }
                    }
                    // Your Alb's
                    Column {
                        width: parent.width
                        spacing: Theme.s3
                        visible: root.showAlbs
                        RowLayout {
                            width: parent.width
                            spacing: Theme.s2
                            Ink {
                                text: "Your Alb's"
                                font.pixelSize: Theme.sectionPx
                                font.bold: true
                            }
                            Ink {
                                text: root.albums.length + (root.albums.length === 1 ? " album" : " albums")
                                color: Theme.muted
                                font.pixelSize: Theme.smallPx
                                Layout.fillWidth: true
                            }
                        }
                        Grid {
                            visible: root.gridMode && root.albums.length > 0
                            width: parent.width
                            columns: root.tileCols(parent.width)
                            columnSpacing: Theme.s4
                            rowSpacing: Theme.s4
                            Repeater {
                                model: root.albums
                                EntryCard {
                                    required property var modelData
                                    entry: modelData
                                }
                            }
                        }
                        Card {
                            visible: !root.gridMode && root.albums.length > 0
                            width: parent.width
                            height: listCol2.height + Theme.s2
                            Column {
                                id: listCol2
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: Theme.s1
                                Repeater {
                                    model: root.albums
                                    EntryRow {
                                        required property var modelData
                                        entry: modelData
                                    }
                                }
                            }
                        }
                        EmptyCard {
                            visible: root.albums.length === 0
                            message: "Choose Alb on a song to save it here with its album."
                            buttonText: "Search"
                            onAction: win.focusSearch()
                        }
                    }
                    // Only the Liked filter shows individual tracks.
                    Column {
                        width: parent.width
                        spacing: Theme.s3
                        visible: root.showLiked
                        RowLayout {
                            width: parent.width
                            spacing: Theme.s2
                            Ink {
                                text: "Liked Songs"
                                font.pixelSize: Theme.sectionPx
                                font.bold: true
                            }
                            Ink {
                                text: root.liked.length + (root.liked.length === 1 ? " song" : " songs")
                                color: Theme.muted
                                font.pixelSize: Theme.smallPx
                                Layout.fillWidth: true
                            }
                            Act {
                                visible: win.library.likes.length > 0
                                text: "Open Liked Songs"
                                glyph: "heart"
                                outlined: true
                                implicitHeight: 36
                                onClicked: win.go("Liked Songs")
                            }
                        }
                        Grid {
                            visible: root.gridMode && root.liked.length > 0
                            width: parent.width
                            columns: root.tileCols(parent.width)
                            columnSpacing: Theme.s4
                            rowSpacing: Theme.s4
                            Repeater {
                                model: root.liked
                                EntryCard {
                                    required property var modelData
                                    entry: modelData
                                }
                            }
                        }
                        Card {
                            visible: !root.gridMode && root.liked.length > 0
                            width: parent.width
                            height: listCol3.height + Theme.s2
                            Column {
                                id: listCol3
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: Theme.s1
                                Repeater {
                                    model: root.liked
                                    EntryRow {
                                        required property var modelData
                                        entry: modelData
                                    }
                                }
                            }
                        }
                        EmptyCard {
                            visible: root.liked.length === 0
                            message: "Like songs to keep them here, in one place."
                            buttonText: "Search"
                            onAction: win.focusSearch()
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
                        GradientStop {
                            position: 0
                            color: scroll.atYBeginning ? "#ffffff" : "transparent"
                        }
                        GradientStop {
                            position: 0.08
                            color: "#ffffff"
                        }
                        GradientStop {
                            position: 1 - Math.min(0.5, Theme.s6 / Math.max(1, fadeMask.height))
                            color: "#ffffff"
                        }
                        GradientStop {
                            position: 1
                            color: scroll.atYEnd ? "#ffffff" : "transparent"
                        }
                    }
                }
            }
        }
    Popup {
        id: sortMenu
        parent: Overlay.overlay
        padding: Theme.s2
        width: 228
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        background: Rectangle {
            radius: Theme.rCard
            color: Theme.overlay
            border.color: Theme.edge
            border.width: 1
        }
        function openAt(anchor) {
            const p = anchor.mapToItem(Overlay.overlay, anchor.width - width, anchor.height + 6);
            const layer = sortMenu.parent;
            sortMenu.x = Math.max(8, Math.min(layer ? layer.width - sortMenu.width - 8 : p.x, p.x));
            sortMenu.y = Math.max(8, Math.min(layer ? layer.height - sortMenu.implicitHeight - 8 : p.y, p.y));
            sortMenu.open();
        }
        contentItem: Column {
            spacing: 2
            Ink {
                width: parent.width - Theme.s4
                leftPadding: Theme.s2
                height: Theme.s8
                color: Theme.muted
                font.pixelSize: Theme.smallPx
                font.bold: true
                text: "Sort library"
            }
            Repeater {
                model: root.sorts
                Act {
                    required property var modelData
                    width: parent ? parent.width : 0
                    alignLeft: true
                    bare: true
                    glyph: root.sort === modelData.key ? "check" : ""
                    text: modelData.label
                    chosen: root.sort === modelData.key
                    hint: modelData.hint
                    onClicked: {
                        prefs.libSort = modelData.key;
                        sortMenu.close();
                    }
                }
            }
        }
    }
}
