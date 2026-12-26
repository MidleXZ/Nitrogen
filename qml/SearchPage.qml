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
    readonly property int heroSize: Math.round(Math.max(188, Math.min(280, win.height * 0.24)))
    readonly property var visibleSongs: filter === 0 ? rest : filter === 1 ? songs : []
    Arrival { id: arrive; blocks: 3 }
    Echo {
        readonly property real start: Math.round(root.width * 0.44)
        readonly property real above: win.bodyTop + scroller.y
        readonly property real tail: spotlight.y + spotlight.height + Theme.s6
        visible: spotlight.visible && scroller.contentY < tail
        x: start
        y: -win.bodyTop - Math.round(scroller.contentY)
        width: win.width - win.gap - start
        height: above + tail
        url: root.best?.cover || ""
        place: Qt.point(win.gap + start, -Math.round(scroller.contentY))
        reach: Math.max(width, height) * 1.04
        light: 0.85 * arrive.of(2)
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
            opacity: arrive.of(0)
            Layout.fillWidth: true
            Layout.rightMargin: Theme.s3
            Layout.preferredHeight: Theme.titleLine
            spacing: Theme.s3
            Act { Layout.leftMargin: -Theme.s2; glyph: "arrow-left"; hint: "Back"; onClicked: win.back() }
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
            opacity: arrive.of(1)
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
            opacity: arrive.of(2)
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentHeight: stack.height + Theme.s16
            Column {
                id: stack
                width: scroller.width - Theme.s3
                spacing: Theme.s8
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
                        height: implicitHeight
                        centered: true
                        art: root.failed ? "audio-lines" : "search"
                        title: root.failed ? "Search couldn’t connect" : "No matches for “" + root.term + "”"
                        message: root.failed ? "Check your connection and try again." : "Check the spelling, or try an artist or album name."
                        glyph: root.failed ? "refresh-cw" : "search"
                        action: root.failed ? "Retry" : "Search again"
                        onTriggered: root.failed ? win.runSearch() : win.focusSearch()
                    }
                }
                Item {
                    id: spotlight
                    visible: root.filter === 0 && !!root.best
                    width: parent.width
                    height: Math.max(root.heroSize, topInfo.implicitHeight + Theme.s4)
                    Art { id: bestArt; height: parent.height; width: height; url: root.best?.cover || "" }
                    Column {
                        id: topInfo
                        x: bestArt.width + Theme.s8
                        width: Math.min(620, parent.width * 0.74 - x)
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: win.height < 800 ? Theme.s1 + 2 : Theme.s2
                        Ink { text: "Top result"; color: Theme.mint; font.bold: true }
                        Ink {
                            width: parent.width
                            text: root.best?.title || ""
                            font.bold: true
                            font.pixelSize: win.height < 800 ? Theme.titlePx : Theme.heroPx
                            font.letterSpacing: -0.8
                            lineHeightMode: Text.FixedHeight
                            lineHeight: win.height < 800 ? Theme.titleLine : Theme.displayLine
                            maximumLineCount: 2
                            wrapMode: Text.Wrap
                        }
                        Ink { width: parent.width; text: root.best?.artist || ""; color: Theme.muted; font.pixelSize: Theme.cardPx }
                        Row {
                            spacing: Theme.s2
                            Act { text: "Play"; glyph: "play"; primary: true; pill: true; height: 44; width: 112; onClicked: win.send("play", root.best) }
                            Act { text: "Artist"; glyph: "mic-vocal"; outlined: true; pill: true; height: 44; onClicked: win.artistPage(root.best.artist, root.best.artist) }
                            TrackActions { song: root.best; anchors.verticalCenter: parent.verticalCenter }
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
                            width: Math.min(stack.width, 1180)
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
