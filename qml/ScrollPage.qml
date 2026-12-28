import QtQuick
import QtQuick.Controls

Flickable {
    id: viewport
    clip: true
    contentWidth: width
    boundsBehavior: Flickable.StopAtBounds
    ScrollBar.vertical: VBar {}
    layer.enabled: contentHeight > height + 1
    layer.effect: Fade { view: viewport }
    Connections {
        target: win
        function onActiveFocusItemChanged() {
            const focus = win.activeFocusItem
            if (!focus || !focus.activeFocusOnTab) return
            let node = focus
            while (node && node !== viewport.contentItem) node = node.parent
            if (!node) return
            const y = focus.mapToItem(viewport.contentItem, 0, 0).y
            if (y - Theme.s6 < viewport.contentY)
                viewport.contentY = Math.max(0, y - Theme.s6)
            else if (y + focus.height + Theme.s6 > viewport.contentY + viewport.height)
                viewport.contentY = Math.min(viewport.contentHeight - viewport.height, y + focus.height + Theme.s6 - viewport.height)
        }
    }
}
