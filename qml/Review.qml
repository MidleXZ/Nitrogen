import QtQuick

// Isolated review driver. Each request uses the actual catalog and preview library.
Item {
    id: review
    function args(key) {
        return Qt.application.arguments.find(a => a.startsWith("--" + key + "=")).split("=")[1].split(",")
    }
    readonly property var pages: args("review")
    readonly property var sizes: args("sizes")
    property int step: 0
    property int waits: 0
    property bool ready: false
    readonly property string scene: pages[Math.floor(step / sizes.length)] || ""
    readonly property string size: sizes[step % sizes.length]
    Component.onCompleted: {
        prefs.reduce = false
        prefs.kind = 5
        prefs.tint = Theme.blue
        prefs.libView = "grid"
        prefs.libFilter = "all"
        if (pages.includes("Search") || pages.includes("Suggest")) {
            search.text = "Daft Punk"
            win.query = search.text
            win.send("search", win.query)
        }
    }
    function route() {
        win.width = Number(size.split("x")[0])
        win.height = Number(size.split("x")[1])
        const album = win.library.albums.find(a => a.all.length > 1)
        const p = scene
        if (p === "Album" || p === "All" || p === "Sticky") {
            if (!album) return false
            win.openAlbum(album, null)
            win.expanded = p !== "Album"
        } else if (p === "Playlist") win.openPlaylist(0)
        else if (p === "List" || p === "Liked" || p === "Library") {
            prefs.libView = p === "List" ? "list" : "grid"
            prefs.libFilter = p === "Liked" ? "liked" : "all"
            win.go("Library")
        } else if (p === "Next") {
            win.go("Now")
            win.screenItem.tab = 1
        } else if (p === "Suggest") win.focusSearch()
        else if (p === "Bottom" || p === "Light") {
            if (p === "Light") prefs.tint = Theme.swatches[Theme.swatches.length - 1]
            win.go("Settings")
        } else if (p === "Genres" || p === "Recent" || p === "Shelves") win.go("Home")
        else if (p === "Artist") win.artistPage("Daft Punk", "Daft Punk")
        else if (win.names.includes(p)) {
            prefs.kind = win.names.indexOf(p)
            win.go("Settings")
        } else win.go(p)
        return true
    }
    Timer {
        interval: 300
        repeat: true
        running: true
        onTriggered: {
            if (!review.scene) { Qt.quit(); return }
            if (++review.waits > 70) {
                backend.report("FAIL timeout " + review.scene)
                Qt.quit()
                return
            }
            if (!review.ready) {
                if (!review.route()) return
                review.ready = true
                review.waits = 0
                return
            }
            if (review.waits < 2 || win.screenOpacity < 0.999) return
            const p = review.scene
            const page = win.screenItem
            if (p === "Home" && !win.recommendations.length && win.feed.busy && review.waits < 12) return
            if (p === "Search" && !win.results.songs.length && review.waits < 20) return
            if (p === "Artist" && !win.artist.songs?.length && review.waits < 20) return
            if (review.waits === 2) {
                if (p === "Bottom" || p === "Sticky" || p === "Recent") {
                    const v = (page.item || page).view
                    v.contentY = v.originY + Math.max(0, v.contentHeight - v.height)
                    return
                }
                if (p === "Genres" || p === "Shelves") {
                    page.item.view.contentY = p === "Genres" ? page.item.genreOffset : page.item.shelfOffset
                    return
                }
            }
            backend.report(p + " " + win.width + "x" + win.height + " " + (win.album?.name || "") + " rows=" + (page.items?.length ?? ""))
            win.shot(p + "-" + review.size)
            review.ready = false
            review.waits = 0
            review.step++
        }
    }
}
