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
    property var probe: null
    property string releaseKey
    property int beforeCount
    property int probeStep: 0
    function checkAlbum() {
        const release = win.library.albums.find(a => a.key === releaseKey)
        if (waits % 10 === 0) backend.report("step=" + probeStep + " count=" + win.screenItem?.view?.count + " saved=" + release?.songs.length + " pending=" + win.pending.length)
        if (probeStep === 0) {
            const choice = win.library.albums.find(a => a.all.length > a.songs.length && a.songs.length)
            if (!choice) return
            probe = choice.all.find(s => !win.albed(s) && s.artist === choice.songs[0].artist)
            if (!probe) return
            releaseKey = choice.key
            beforeCount = choice.songs.length
            win.openAlbum(choice, null)
            backend.report("Testing " + choice.name + " / " + probe.title + ", initial saved=" + beforeCount)
        } else if (probeStep === 1) {
            if (win.expanded || win.screenItem.view.count !== beforeCount) return
            win.toggleAlb(probe, null)
        } else if (probeStep === 2) {
            if (!release || release.songs.length !== beforeCount + 1 || !win.has(release.songs, probe.id)) return
            if (win.screenItem.view.count !== beforeCount + 1) return
            win.shot("alb-added")
            win.screenItem.toggleSongs()
        } else if (probeStep === 3) {
            if (!win.expanded || win.screenItem.view.count !== release.all.length ||
                win.screenItem.items.some((s,i) => s.id !== release.all[i].id)) return
            backend.report("Show all songs: " + release.all.length + " in provider order")
            win.shot("alb-expanded")
            win.screenItem.toggleSongs()
        } else if (probeStep === 4) {
            if (win.expanded || win.screenItem.view.count !== beforeCount + 1) return
            win.toggleAlb(probe, null)
        } else {
            if (win.albed(probe) || win.screenItem.view.count !== beforeCount) return
            backend.report("PASS Alb, verified merge, saved view, Show all songs, Show saved only and removal")
            Qt.quit()
        }
        probeStep++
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
            if (review.scene === "VerifyAlb") { review.checkAlbum(); return }
            if (!review.ready) {
                if (!review.route()) return
                review.ready = true
                review.waits = 0
                return
            }
            if (review.waits < 2 || win.screenOpacity < 0.999) return
            const p = review.scene
            const page = win.screenItem
            if (p === "Home" && review.waits < 6) return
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
