import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts

// Search results: top result, then Songs, Artists and Albums, with skeleton, empty and error states.
Item {
    id: root
    property alias view: scroller
    readonly property string term: win.query || ""
    readonly property bool matched: term.length > 0 && win.results.query === term
    readonly property var songs: matched ? (win.results.songs || []) : []
    readonly property bool pending: matched && !!win.results.busy && songs.length === 0
    readonly property bool waiting: !matched || pending
    readonly property bool failed: matched && !waiting && !!win.results.failed && songs.length === 0
    readonly property bool empty: matched && !waiting && !failed && songs.length === 0
    readonly property var best: matched && songs.length > 0 ? songs[0] : null
    readonly property var rest: matched && songs.length > 1 ? songs.slice(1) : []
    readonly property var artists: groupArtists(songs)
    readonly property var albums: groupAlbums(songs)

    function groupArtists(list) {
        const seen = Object.create(null);
        const out = [];
        for (const s of list || []) {
            const name = (s.artist || "").trim();
            if (!name)
                continue;
            const key = name.toLowerCase();
            if (seen[key]) {
                seen[key].count++;
                continue;
            }
            const entry = {
                name: name,
                cover: s.cover || "",
                count: 1
            };
            seen[key] = entry;
            out.push(entry);
        }
        return out;
    }
    function groupAlbums(list) {
        const seen = Object.create(null);
        const out = [];
        for (const s of list || []) {
            const name = (s.album || "").trim();
            if (!name)
                continue;
            const key = (name + "\u001f" + (s.artist || "")).toLowerCase();
            if (seen[key])
                continue;
            seen[key] = true;
            out.push({
                name: name,
                artist: s.artist || "",
                cover: s.cover || "",
                song: s
            });
        }
        return out;
    }
    property int filter: 0
    readonly property int heroSize: win.height < 800 ? 188 : 216
    readonly property var visibleSongs: filter === 0 ? rest : filter === 1 ? songs : []
    readonly property var blocks: [headRow, chipsRow, scroller]
    function settleBlocks() {
        enter.stop();
        for (const block of blocks)
            if (block)
                block.opacity = 1;
    }
    Connections {
        target: win
        function onMovingChanged() { if (!win.moving) root.settleBlocks(); }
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
        SequentialAnimation { PauseAnimation { duration: 0 } NumberAnimation { target: headRow; property: "opacity"; from: 0; to: 1; duration: Theme.transitionMs; easing.type: Easing.OutCubic } }
        SequentialAnimation { PauseAnimation { duration: Theme.staggerMs } NumberAnimation { target: chipsRow; property: "opacity"; from: 0; to: 1; duration: Theme.transitionMs; easing.type: Easing.OutCubic } }
        SequentialAnimation { PauseAnimation { duration: Theme.staggerMs * 2 } NumberAnimation { target: scroller; property: "opacity"; from: 0; to: 1; duration: Theme.transitionMs; easing.type: Easing.OutCubic } }
    }
    onTermChanged: {
        filter = 0
        scroller.contentY = 0
    }
    onFilterChanged: scroller.contentY = 0
    component ResultsGrid: Grid {
        id: grid
        required property var entries
        property bool performers: false
        width: parent.width
        spacing: Theme.s4
        columns: Theme.columns(width)
        Repeater {
            model: grid.entries
            ReleaseCard {
                id: cell
                required property var modelData
                width: (grid.width + Theme.s4) / grid.columns - Theme.s4
                artist: grid.performers
                cover: modelData.cover
                title: modelData.name
                subtitle: artist ? modelData.count + (modelData.count === 1 ? " song" : " songs") : modelData.artist
                song: modelData.song || null
                onOpened: artist ? win.artistPage(title, title) : win.openSearchAlbum(song, title)
                onPlay: artist ? opened() : win.send("play", song)
            }
        }
    }
    ColumnLayout {
        anchors.fill: parent
        spacing: Theme.s4
        RowLayout {
            id: headRow
            Layout.fillWidth: true
            spacing: Theme.s3
            Act { glyph: "arrow-left"; hint: "Back"; onClicked: win.back() }
            Ink {
                Layout.fillWidth: true
                font.pixelSize: Theme.titlePx
                font.bold: true
                text: root.term || "Search"
            }
            Act { text: "Play all"; glyph: "play"; primary: true; pill: true; visible: root.songs.length > 0; onClicked: win.send("queue", root.songs) }
            Act { glyph: "search"; hint: "Edit search"; onClicked: win.focusSearch() }
        }
        Row {
            id: chipsRow
            spacing: Theme.s2
            visible: root.songs.length > 0
            Repeater {
                model: ["All", "Songs", "Artists", "Albums"]
                Act {
                    required property string modelData
                    required property int index
                    text: modelData
                    pill: true
                    chosen: root.filter === index
                    outlined: !chosen
                    enabled: index < 2 || (index === 2 ? root.artists.length : root.albums.length) > 0
                    onClicked: root.filter = index
                }
            }
        }
        ScrollPage {
            id: scroller
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentHeight: stack.height + Theme.s16
            Column {
                id: stack
                width: scroller.width - Theme.s3
                spacing: Theme.s6
                Column {
                    width: parent.width
                    visible: root.waiting
                    spacing: Theme.s4
                    Item {
                        width: parent.width
                        height: root.heroSize
                        Row {
                            spacing: Theme.s6
                            Skeleton { width: root.heroSize; height: root.heroSize; radius: Theme.rCard }
                            Column {
                                y: (root.heroSize - height) / 2
                                width: Math.max(160, stack.width - root.heroSize - Theme.s6 - Theme.s3)
                                spacing: Theme.s3
                                Skeleton { width: parent.width * 0.28; height: 14; radius: 7 }
                                Skeleton { width: parent.width * 0.72; height: 28; radius: 9 }
                                Skeleton { width: parent.width * 0.34; height: 14; radius: 7 }
                                Row {
                                    spacing: Theme.s2
                                    Skeleton { width: 86; height: 36; radius: Theme.rButton }
                                    Skeleton { width: 36; height: 36; radius: Theme.rButton }
                                    Skeleton { width: 36; height: 36; radius: Theme.rButton }
                                }
                            }
                        }
                    }
                    Skeleton {
                        width: 132
                        height: 22
                        radius: 8
                    }
                    Repeater {
                        model: 4
                        Item {
                            width: stack.width
                            height: 48
                            Row {
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: Theme.s3
                                Skeleton { width: 44; height: 44; radius: Theme.rSmall }
                                Column {
                                    y: (44 - height) / 2
                                    spacing: 6
                                    Skeleton { width: 240; height: 15; radius: 7 }
                                    Skeleton { width: 110; height: 12; radius: 6 }
                                }
                                Skeleton {
                                    visible: stack.width > 740
                                    y: (44 - height) / 2
                                    width: 150
                                    height: 12
                                    radius: 6
                                }
                            }
                        }
                    }
                }
                Item {
                    visible: root.empty || root.failed
                    width: parent.width
                    height: Math.max(240, scroller.height - Theme.s12)
                    StateMessage {
                        anchors.centerIn: parent
                        width: Math.min(parent.width, 620)
                        message: root.failed ? "Search couldn’t connect. Check your connection and retry." : "No matches for “" + root.term + "”. Try another song or artist."
                        glyph: root.failed ? "refresh-cw" : "search"
                        action: root.failed ? "Retry" : "Search again"
                        onTriggered: root.failed ? win.runSearch() : win.focusSearch()
                    }
                }
                Item {
                    visible: root.filter === 0 && !!root.best
                    width: parent.width
                    height: Math.max(root.heroSize, topInfo.implicitHeight + Theme.s4)
                    Matrix { anchors.right: parent.right; width: parent.width * 0.35; height: parent.height }
                    Art { id: bestArt; height: parent.height; width: height; url: root.best?.cover || "" }
                    Column {
                        id: topInfo
                        x: bestArt.width + Theme.s6
                        width: Math.min(740, parent.width * 0.71 - x)
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: win.height < 800 ? Theme.s1 + 2 : Theme.s2
                        Ink { text: "Top result"; color: Theme.mint; font.bold: true }
                        Ink {
                            width: parent.width
                            text: root.best?.title || ""
                            font.bold: true
                            font.pixelSize: win.height < 800 ? Theme.sectionLine : Theme.titlePx
                            maximumLineCount: 2
                            wrapMode: Text.Wrap
                        }
                        Ink { width: parent.width; text: root.best?.artist || ""; color: Theme.muted; font.pixelSize: Theme.cardPx }
                        Row {
                            spacing: Theme.s2
                            Act { text: "Play"; glyph: "play"; primary: true; pill: true; onClicked: win.send("play", root.best) }
                            Act { text: "Artist"; glyph: "mic-vocal"; onClicked: win.artistPage(root.best.artist, root.best.artist) }
                            TrackActions { song: root.best }
                        }
                    }
                }
                Column {
                    width: parent.width
                    visible: root.visibleSongs.length > 0
                    spacing: Theme.s1
                    SectionTitle { text: "Songs" }
                    Repeater {
                        model: root.visibleSongs
                        SongRow {
                            required property int index
                            required property var modelData
                            width: stack.width
                            position: index
                            song: modelData
                            entrance: true
                            entranceIndex: index
                        }
                    }
                }
                Column {
                    width: parent.width
                    visible: (root.filter === 0 || root.filter === 2) && root.artists.length
                    spacing: Theme.s2
                    SectionTitle { text: "Artists" }
                    ResultsGrid { entries: parent.visible ? root.artists : []; performers: true }
                }
                Column {
                    width: parent.width
                    visible: (root.filter === 0 || root.filter === 3) && root.albums.length
                    spacing: Theme.s2
                    SectionTitle { text: "Albums" }
                    ResultsGrid { entries: parent.visible ? root.albums : [] }
                }
            }
        }
    }
}
