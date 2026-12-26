import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Effects

Item {
    id: root
    readonly property alias lyricView: lyricPane
    property int tab: 0
    readonly property bool narrow: width < 960
    readonly property var blocks: [top, identity, panel]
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
        win.nowCover = big;
        if (!win.moving)
            return;
        for (const block of blocks)
            if (block)
                block.opacity = 0;
        enter.start();
    }
    Component.onDestruction: if (win.nowCover === big) win.nowCover = null
    ParallelAnimation {
        id: enter
        SequentialAnimation { PauseAnimation { duration: 0 } NumberAnimation { target: top; property: "opacity"; from: 0; to: 1; duration: Theme.transitionMs; easing.type: Easing.OutCubic } }
        SequentialAnimation { PauseAnimation { duration: Theme.staggerMs } NumberAnimation { target: identity; property: "opacity"; from: 0; to: 1; duration: Theme.transitionMs; easing.type: Easing.OutCubic } }
        SequentialAnimation { PauseAnimation { duration: Theme.staggerMs * 2 } NumberAnimation { target: panel; property: "opacity"; from: 0; to: 1; duration: Theme.transitionMs; easing.type: Easing.OutCubic } }
    }
    RowLayout {
        id: top
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: Theme.s3
        Act { glyph: "arrow-left"; hint: "Back"; onClicked: win.back() }
        Ink { Layout.fillWidth: true; text: "Now Playing"; font.bold: true; font.pixelSize: Theme.titlePx }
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
        x: root.narrow ? 0 : Math.max(0, (root.width - 1520) / 2)
        width: root.narrow ? root.width : Math.min(540, root.width * 0.4)
        height: root.narrow ? Math.min(168, root.height * 0.25) : root.height - top.height - Theme.s16
        y: top.height + (root.narrow ? Theme.s3 : Theme.s8)
        Art {
            id: big
            width: root.narrow ? identity.height : Math.min(identity.width, Math.max(180, identity.height - meta.height - Theme.s6))
            height: width
            x: root.narrow ? 0 : (identity.width - width) / 2
            y: root.narrow ? 0 : Math.max(0, (identity.height - height - meta.height - Theme.s6) / 2)
            url: win.now?.cover || ""
            opacity: win.coverFlying ? 0 : 1
        }
        Column {
            id: meta
            x: root.narrow ? big.width + Theme.s6 : big.x
            y: root.narrow ? Math.max(0, (big.height - height) / 2) : big.y + big.height + Theme.s4
            width: root.narrow ? identity.width - x : big.width
            spacing: Theme.s2
            Ink {
                width: parent.width
                text: win.now?.title || "Nothing playing"
                font.pixelSize: root.narrow ? Theme.sectionPx : Theme.titlePx
                font.bold: true
                maximumLineCount: root.narrow ? 1 : 2
                wrapMode: Text.Wrap
            }
            Ink {
                width: parent.width
                text: win.now ? [win.now.artist, win.now.album].filter(Boolean).join("  ·  ") : "Choose a song to start listening."
                color: Theme.muted
                font.pixelSize: Theme.cardPx
                TapHandler { enabled: !!win.now; onTapped: win.artistPage(win.now.artist, win.now.artist) }
            }
            TrackActions { song: win.now; visible: !!win.now }
            Act { text: "Find songs"; visible: !win.now; glyph: "search"; outlined: true; onClicked: win.focusSearch() }
        }
    }
    Item {
        id: panel
        x: root.narrow ? 0 : identity.x + identity.width + Theme.s12
        y: root.narrow ? identity.y + identity.height + Theme.s3 : top.height + Theme.s8
        width: Math.min(root.width - x, root.narrow ? root.width : 880)
        height: root.height - y - Theme.s6
        RowLayout {
            id: tabs
            width: parent.width
            Segments { options: ["Lyrics", "Queue"]; current: root.tab; onPicked: index => root.tab = index }
            Ink {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignRight
                font.pixelSize: Theme.smallPx
                color: Theme.muted
                text: root.tab ? win.queue.length + (win.queue.length === 1 ? " track" : " tracks") : win.lyrics.credit || ""
            }
            Act {
                visible: root.tab === 1
                text: "Full queue"
                glyph: "list-music"
                onClicked: win.go("Queue")
            }
        }
        LyricsView {
            id: lyricPane
            anchors.top: tabs.bottom
            anchors.topMargin: Theme.s2
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            visible: root.tab === 0
            hero: true
        }
        Item {
            anchors.fill: lyricPane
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
                footer: Item { width: 1; height: Theme.s8 }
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
                width: parent.width - Theme.s8
                visible: !win.queue.length
                message: "Your queue is empty."
                onTriggered: win.focusSearch()
            }
        }
    }
}
