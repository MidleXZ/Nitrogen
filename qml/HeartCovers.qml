import QtQuick

// A heart built from the covers of liked songs. It fills from the middle, and the page's dots show where covers are missing.
Item {
    id: heart
    property var songs: []
    property real beat: 0
    property real step: 44
    property real grown: 1
    readonly property var cells: {
        const all = []
        const shape = [".##.##.", "#######", "#######", ".#####.", "..###..", "...#..."]
        shape.forEach((row, y) => [...row].forEach((c, x) => { if (c === "#") all.push({ x, y, far: Math.hypot(x - 3, y - 2) / 3.6 }) }))
        return all.sort((a, b) => a.far - b.far)
    }
    // One of each cover, in the order of the list.
    readonly property var covers: {
        const seen = new Set()
        for (const s of songs) {
            if (s.cover) seen.add(s.cover)
            if (seen.size === cells.length) break
        }
        return [...seen]
    }
    width: 7 * step
    height: 6 * step
    Accessible.ignored: true
    NumberAnimation on grown { running: win.moving; from: 0; to: 1; duration: Theme.pageMs * 2; easing.type: Easing.OutCubic }
    Repeater {
        model: heart.covers
        Art {
            required property string modelData
            required property int index
            readonly property var cell: heart.cells[index]
            // The beat starts in the middle and reaches the edge a little later.
            readonly property real late: heart.beat - 0.10 - cell.far * 0.05
            readonly property real push: heart.beat ? Math.exp(-Math.pow(late / 0.045, 2)) + 0.6 * Math.exp(-Math.pow((late - 0.17) / 0.05, 2)) : 0
            x: cell.x * heart.step + 2 + (cell.x - 3) * push * 3
            y: cell.y * heart.step + 2 + (cell.y - 2) * push * 3
            width: heart.step - 4
            height: width
            rounding: Theme.rSmall
            url: modelData
            scale: Math.max(0, Math.min(1, heart.grown * 2 - cell.far)) * (1 + 0.07 * push)
        }
    }
}
