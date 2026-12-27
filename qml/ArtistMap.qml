import QtQuick
import QtQuick.Layouts

// The listener's artists as bright stars, with related artists around them.
Item {
    id: page
    readonly property var map: win.map || null
    readonly property var nodes: map?.nodes || []
    readonly property var links: map?.links || []
    property var spots: []
    property int hot: -1
    readonly property bool ready: spots.length > 0 && spots.length === nodes.length
    Component.onCompleted: { if (!nodes.length) win.send("map"); else arrange() }
    onNodesChanged: arrange()
    function joined(a, b) { return links.some(l => (l[0] === a && l[1] === b) || (l[0] === b && l[1] === a)) }
    // Links pull, everything else pushes. The same artists always give the same picture.
    function arrange() {
        const n = nodes.length;
        if (!n) { spots = []; return }
        const p = nodes.map((_, i) => ({ x: Math.cos(i * 2.4) * (0.2 + i / n), y: Math.sin(i * 2.4) * (0.2 + i / n) }));
        for (let step = 0; step < 260; step++) {
            const heat = 0.09 * (1 - step / 260);
            const move = p.map(() => ({ x: 0, y: 0 }));
            for (let i = 0; i < n; i++)
                for (let j = i + 1; j < n; j++) {
                    const dx = p[i].x - p[j].x, dy = p[i].y - p[j].y, d2 = dx * dx + dy * dy + 0.0004, push = (nodes[i].own && nodes[j].own ? 0.16 : 0.045) / d2;
                    move[i].x += dx * push; move[i].y += dy * push;
                    move[j].x -= dx * push; move[j].y -= dy * push;
                }
            for (const [a, b] of links) {
                const dx = p[b].x - p[a].x, dy = p[b].y - p[a].y, d = Math.hypot(dx, dy) + 0.001, pull = d * 2.6;
                move[a].x += dx * pull; move[a].y += dy * pull;
                move[b].x -= dx * pull; move[b].y -= dy * pull;
            }
            for (let i = 0; i < n; i++) {
                move[i].x -= p[i].x * 0.9; move[i].y -= p[i].y * 0.9;
                const len = Math.hypot(move[i].x, move[i].y) || 1, go = Math.min(len, heat) / len;
                p[i].x += move[i].x * go; p[i].y += move[i].y * go;
            }
        }
        const xs = p.map(s => s.x), ys = p.map(s => s.y);
        const x0 = Math.min(...xs), x1 = Math.max(...xs), y0 = Math.min(...ys), y1 = Math.max(...ys);
        spots = p.map(s => ({ x: (s.x - x0) / Math.max(0.01, x1 - x0), y: (s.y - y0) / Math.max(0.01, y1 - y0) }));
    }
    Arrival { id: arrive; blocks: Math.min(14, page.nodes.length + 2) }
    ColumnLayout {
        anchors.fill: parent
        spacing: Theme.s2
        RowLayout {
            Layout.fillWidth: true
            Layout.rightMargin: Theme.s3
            spacing: Theme.s3
            Act { Layout.leftMargin: -Theme.s2; glyph: "arrow-left"; hint: "Back"; onClicked: win.back() }
            Ink { text: "Artist map"; font.bold: true; font.pixelSize: Theme.titlePx; Layout.preferredHeight: Theme.titleLine }
            Ink { Layout.fillWidth: true; color: Theme.muted; text: page.ready ? "Bright rings are artists you play. Choose anyone to hear their songs." : "" }
            Act { glyph: "refresh-cw"; hint: "Draw it again"; enabled: page.ready; onClicked: { win.map = null; win.send("map") } }
        }
        Item {
            id: sky
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.bottomMargin: Theme.s6
            Layout.rightMargin: Theme.s3
            readonly property real inset: 64
            function at(i) { return Qt.point(inset + page.spots[i].x * (width - 2 * inset), inset * 0.7 + page.spots[i].y * (height - 2 * inset)) }
            // Links are rows of small dots.
            Repeater {
                model: page.ready ? page.links : []
                Item {
                    id: link
                    required property var modelData
                    readonly property point a: sky.width ? sky.at(modelData[0]) : Qt.point(0, 0)
                    readonly property point b: sky.width ? sky.at(modelData[1]) : Qt.point(0, 0)
                    readonly property real span: Math.hypot(b.x - a.x, b.y - a.y)
                    readonly property bool lit: page.hot === modelData[0] || page.hot === modelData[1]
                    opacity: arrive.of(Math.min(13, modelData[0] + 1)) * (page.hot < 0 ? 0.55 : lit ? 1 : 0.14)
                    Behavior on opacity { NumberAnimation { duration: win.shortMs } }
                    Repeater {
                        model: Math.max(0, Math.floor(link.span / 11) - 1)
                        Rectangle {
                            required property int index
                            readonly property real t: (index + 1) * 11 / link.span
                            width: link.lit ? 4 : 3
                            height: width
                            radius: width / 2
                            color: Theme.mix(Theme.blue, Theme.mint, t)
                            x: link.a.x + (link.b.x - link.a.x) * t - width / 2
                            y: link.a.y + (link.b.y - link.a.y) * t - height / 2
                        }
                    }
                }
            }
            Repeater {
                model: page.ready ? page.nodes : []
                Item {
                    id: star
                    required property var modelData
                    required property int index
                    readonly property point spot: sky.width ? sky.at(index) : Qt.point(0, 0)
                    readonly property bool near: page.hot < 0 || page.hot === index || page.joined(page.hot, index)
                    property bool keyControl: true
                    width: modelData.own ? 68 : 44
                    height: width
                    x: spot.x - width / 2
                    y: spot.y - height / 2
                    z: hover.hovered || activeFocus ? 2 : 1
                    opacity: arrive.of(Math.min(13, index)) * (near ? 1 : 0.3)
                    scale: (hover.hovered || activeFocus) && win.moving ? 1.12 : 1
                    Behavior on opacity { NumberAnimation { duration: win.shortMs } }
                    Behavior on scale { enabled: win.moving; NumberAnimation { duration: Theme.hoverMs; easing.type: Easing.OutCubic } }
                    activeFocusOnTab: true
                    Accessible.role: Accessible.Button
                    Accessible.name: modelData.name
                    Accessible.onPressAction: open()
                    function open() { win.artistPage(modelData.name, modelData.name) }
                    Keys.onReturnPressed: open()
                    Keys.onSpacePressed: open()
                    onActiveFocusChanged: page.hot = activeFocus ? index : -1
                    Rectangle { anchors.fill: parent; anchors.margins: -4; radius: width / 2; color: Theme.clear; border.width: star.activeFocus ? 3 : star.modelData.own ? 2 : 0; border.color: star.activeFocus ? Theme.ink : Theme.mint }
                    Art { anchors.fill: parent; rounding: width / 2; url: star.modelData.image || "" }
                    Ink {
                        anchors.top: parent.bottom
                        anchors.topMargin: 6
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Math.min(implicitWidth, 132)
                        visible: star.modelData.own || star.near && page.hot >= 0
                        text: star.modelData.name
                        font.bold: star.modelData.own
                        font.pixelSize: Theme.smallPx
                    }
                    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor; onHoveredChanged: page.hot = hovered ? star.index : page.hot === star.index ? -1 : page.hot }
                    TapHandler { onTapped: star.open() }
                }
            }
            StateMessage {
                anchors.centerIn: parent
                width: Math.min(parent.width, 480)
                height: implicitHeight
                visible: !page.ready
                centered: true
                art: "waypoints"
                title: page.map ? "Your map needs a few artists" : "Drawing your map"
                message: page.map ? "Like or play some songs first." : "Finding who is related to the artists you play."
                action: page.map ? "Find songs" : ""
                onTriggered: win.focusSearch()
            }
        }
    }
}
