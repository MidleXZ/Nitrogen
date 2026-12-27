import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Suggestions shown under the search bar while the field is focused.
Item {
    id: root
    property string input: ""
    property var songs: []
    property bool busy: false
    property bool failed: false
    readonly property string term: input.trim()
    readonly property var recents: win.recentSearches
    readonly property bool showingRecents: term.length === 0
    readonly property bool live: term.length > 0 && win.results.query === term
    readonly property bool searching: term.length > 0 && (!live || (busy && items.length === 0))
    readonly property var items: build()
    property alias current: list.currentIndex
    onItemsChanged: current = -1
    property int rowHeight: 56
    readonly property int maxRows: 6
    signal activated(var item)
    signal submitted()

    function build() {
        const out = [];
        const q = term.toLowerCase();
        if (!q) {
            for (const r of recents)
                out.push({
                    kind: "recent",
                    title: r,
                    sub: "Recent search"
                });
            return out;
        }
        let recentHits = 0;
        for (const r of recents) {
            if (recentHits >= 2)
                break;
            if (r.toLowerCase().includes(q) && r.toLowerCase() !== q) {
                out.push({
                    kind: "recent",
                    title: r,
                    sub: "Recent search"
                });
                recentHits++;
            }
        }
        if (!live || !songs || !songs.length)
            return out;
        const seenTitle = Object.create(null);
        let songN = 0;
        for (const s of songs) {
            if (songN >= 4)
                break;
            const key = ((s.artist || "") + "\u001f" + (s.title || "")).toLowerCase();
            if (seenTitle[key])
                continue;
            seenTitle[key] = true;
            out.push({
                kind: "song",
                title: s.title,
                sub: s.artist + (s.album ? " · " + s.album : ""),
                cover: s.cover || "",
                song: s
            });
            songN++;
        }
        const seenArtist = Object.create(null);
        let artistN = 0;
        for (const s of songs) {
            if (artistN >= 2)
                break;
            const a = (s.artist || "").trim();
            if (!a)
                continue;
            const k = a.toLowerCase();
            if (seenArtist[k])
                continue;
            seenArtist[k] = true;
            out.push({
                kind: "artist",
                title: a,
                sub: "Artist",
                cover: s.cover || ""
            });
            artistN++;
        }
        const seenAlbum = Object.create(null);
        let albumN = 0;
        for (const s of songs) {
            if (albumN >= 2)
                break;
            const al = (s.album || "").trim();
            if (!al)
                continue;
            const k = (al + "\u001f" + (s.artist || "")).toLowerCase();
            if (seenAlbum[k])
                continue;
            seenAlbum[k] = true;
            out.push({
                kind: "album",
                title: al,
                sub: "Album · " + s.artist,
                cover: s.cover || "",
                song: s
            });
            albumN++;
        }
        return out;
    }
    function move(step) {
        if (!items.length)
            return;
        if (step > 0)
            current = current >= items.length - 1 ? 0 : current + 1;
        else
            current = current <= 0 ? items.length - 1 : current - 1;
        list.positionViewAtIndex(current, ListView.Contain);
    }
    function activate(i) {
        if (i < 0 || i >= items.length)
            return;
        current = i;
        root.activated(items[i]);
    }
    function iconFor(item) {
        if (!item)
            return "search";
        return item.kind === "recent" ? "history" : item.kind === "artist" ? "mic-vocal" : item.kind === "album" ? "disc-3" : "music";
    }
    function labelFor(item) {
        if (!item)
            return "";
        return item.kind === "recent" ? "Recent" : item.kind === "song" ? "Song" : item.kind === "artist" ? "Artist" : "Album";
    }
    height: Theme.s4 + (showingRecents && items.length > 0 ? 34 : 0) + (items.length > 0 ? Math.min(items.length, maxRows) * rowHeight : 64) + (showingRecents ? 0 : 48)
    visible: false

    Panel {
        anchors.fill: parent
        color: Theme.overlay
        borderColor: Theme.edge
        borderRadius: Theme.rCard
        blurAmount: 0.55
    }
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Theme.s2
        spacing: 0
        RowLayout {
            visible: root.showingRecents && root.items.length > 0
            Layout.fillWidth: true
            Layout.preferredHeight: 34
            Layout.leftMargin: Theme.s3
            Layout.rightMargin: Theme.s1
            spacing: Theme.s2
            Ink {
                text: "Recent searches"
                color: Theme.muted
                font.pixelSize: Theme.smallPx
                font.bold: true
                Layout.fillWidth: true
            }
            Act {
                text: "Clear"
                bare: true
                keyControl: false
                hint: "Clear recent searches"
                onClicked: win.clearRecent()
            }
        }
        ListView {
            id: list
            visible: root.items.length > 0
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(root.items.length, root.maxRows) * root.rowHeight
            currentIndex: -1
            clip: true
            spacing: 0
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: VBar {}
            model: root.items
            onCountChanged: currentIndex = -1
            delegate: Rectangle {
                id: row
                required property var modelData
                required property int index
                width: list.width - 10
                height: root.rowHeight
                radius: Theme.rButton
                color: index === list.currentIndex ? Theme.selected : rowHover.hovered ? Theme.hover : Theme.clear
                Behavior on color {
                    ColorAnimation {
                        duration: win.shortMs
                    }
                }
                HoverHandler {
                    id: rowHover
                    onHoveredChanged: if (hovered)
                        list.currentIndex = index;
                }
                TapHandler {
                    onTapped: root.activate(row.index)
                }
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Theme.s2
                    anchors.rightMargin: Theme.s3
                    spacing: Theme.s3
                    Item {
                        Layout.preferredWidth: 36
                        Layout.preferredHeight: 36
                        Art {
                            anchors.fill: parent
                            visible: !!row.modelData.cover
                            url: row.modelData.cover || ""
                            rounding: row.modelData.kind === "artist" ? 18 : Theme.rSmall
                        }
                        Rectangle {
                            anchors.fill: parent
                            visible: !row.modelData.cover
                            radius: row.modelData.kind === "artist" ? 18 : Theme.rButton
                            color: Theme.inset
                            Image {
                                anchors.centerIn: parent
                                width: 18
                                height: 18
                                sourceSize: Qt.size(36, 36)
                                source: "qrc:/icons/" + root.iconFor(row.modelData) + ".svg"
                            }
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        Ink {
                            Layout.fillWidth: true
                            text: row.modelData.title
                            font.bold: true
                            font.pixelSize: Theme.bodyPx + 1
                        }
                        Ink {
                            Layout.fillWidth: true
                            text: row.modelData.sub
                            color: Theme.muted
                            font.pixelSize: Theme.smallPx
                        }
                    }
                    Ink {
                        text: root.labelFor(row.modelData)
                        color: Theme.muted
                        font.pixelSize: Theme.smallPx
                        font.bold: true
                    }
                }
            }
        }
        Item {
            visible: root.items.length === 0
            Layout.fillWidth: true
            Layout.preferredHeight: 64
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Theme.s2
                anchors.rightMargin: Theme.s3
                spacing: Theme.s3
                Item {
                    Layout.preferredWidth: 36
                    Layout.preferredHeight: 36
                    Rectangle {
                        anchors.fill: parent
                        radius: Theme.rButton
                        color: Theme.inset
                    }
                    Image {
                        anchors.centerIn: parent
                        width: 18
                        height: 18
                        sourceSize: Qt.size(36, 36)
                        source: "qrc:/icons/" + (root.showingRecents ? "history" : root.searching ? "search" : root.failed ? "refresh-cw" : "search") + ".svg"
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    Ink {
                        Layout.fillWidth: true
                        font.bold: true
                        text: root.showingRecents ? "Search songs, artists or albums" : root.searching ? "Looking for “" + root.term + "”…" : root.failed ? "Couldn't load suggestions" : "No suggestions for “" + root.term + "”"
                    }
                    Ink {
                        Layout.fillWidth: true
                        color: Theme.muted
                        font.pixelSize: Theme.smallPx
                        text: root.showingRecents ? "Type to see suggestions, or pick a recent search." : root.searching ? "Results appear as they arrive." : root.failed ? "Press Enter to retry." : "Press Enter to search anyway."
                    }
                }
                Skeleton {
                    visible: root.searching && !root.showingRecents
                    Layout.preferredWidth: 54
                    Layout.preferredHeight: 10
                    rounding: 5
                }
            }
        }
        Item {
            visible: !root.showingRecents
            Layout.fillWidth: true
            Layout.preferredHeight: 48
            Rectangle {
                anchors.fill: parent
                anchors.topMargin: Theme.s2
                radius: Theme.rButton
                color: goHover.hovered ? Theme.hover : Theme.clear
                Behavior on color {
                    ColorAnimation {
                        duration: win.shortMs
                    }
                }
                HoverHandler {
                    id: goHover
                    cursorShape: Qt.PointingHandCursor
                }
                TapHandler {
                    onTapped: root.submitted()
                }
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Theme.s2
                    anchors.rightMargin: Theme.s3
                    spacing: Theme.s3
                    Rectangle {
                        Layout.preferredWidth: 36
                        Layout.preferredHeight: 36
                        radius: Theme.rButton
                        color: Theme.primary
                        Image {
                            anchors.centerIn: parent
                            width: 18
                            height: 18
                            source: "qrc:/icons/search.svg"
                            sourceSize: Qt.size(36, 36)
                        }
                    }
                    Ink {
                        Layout.fillWidth: true
                        text: "See all results for “" + root.term + "”"
                        font.bold: true
                    }
                    Ink {
                        text: "Enter"
                        color: Theme.muted
                        font.pixelSize: Theme.smallPx
                        font.bold: true
                    }
                }
            }
        }
    }
}
