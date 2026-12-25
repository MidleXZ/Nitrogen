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
    readonly property int gridCols: grid.width >= 760 ? 3 : grid.width >= 500 ? 2 : 1

    function groupArtists(list) {
        const seen = {};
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
        const seen = {};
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
    function openResult(entry, cover) {
        if (!entry)
            return;
        const saved = win.library.albums.find(a => a.name === entry.name && (a.songs[0]?.artist || a.all[0]?.artist || "") === entry.artist) || win.library.albums.find(a => a.name === entry.name);
        if (saved)
            win.openAlbum(saved, cover && cover.loaded ? cover : null);
        else
            win.albumFor(entry.song);
    }
    Connections {
        target: win
        function onQueryChanged() {
            scroller.contentY = 0;
        }
    }
    ColumnLayout {
        anchors.fill: parent
        spacing: Theme.s4
        // Fixed header
        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.s3
            Act {
                glyph: "arrow-left"
                hint: "Back"
                onClicked: win.back()
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                Ink {
                    Layout.fillWidth: true
                    font.pixelSize: Theme.titlePx
                    font.bold: true
                    text: root.term.length ? "Results for “" + root.term + "”" : "Search"
                }
                Ink {
                    Layout.fillWidth: true
                    color: Theme.muted
                    font.pixelSize: Theme.smallPx
                    text: {
                        if (root.waiting)
                            return "Searching…";
                        if (root.failed)
                            return "Couldn't load results.";
                        if (root.empty)
                            return "No results.";
                        return root.songs.length + (root.songs.length === 1 ? " song" : " songs") + "  ·  " + root.artists.length + (root.artists.length === 1 ? " artist" : " artists") + "  ·  " + root.albums.length + (root.albums.length === 1 ? " album" : " albums");
                    }
                }
            }
            Act {
                visible: root.songs.length > 0
                text: "Play all"
                glyph: "play"
                primary: true
                implicitHeight: 40
                hint: "Play all songs in these results"
                onClicked: win.send("queue", root.songs)
            }
            Act {
                visible: root.songs.length > 0
                glyph: "search"
                hint: "Search again"
                onClicked: win.focusSearch()
            }
        }
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            // Skeleton loading
            ColumnLayout {
                anchors.fill: parent
                visible: root.waiting
                spacing: Theme.s3
                Card {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 204
                    radius: Theme.rPanel
                    Row {
                        anchors.fill: parent
                        anchors.margins: Theme.s4
                        spacing: Theme.s6
                        Skeleton {
                            width: 172
                            height: 172
                            radius: Theme.rCard
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: Theme.s3
                            Skeleton {
                                width: 110
                                height: 11
                                radius: 5
                            }
                            Skeleton {
                                width: 320
                                height: 28
                                radius: 9
                            }
                            Skeleton {
                                width: 220
                                height: 14
                                radius: 7
                            }
                            Skeleton {
                                width: 180
                                height: 40
                                radius: Theme.rButton
                            }
                        }
                    }
                }
                Repeater {
                    model: 5
                    Rectangle {
                        required property int index
                        Layout.fillWidth: true
                        Layout.preferredHeight: 64
                        radius: Theme.rButton
                        color: Theme.inset
                        Row {
                            anchors.fill: parent
                            anchors.margins: Theme.s2
                            spacing: Theme.s3
                            Skeleton {
                                width: 48
                                height: 48
                                radius: Theme.rButton
                            }
                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: Theme.s2
                                Skeleton {
                                    width: 240 + (index % 3) * 60
                                    height: 14
                                    radius: 7
                                }
                                Skeleton {
                                    width: 140
                                    height: 11
                                    radius: 5
                                }
                            }
                        }
                    }
                }
            }
            // Error state
            Card {
                anchors.centerIn: parent
                width: Math.min(parent.width - Theme.s8, 560)
                height: 196
                radius: Theme.rPanel
                visible: root.failed
                Column {
                    anchors.centerIn: parent
                    width: parent.width - Theme.s8
                    spacing: Theme.s3
                    Row {
                        spacing: Theme.s2
                        Image {
                            source: "qrc:/icons/refresh-cw.svg"
                            sourceSize: Qt.size(44, 44)
                            width: 22
                            height: 22
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Ink {
                            text: "Couldn't load results"
                            font.pixelSize: Theme.sectionPx
                            font.bold: true
                        }
                    }
                    Ink {
                        width: parent.width
                        text: "Check your connection and try again. Your search text is kept."
                        color: Theme.muted
                        wrapMode: Text.WordWrap
                        elide: Text.ElideNone
                    }
                    Row {
                        spacing: Theme.s3
                        Act {
                            text: "Retry"
                            glyph: "refresh-cw"
                            primary: true
                            implicitHeight: 40
                            onClicked: win.send("search", win.query)
                        }
                        Act {
                            text: "Edit search"
                            glyph: "search"
                            outlined: true
                            implicitHeight: 40
                            onClicked: win.focusSearch()
                        }
                    }
                }
            }
            // Empty state
            Card {
                anchors.centerIn: parent
                width: Math.min(parent.width - Theme.s8, 560)
                height: 196
                radius: Theme.rPanel
                visible: root.empty
                Column {
                    anchors.centerIn: parent
                    width: parent.width - Theme.s8
                    spacing: Theme.s3
                    Ink {
                        width: parent.width
                        text: "No results for “" + root.term + "”"
                        font.pixelSize: Theme.sectionPx
                        font.bold: true
                    }
                    Ink {
                        width: parent.width
                        text: "Check the spelling, or try a song, artist or album name."
                        color: Theme.muted
                        wrapMode: Text.WordWrap
                        elide: Text.ElideNone
                    }
                    Row {
                        spacing: Theme.s3
                        Act {
                            text: "Retry"
                            glyph: "refresh-cw"
                            primary: true
                            implicitHeight: 40
                            onClicked: win.send("search", win.query)
                        }
                        Act {
                            text: "Search again"
                            glyph: "search"
                            outlined: true
                            implicitHeight: 40
                            onClicked: win.focusSearch()
                        }
                    }
                }
            }
            // Results
            Flickable {
                id: scroller
                anchors.fill: parent
                visible: root.matched && root.songs.length > 0
                clip: true
                layer.enabled: visible && contentHeight > height + 1
                layer.effect: MultiEffect {
                    maskEnabled: true
                    maskSource: searchMask
                    maskThresholdMin: 0.5
                    maskSpreadAtMin: 1
                }
                contentWidth: width
                contentHeight: col.implicitHeight + Theme.s8
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: VBar {}
                ColumnLayout {
                    id: col
                    width: scroller.width - 14
                    spacing: Theme.s6
                    // Top result
                    ColumnLayout {
                        Layout.fillWidth: true
                        visible: !!root.best
                        spacing: Theme.s3
                        Ink {
                            text: "Top result"
                            font.pixelSize: Theme.sectionPx
                            font.bold: true
                        }
                        Card {
                            id: topCard
                            Layout.fillWidth: true
                            Layout.preferredHeight: 204
                            radius: Theme.rPanel
                            borderColor: topHover.hovered ? Theme.edgeStrong : Theme.clear
                            topColor: topHover.hovered ? Qt.rgba(Theme.edge.r, Theme.edge.g, Theme.edge.b, 0.14) : Theme.raisedTop
                            HoverHandler {
                                id: topHover
                            }
                            TapHandler {
                                acceptedButtons: Qt.RightButton
                                onTapped: (eventPoint) => {
                                    if (root.best)
                                        win.showSongMenu(root.best, eventPoint.scenePosition.x, eventPoint.scenePosition.y);
                                }
                            }
                            Item {
                                anchors.fill: parent
                                anchors.margins: Theme.s4
                                Art {
                                    id: topArt
                                    width: 172
                                    height: 172
                                    anchors.verticalCenter: parent.verticalCenter
                                    rounding: Theme.rCard
                                    url: root.best?.cover || ""
                                    pattern: 0
                                }
                                Column {
                                    anchors.left: topArt.right
                                    anchors.leftMargin: Theme.s6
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
                                            text: "TOP RESULT"
                                            color: Theme.mint
                                            font.pixelSize: Theme.smallPx
                                            font.bold: true
                                            font.letterSpacing: 1.2
                                        }
                                    }
                                    Ink {
                                        width: parent.width
                                        text: root.best?.title || ""
                                        font.pixelSize: 28
                                        font.bold: true
                                    }
                                    RowLayout {
                                        id: topMeta
                                        width: parent.width
                                        spacing: Theme.s2
                                        Ink {
                                            Layout.maximumWidth: 220
                                            text: root.best?.artist || ""
                                            color: Theme.muted
                                            font.pixelSize: Theme.cardPx
                                            font.bold: true
                                            TapHandler {
                                                onTapped: if (root.best)
                                                    win.artistPage(root.best.artist, root.best.artist)
                                            }
                                            HoverHandler {
                                                cursorShape: Qt.PointingHandCursor
                                            }
                                        }
                                        Ink {
                                            visible: !!root.best?.album
                                            text: "·"
                                            color: Theme.muted
                                            font.pixelSize: Theme.cardPx
                                        }
                                        Ink {
                                            Layout.fillWidth: true
                                            visible: !!root.best?.album
                                            text: root.best?.album || ""
                                            color: Theme.muted
                                            font.pixelSize: Theme.smallPx
                                        }
                                    }
                                    Item {
                                        width: 1
                                        height: Theme.s1
                                    }
                                    Row {
                                        spacing: Theme.s2
                                        Act {
                                            text: "Play"
                                            glyph: "play"
                                            primary: true
                                            implicitHeight: 42
                                            onClicked: if (root.best)
                                                win.send("play", root.best)
                                        }
                                        Act {
                                            text: "Artist"
                                            glyph: "mic-vocal"
                                            outlined: true
                                            implicitHeight: 42
                                            onClicked: if (root.best)
                                                win.artistPage(root.best.artist, root.best.artist)
                                        }
                                        Item {
                                            width: 1
                                            height: 42
                                        }
                                        TrackActions {
                                            anchors.verticalCenter: parent.verticalCenter
                                            song: root.best
                                        }
                                    }
                                }
                            }
                        }
                    }
                    // Songs
                    ColumnLayout {
                        Layout.fillWidth: true
                        visible: root.rest.length > 0
                        spacing: Theme.s3
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Theme.s2
                            Ink {
                                text: "Songs"
                                font.pixelSize: Theme.sectionPx
                                font.bold: true
                            }
                            Ink {
                                text: root.rest.length + (root.rest.length === 1 ? " song" : " songs")
                                color: Theme.muted
                                font.pixelSize: Theme.smallPx
                                Layout.fillWidth: true
                            }
                        }
                        Column {
                            Layout.fillWidth: true
                            spacing: Theme.s2
                            Repeater {
                                model: root.rest
                                Rectangle {
                                    id: songRow
                                    required property var modelData
                                    required property int index
                                    width: col.width
                                    height: 64
                                    radius: Theme.rButton
                                    color: songHover.hovered ? Theme.inset : Theme.clear
                                    border.width: 0
                                    Behavior on color {
                                        ColorAnimation {
                                            duration: win.shortMs
                                        }
                                    }
                                    HoverHandler {
                                        id: songHover
                                    }
                                    TapHandler {
                                        acceptedButtons: Qt.RightButton
                                        onTapped: (eventPoint) => win.showSongMenu(songRow.modelData, eventPoint.scenePosition.x, eventPoint.scenePosition.y)
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        onClicked: win.send("play", songRow.modelData)
                                    }
                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: Theme.s2
                                        anchors.rightMargin: Theme.s2
                                        spacing: Theme.s3
                                        Art {
                                            Layout.preferredWidth: 46
                                            Layout.preferredHeight: 46
                                            rounding: Theme.rButton
                                            url: songRow.modelData.cover || ""
                                            pattern: songRow.index + 1
                                        }
                                        Act {
                                            glyph: "play"
                                            hint: "Play " + songRow.modelData.title
                                            onClicked: win.send("play", songRow.modelData)
                                        }
                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 0
                                            Ink {
                                                Layout.fillWidth: true
                                                text: songRow.modelData.title
                                                font.pixelSize: Theme.cardPx
                                                font.bold: true
                                                color: win.now?.id === songRow.modelData.id ? win.accent : Theme.ink
                                            }
                                            Ink {
                                                Layout.fillWidth: true
                                                text: songRow.modelData.artist
                                                color: Theme.muted
                                                font.pixelSize: Theme.smallPx
                                            }
                                        }
                                        Ink {
                                            Layout.preferredWidth: Math.min(190, col.width * 0.2)
                                            visible: col.width > 640
                                            text: songRow.modelData.album || ""
                                            color: Theme.muted
                                            font.pixelSize: Theme.smallPx
                                        }
                                        Ink {
                                            text: songRow.modelData.duration ? win.time(songRow.modelData.duration / 1000) : ""
                                            numeric: true
                                            color: Theme.muted
                                            font.pixelSize: Theme.smallPx
                                        }
                                        TrackActions {
                                            song: songRow.modelData
                                        }
                                        Act {
                                            id: songMore
                                            glyph: "ellipsis"
                                            hint: "More actions"
                                            onClicked: {
                                                const p = songMore.mapToItem(Overlay.overlay, songMore.width, songMore.height);
                                                win.showSongMenu(songRow.modelData, p.x, p.y);
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                    // Artists
                    ColumnLayout {
                        Layout.fillWidth: true
                        visible: root.artists.length > 0
                        spacing: Theme.s3
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Theme.s2
                            Ink {
                                text: "Artists"
                                font.pixelSize: Theme.sectionPx
                                font.bold: true
                            }
                            Ink {
                                text: root.artists.length + (root.artists.length === 1 ? " artist" : " artists")
                                color: Theme.muted
                                font.pixelSize: Theme.smallPx
                                Layout.fillWidth: true
                            }
                        }
                        Grid {
                            id: grid
                            Layout.fillWidth: true
                            columns: root.gridCols
                            columnSpacing: Theme.s4
                            rowSpacing: Theme.s3
                            Repeater {
                                model: root.artists
                                Card {
                                    id: artistCard
                                    required property var modelData
                                    required property int index
                                    property bool hot: artistHover.hovered || artistOpen.hovered || artistOpen.activeFocus
                                    width: (grid.width - (grid.columns - 1) * grid.columnSpacing) / grid.columns
                                    height: 84
                                    radius: Theme.rCard
                                    borderColor: artistCard.hot ? Theme.edgeStrong : Theme.clear
                                    topColor: artistCard.hot ? Qt.rgba(Theme.edge.r, Theme.edge.g, Theme.edge.b, 0.14) : Theme.raisedTop
                                    HoverHandler {
                                        id: artistHover
                                        cursorShape: Qt.PointingHandCursor
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        onClicked: win.artistPage(artistCard.modelData.name, artistCard.modelData.name)
                                    }
                                    Row {
                                        anchors.fill: parent
                                        anchors.leftMargin: Theme.s3
                                        anchors.rightMargin: Theme.s2
                                        spacing: Theme.s3
                                        Art {
                                            width: 60
                                            height: 60
                                            anchors.verticalCenter: parent.verticalCenter
                                            rounding: 30
                                            url: artistCard.modelData.cover || ""
                                            pattern: artistCard.index
                                        }
                                        Column {
                                            width: parent.width - 60 - Theme.s3 - 44 - Theme.s3
                                            anchors.verticalCenter: parent.verticalCenter
                                            spacing: 1
                                            Ink {
                                                width: parent.width
                                                text: artistCard.modelData.name
                                                font.pixelSize: Theme.cardPx
                                                font.bold: true
                                            }
                                            Ink {
                                                width: parent.width
                                                text: "Artist  ·  " + artistCard.modelData.count + (artistCard.modelData.count === 1 ? " song" : " songs")
                                                color: Theme.muted
                                                font.pixelSize: Theme.smallPx
                                            }
                                        }
                                        Act {
                                            id: artistOpen
                                            anchors.verticalCenter: parent.verticalCenter
                                            glyph: "arrow-right"
                                            hint: "Open " + artistCard.modelData.name
                                            onClicked: win.artistPage(artistCard.modelData.name, artistCard.modelData.name)
                                        }
                                    }
                                }
                            }
                        }
                    }
                    // Albums
                    ColumnLayout {
                        Layout.fillWidth: true
                        visible: root.albums.length > 0
                        spacing: Theme.s3
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Theme.s2
                            Ink {
                                text: "Albums"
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
                            id: albumGrid
                            Layout.fillWidth: true
                            columns: root.gridCols
                            columnSpacing: Theme.s4
                            rowSpacing: Theme.s3
                            Repeater {
                                model: root.albums
                                Card {
                                    id: albumCard
                                    required property var modelData
                                    required property int index
                                    property bool hot: albumHover.hovered || albumOpen.hovered || albumOpen.activeFocus
                                    width: (albumGrid.width - (albumGrid.columns - 1) * albumGrid.columnSpacing) / albumGrid.columns
                                    height: 92
                                    radius: Theme.rCard
                                    borderColor: albumCard.hot ? Theme.edgeStrong : Theme.clear
                                    topColor: albumCard.hot ? Qt.rgba(Theme.edge.r, Theme.edge.g, Theme.edge.b, 0.14) : Theme.raisedTop
                                    HoverHandler {
                                        id: albumHover
                                        cursorShape: Qt.PointingHandCursor
                                    }
                                    TapHandler {
                                        acceptedButtons: Qt.RightButton
                                        onTapped: (eventPoint) => win.showSongMenu(albumCard.modelData.song, eventPoint.scenePosition.x, eventPoint.scenePosition.y)
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        onClicked: root.openResult(albumCard.modelData, albumArt)
                                    }
                                    Row {
                                        anchors.fill: parent
                                        anchors.leftMargin: Theme.s3
                                        anchors.rightMargin: Theme.s2
                                        spacing: Theme.s3
                                        Art {
                                            id: albumArt
                                            width: 68
                                            height: 68
                                            anchors.verticalCenter: parent.verticalCenter
                                            rounding: Theme.rButton
                                            url: albumCard.modelData.cover || ""
                                            pattern: albumCard.index + 2
                                        }
                                        Column {
                                            width: parent.width - 68 - Theme.s3 - 44 - Theme.s3
                                            anchors.verticalCenter: parent.verticalCenter
                                            spacing: 1
                                            Ink {
                                                width: parent.width
                                                text: albumCard.modelData.name
                                                font.pixelSize: Theme.cardPx
                                                font.bold: true
                                            }
                                            Ink {
                                                width: parent.width
                                                text: albumCard.modelData.artist
                                                color: Theme.muted
                                                font.pixelSize: Theme.smallPx
                                            }
                                        }
                                        Act {
                                            id: albumOpen
                                            anchors.verticalCenter: parent.verticalCenter
                                            glyph: "arrow-right"
                                            hint: "Open " + albumCard.modelData.name
                                            onClicked: root.openResult(albumCard.modelData, albumArt)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
            Rectangle {
                id: searchMask
                anchors.fill: parent
                visible: false
                layer.enabled: true
                gradient: Gradient {
                    GradientStop {
                        position: 0
                        color: scroller.atYBeginning ? "#ffffff" : "transparent"
                    }
                    GradientStop {
                        position: 0.08
                        color: "#ffffff"
                    }
                    GradientStop {
                        position: 1 - Math.min(0.5, Theme.s6 / Math.max(1, searchMask.height))
                        color: "#ffffff"
                    }
                    GradientStop {
                        position: 1
                        color: scroller.atYEnd ? "#ffffff" : "transparent"
                    }
                }
            }
        }
    }
}
