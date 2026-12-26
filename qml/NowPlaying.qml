import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Effects

Item {
    id: root
    readonly property alias lyricView: lyricPane
    property int tab: 0
    readonly property bool narrow: width < 960
    readonly property real margin: win.width > 1500 ? Theme.s16 : Theme.s12
    Component.onCompleted: win.nowCover = big
    Component.onDestruction: if (win.nowCover === big) win.nowCover = null
    Arrival { id: arrive; blocks: 3 }

    // The playing cover shines through the open side. It dims behind rows and brightens in focus.
    Echo {
        readonly property real start: Math.round(win.width * (win.width < 1500 ? 0.62 : 0.55))
        x: start - win.gap
        y: -win.bodyTop
        width: win.width - start
        height: win.height
        url: win.now?.cover || ""
        visible: !!win.now
        place: Qt.point(start, 0)
        reach: Math.max(width, height) * 1.06
        tall: 1
        light: (root.tab === 1 ? 0.20 : win.quiet ? 0.95 : root.narrow ? 0.30 : win.width < 1500 ? 0.46 : 0.62) * arrive.of(1)
        Behavior on light { enabled: win.moving && arrive.at > 1000; NumberAnimation { duration: Theme.pageMs * 2 } }
    }
    RowLayout {
        id: top
        width: parent.width - Theme.s3
        height: Theme.titleLine
        spacing: Theme.s3
        opacity: arrive.of(0)
        Act { Layout.leftMargin: -Theme.s2; glyph: "arrow-left"; hint: "Back"; onClicked: win.back() }
        Ink { Layout.fillWidth: true; text: "Now Playing"; font.bold: true; font.pixelSize: Theme.sectionPx }
        Ink {
            visible: root.tab === 1 && win.queue.length > 0
            numeric: true
            color: Theme.muted
            text: win.queue.length + (win.queue.length === 1 ? " track" : " tracks")
        }
        Act { visible: root.tab === 1 && win.queue.length > 0; text: "Manage queue"; glyph: "list-music"; pill: true; onClicked: win.go("Queue") }
        Segments { options: ["Lyrics", "Queue"]; current: root.tab; onPicked: index => root.tab = index }
        Act {
            glyph: "maximize-2"
            text: win.focusMode ? "Exit focus" : "Focus"
            chosen: win.focusMode
            pill: true
            onClicked: win.focusMode = !win.focusMode
        }
    }
    Item {
        id: identity
        opacity: arrive.of(1)
        readonly property real room: root.height - y - Theme.s8
        x: root.narrow ? 0 : Math.max(0, (root.width - 1560) / 2)
        y: top.height + Theme.s6
        width: root.narrow ? root.width : big.width
        height: root.narrow ? big.height : room
        RectangularShadow {
            anchors.fill: big
            radius: big.rounding
            blur: Theme.s16
            offset: Qt.vector2d(0, Theme.s4)
            color: Theme.shadowDeep
            opacity: big.opacity
        }
        Art {
            id: big
            width: Math.round(root.narrow ? Math.max(120, Math.min(168, root.height * 0.27)) : Math.max(200, Math.min(600, root.width * 0.36, identity.room - 148)))
            height: width
            y: root.narrow ? 0 : Math.max(0, Math.round((identity.room - height - meta.height - Theme.s6) / 2))
            url: win.now?.cover || ""
            opacity: win.coverFlying ? 0 : 1
        }
        Column {
            id: meta
            x: root.narrow ? big.width + Theme.s6 : 0
            y: root.narrow ? Math.max(0, (big.height - height) / 2) : big.y + big.height + Theme.s6
            width: root.narrow ? identity.width - x : big.width
            spacing: Theme.s1
            Ink {
                width: parent.width
                text: win.now?.title || "Nothing playing"
                font.pixelSize: Theme.titlePx
                font.bold: true
                font.letterSpacing: -0.5
                maximumLineCount: root.narrow ? 1 : 2
                wrapMode: root.narrow ? Text.NoWrap : Text.Wrap
            }
            Ink {
                width: parent.width
                text: win.now ? [win.now.artist, win.now.album].filter(Boolean).join("  ·  ") : "Choose a song to start listening."
                color: Theme.muted
                font.pixelSize: Theme.cardPx + 1
                HoverHandler { enabled: !!win.now; cursorShape: Qt.PointingHandCursor }
                TapHandler { enabled: !!win.now; onTapped: win.artistPage(win.now.artist, win.now.artist) }
            }
            Item { width: 1; height: Theme.s1 }
            TrackActions { x: -Theme.s2; song: win.now; visible: !!win.now }
            Act { text: "Find songs"; visible: !win.now; glyph: "search"; outlined: true; pill: true; onClicked: win.focusSearch() }
        }
    }
    Item {
        id: panel
        opacity: arrive.of(2)
        x: root.narrow ? 0 : identity.x + identity.width + root.margin
        y: root.narrow ? identity.y + identity.height + Theme.s3 : top.height + Theme.s4
        width: Math.min(root.width - x, root.narrow ? root.width : 900)
        height: root.height - y
        LyricsView {
            id: lyricPane
            anchors.fill: parent
            visible: root.tab === 0
        }
        Item {
            anchors.fill: parent
            visible: root.tab === 1
            EdgeMask { id: fade; view: nextList }
            ListView {
                id: nextList
                anchors.fill: parent
                clip: true
                model: win.queue
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: VBar {}
                layer.enabled: contentHeight > height
                layer.effect: MultiEffect { maskEnabled: true; maskSource: fade; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
                header: Item { width: 1; height: root.narrow ? 0 : Theme.s4 }
                footer: Item { width: 1; height: Theme.s16 }
                delegate: SongRow {
                    required property var modelData
                    required property int index
                    position: index
                    width: nextList.width - Theme.s3
                    queued: true
                    song: modelData
                }
            }
            StateMessage {
                anchors.centerIn: parent
                width: Math.min(parent.width - Theme.s8, 440)
                height: implicitHeight
                visible: !win.queue.length
                centered: true
                art: "list-music"
                title: "Your queue is empty"
                message: "Songs you play or add next wait here."
                action: win.now ? "Find songs" : ""
                onTriggered: win.focusSearch()
            }
        }
    }
}
