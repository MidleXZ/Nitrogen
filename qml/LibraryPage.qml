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
            const rest = a.all?.length ? a.all : a.songs;
            const artist = first.artist || (rest[0] || {}).artist || "";

            return {
                kind: "album",
                title: a.name,
                sub: win.savedCount(a),
                cover: first.cover || (rest[0] || {}).cover || "",
                index: i,
                count: a.songs.length,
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
    readonly property int columns: gridMode ? Theme.columns(scroll.width) : 1
    readonly property real tile: (scroll.width - Theme.s3 + Theme.s4) / columns - Theme.s4
    readonly property var groups: {
        const result = []
        function section(title, arr, type) {
            result.push({heading: title, type, count: arr.length})
            if (!arr.length) result.push({empty: true, type})
            for (let i = 0; i < arr.length; i += columns)
                result.push({entries: arr.slice(i, i + columns), type})
        }
        if (showPlaylists) section("Playlists", lists, "playlist")
        if (showAlbs) section("Your Alb's", albums, "album")
        if (showLiked) section("Liked Songs", liked, "song")
        return result
    }
    function playEntry(e) {
        if (e.kind === "song") win.send("play", e.data)
        else {
            const songs = e.kind === "liked" ? win.library.likes : e.data.songs
            if (songs.length) win.send("queue", songs)
            else openEntry(e, null)
        }
    }
    component PlaylistTools: Row {
        id: tools
        required property var entry
        Act { glyph: "arrow-up"; hint: "Move up"; visible: root.sort === "custom"; enabled: tools.entry.index > 0; onClicked: win.send("move", {index: tools.entry.index, to: tools.entry.index - 1}) }
        Act { glyph: "arrow-down"; hint: "Move down"; visible: root.sort === "custom"; enabled: tools.entry.index < win.library.lists.length - 1; onClicked: win.send("move", {index: tools.entry.index, to: tools.entry.index + 1}) }
        Act { glyph: "pencil"; hint: "Rename playlist"; onClicked: win.edit("rename", tools.entry.index) }
        Act { glyph: "trash-2"; hint: "Delete playlist"; onClicked: win.edit("delete", tools.entry.index) }
    }
    ColumnLayout {
        anchors.fill: parent
        spacing: Theme.s3
        RowLayout {
            Layout.fillWidth: true
            Layout.rightMargin: Theme.s3
            spacing: Theme.s4
            Ink { text: "Library"; font.pixelSize: Theme.titlePx; font.bold: true; Layout.preferredHeight: Theme.titleLine }
            Ink {
                Layout.fillWidth: true
                color: Theme.muted
                numeric: true
                text: win.library.lists.length + (win.library.lists.length === 1 ? " playlist" : " playlists") + "  ·  " +
                      win.library.albums.length + (win.library.albums.length === 1 ? " album" : " albums") + "  ·  " + win.library.likes.length + " liked"
            }
            Act { text: win.transfer?.busy ? "Transferring…" : "Transfer music"; glyph: "arrow-right-left"; outlined: true; pill: true; onClicked: win.transferDialog.open() }
            Act { text: "New playlist"; glyph: "plus"; primary: true; pill: true; onClicked: win.edit("create") }
        }
        RowLayout {
            Layout.fillWidth: true
            Layout.rightMargin: Theme.s3
            spacing: Theme.s2
            Repeater {
                model: root.chips
                Act {
                    required property var modelData
                    text: modelData.label
                    pill: true
                    chosen: root.filter === modelData.key
                    outlined: !chosen
                    onClicked: prefs.libFilter = modelData.key
                }
            }
            Item { Layout.fillWidth: true }
            Act {
                id: sortButton
                glyph: "arrow-up-down"
                text: root.sortLabel
                onClicked: sortMenu.opened ? sortMenu.close() : sortMenu.openAt(sortButton)
            }
            Segments {
                icons: true
                options: [{glyph:"layout-grid", label:"Grid view"}, {glyph:"list", label:"List view"}]
                current: root.gridMode ? 0 : 1
                onPicked: index => prefs.libView = index ? "list" : "grid"
            }
        }
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            EdgeMask { id: fade; view: scroll }
            ListView {
                id: scroll
                anchors.fill: parent
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: root.groups
                ScrollBar.vertical: VBar {}
                layer.enabled: contentHeight > height
                layer.effect: MultiEffect { maskEnabled: true; maskSource: fade; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
                footer: Item { width: 1; height: Theme.s16 }
                delegate: Loader {
                    id: chunk
                    required property var modelData
                    required property int index
                    width: scroll.width - Theme.s3
                    sourceComponent: modelData.heading ? heading : modelData.empty ? blank : root.gridMode ? gridRow : listRow
                    Component {
                        id: heading
                        RowLayout {
                            height: chunk.index ? Theme.s16 : Theme.s8
                            SectionTitle { text: chunk.modelData.heading }
                            Item { Layout.fillWidth: true }
                            Act { visible: chunk.modelData.type === "song" && chunk.modelData.count > 0; glyph: "arrow-right"; hint: "Open Liked Songs"; onClicked: win.go("Liked Songs") }
                        }
                    }
                    Component {
                        id: blank
                        StateMessage {
                            height: implicitHeight + Theme.s4
                            art: chunk.modelData.type === "album" ? "disc-3" : "heart"
                            title: chunk.modelData.type === "album" ? "No Alb's yet" : "No liked songs yet"
                            message: chunk.modelData.type === "album" ? "Press Alb on a song to save its album here." : "Press the heart on a song to keep it here."
                            onTriggered: win.focusSearch()
                        }
                    }
                    Component {
                        id: gridRow
                        Row {
                            spacing: Theme.s4
                            height: root.tile + (chunk.modelData.type === "album" ? 108 : 88)
                            Repeater {
                                model: chunk.modelData.entries
                                ReleaseCard {
                                    id: gridTile
                                    required property var modelData
                                    width: root.tile
                                    title: modelData.title
                                    subtitle: modelData.kind === "album" ? modelData.artist : modelData.sub
                                    detail: modelData.kind === "album" ? modelData.sub : ""
                                    cover: modelData.cover
                                    likes: modelData.kind === "liked"
                                    playlist: modelData.kind === "playlist"
                                    songs: likes ? win.library.likes : modelData.data?.songs || []
                                    song: root.entrySong(modelData)
                                    onOpened: root.openEntry(modelData, art)
                                    onPlay: root.playEntry(modelData)
                                    hasTools: playlist || modelData.kind === "song"
                                    tools: [
                                        PlaylistTools { entry: gridTile.modelData; visible: gridTile.playlist },
                                        TrackActions { song: gridTile.song; visible: gridTile.modelData.kind === "song" }
                                    ]
                                }
                            }
                        }
                    }
                    Component {
                        id: listRow
                        Loader {
                            property var entry: chunk.modelData.entries[0]
                            sourceComponent: entry.kind === "song" ? track : collection
                            Component {
                                id: track
                                SongRow { song: entry.data; position: entry.index }
                            }
                            Component {
                                id: collection
                                AbstractButton {
                                    id: line
                                    property bool keyControl: true
                                    height: Theme.s16
                                    Accessible.name: entry.title
                                    hoverEnabled: true
                                    onClicked: root.openEntry(entry, sleeve)
                                    background: Rectangle {
                                        id: lineBg
                                        radius: Theme.rButton
                                        color: line.hovered ? Theme.hover : Theme.clear
                                        border.width: line.visualFocus ? 2 : 0
                                        border.color: Theme.mint
                                        HoverHandler { id: lineHover; cursorShape: Qt.PointingHandCursor }
                                        HoverLight {
                                            anchors.fill: parent
                                            visible: opacity > 0.01
                                            corner: Theme.rButton
                                            strength: 0.36
                                            opacity: line.hovered ? 1 : 0
                                            pointer: Qt.vector2d(lineHover.point.position.x / Math.max(1, lineBg.width), lineHover.point.position.y / Math.max(1, lineBg.height))
                                            Behavior on opacity { NumberAnimation { duration: win.shortMs } }
                                        }
                                    }
                                    contentItem: RowLayout {
                                        spacing: Theme.s3
                                        Art { id: sleeve; visible: entry.kind === "album"; Layout.preferredWidth: Theme.s12; Layout.preferredHeight: Theme.s12; url: visible ? entry.cover : "" }
                                        CollectionArt { visible: entry.kind !== "album"; Layout.preferredWidth: Theme.s12; Layout.preferredHeight: Theme.s12; likes: entry.kind === "liked"; songs: entry.data?.songs || [] }
                                        Ink { Layout.fillWidth: true; text: entry.title; font.bold: true; font.pixelSize: Theme.cardPx }
                                        Ink { Layout.fillWidth: true; text: entry.artist || ""; color: Theme.muted }
                                        Ink { text: entry.sub; numeric: true; color: Theme.muted }
                                        PlaylistTools { entry: chunk.modelData.entries[0]; visible: entry.kind === "playlist" }
                                        Act { glyph: "arrow-right"; hint: "Open " + entry.title; onClicked: root.openEntry(entry, sleeve) }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
    onGridModeChanged: if (win.moving) switchView.restart()
    Connections {
        target: win
        function onMovingChanged() {
            if (!win.moving) {
                switchView.stop();
                scroll.opacity = 1;
                scroll.scale = 1;
            }
        }
    }
    onFilterChanged: scroll.positionViewAtBeginning()
    ParallelAnimation {
        id: switchView
        NumberAnimation { target: scroll; property: "opacity"; from: win.moving ? 0.2 : 1; to: 1; duration: win.moving ? Theme.transitionMs : 0 }
        NumberAnimation { target: scroll; property: "scale"; from: win.moving ? 0.99 : 1; to: 1; duration: win.moving ? Theme.transitionMs : 0 }
    }
    Popup {
        id: sortMenu
        focus: true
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
