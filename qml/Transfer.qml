import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Copies Liner and Glyph libraries on this computer, and playlists, albums and songs from links.
// The work goes on when this is closed.
Sheet {
    id: sheet
    width: 600
    padding: Theme.s8
    readonly property var job: win.transfer
    readonly property bool busy: !!job?.busy
    readonly property var done: job?.done || []
    readonly property var failed: job?.failed || []
    readonly property bool finished: !busy && !!job?.done
    readonly property var services: [
        { name: "Spotify", host: /spotify[.:]/i },
        { name: "Apple Music", host: /(music|itunes)\.apple\.com/i },
        { name: "Deezer", host: /deezer\.(com|page)/i },
        { name: "SoundCloud", host: /soundcloud\.com/i },
        { name: "Liner", host: /tryliner\.fun/i },
        { name: "Glyph", host: /glyph\.my|glyph:playlist:/i }
    ]
    readonly property bool ready: services.some(s => s.host.test(field.text))
    property alias links: field.text
    property bool toLikes: false
    function begin() {
        if (ready && !busy)
            win.send("transfer", { text: field.text, likes: toLikes })
    }
    function holds(app) {
        const parts = []
        if (app.likes)
            parts.push(app.likes + (app.likes === 1 ? " liked song" : " liked songs"))
        if (app.lists)
            parts.push(app.lists + (app.lists === 1 ? " playlist" : " playlists"))
        return parts.join("  ·  ")
    }
    function songs(n) {
        return n + (n === 1 ? " song" : " songs")
    }
    function show(item) {
        sheet.close()
        if (item.kind === "likes")
            win.go("Liked Songs")
        else if (item.kind === "album")
            win.openAlbum(win.library.albums.find(a => a.key === item.key), null)
        else
            win.openPlaylist(win.library.lists.findIndex(l => l.key === item.key))
    }
    onOpened: {
        win.send("apps")
        if (!busy && !finished)
            field.forceActiveFocus()
    }
    onClosed: if (finished) win.transfer = null
    onJobChanged: {
        // The other properties may still hold the previous job here.
        const lists = job?.done
        if (!lists)
            return
        if (lists.length && !job.failed.length)
            field.clear()
        if (!opened)
            win.toast(lists.length ? "Transfer finished · " + songs(lists.reduce((n, d) => n + d.count, 0)) + " in your library" : "The transfer didn’t work. Open Transfer music to see why.")
    }
    contentItem: Column {
        spacing: Theme.s6
        Column {
            width: parent.width
            spacing: Theme.s1
            Ink {
                width: parent.width
                font.bold: true
                font.pixelSize: Theme.sectionPx
                text: sheet.busy ? sheet.job.step : !sheet.finished ? "Transfer music" : sheet.done.length ? "Your music is here" : "Nothing was transferred"
            }
            Ink {
                width: parent.width
                color: Theme.muted
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                text: sheet.busy ? "You can close this and keep listening. Songs appear in your library when everything is read."
                    : sheet.finished ? (sheet.done.length ? "Open a list to start listening." : "Your library has not changed.")
                    : win.apps.length ? "Copy your library from an app on this computer, or paste public links."
                    : "Paste links to public playlists, albums or songs. One or many at once."
            }
        }
        Column {
            width: parent.width
            spacing: Theme.s4
            visible: !sheet.busy && !sheet.finished
            Column {
                width: parent.width
                spacing: Theme.s2
                visible: win.apps.length > 0
                Repeater {
                    model: win.apps
                    Rectangle {
                        id: source
                        required property var modelData
                        width: parent.width
                        height: 60
                        radius: Theme.rButton
                        color: Theme.inset
                        Column {
                            anchors { left: parent.left; leftMargin: Theme.s4; right: take.left; rightMargin: Theme.s4; verticalCenter: parent.verticalCenter }
                            Ink { width: parent.width; text: source.modelData.name; font.bold: true }
                            Ink { width: parent.width; text: sheet.holds(source.modelData); color: Theme.muted; font.pixelSize: Theme.smallPx; numeric: true }
                        }
                        Act {
                            id: take
                            anchors { right: parent.right; rightMargin: Theme.s3; verticalCenter: parent.verticalCenter }
                            pill: true
                            outlined: true
                            text: "Copy"
                            hint: "Copy everything from " + source.modelData.name
                            onClicked: win.send("transfer", { app: source.modelData.name })
                        }
                    }
                }
            }
            ScrollView {
                width: parent.width
                height: 116
                ScrollBar.vertical.policy: ScrollBar.AsNeeded
                TextArea {
                    id: field
                    property bool keyControl: true
                    Accessible.name: "Links to transfer"
                    placeholderText: "https://open.spotify.com/playlist/…"
                    placeholderTextColor: Theme.muted
                    color: Theme.ink
                    font.family: Theme.family
                    font.pixelSize: Theme.bodyPx
                    wrapMode: TextArea.WrapAnywhere
                    selectByMouse: true
                    selectionColor: Theme.primary
                    padding: Theme.s3
                    background: Rectangle {
                        radius: Theme.rButton
                        color: Theme.inset
                        border.width: field.activeFocus ? 2 : 1
                        border.color: field.activeFocus ? Theme.mint : Theme.edge
                    }
                    Keys.onTabPressed: nextItemInFocusChain().forceActiveFocus()
                    Keys.onBacktabPressed: nextItemInFocusChain(false).forceActiveFocus()
                    Keys.onPressed: event => {
                        if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && event.modifiers & Qt.ControlModifier) {
                            sheet.begin()
                            event.accepted = true
                        }
                    }
                }
            }
            // A service lights up once one of its links is in the field.
            Row {
                spacing: Theme.s4
                Repeater {
                    model: sheet.services
                    Row {
                        id: service
                        required property var modelData
                        readonly property bool lit: modelData.host.test(field.text)
                        spacing: Theme.s2
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 6
                            height: 6
                            radius: 3
                            color: service.lit ? Theme.mint : Theme.edgeStrong
                            Behavior on color { ColorAnimation { duration: win.shortMs } }
                        }
                        Ink {
                            text: service.modelData.name
                            font.bold: true
                            color: service.lit ? Theme.ink : Theme.muted
                            Accessible.name: text + (service.lit ? ", link found" : "")
                        }
                    }
                }
            }
            RowLayout {
                width: parent.width
                Ink { Layout.fillWidth: true; text: "Add playlists and songs to" }
                Segments {
                    cell: 128
                    options: ["New playlists", "Liked Songs"]
                    current: sheet.toLikes ? 1 : 0
                    onPicked: index => sheet.toLikes = index === 1
                }
            }
            Ink {
                width: parent.width
                color: Theme.muted
                font.pixelSize: Theme.smallPx
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                text: "Spotify’s Liked Songs have no public link, and its playlist links stop at 100 songs. For those, select the songs in the Spotify desktop app, copy them and paste them here."
            }
        }
        Column {
            width: parent.width
            spacing: Theme.s3
            visible: sheet.busy
            Rectangle {
                id: track
                readonly property real part: sheet.job?.of ? sheet.job.at / sheet.job.of : 0
                width: parent.width
                height: 8
                radius: 4
                color: Theme.track
                clip: true
                Accessible.role: Accessible.ProgressBar
                Accessible.name: sheet.job?.step || ""
                Rectangle {
                    readonly property bool sweep: !track.part
                    x: sweep ? (track.width - width) * (win.moving ? 0.5 - 0.5 * Math.cos(win.clock * 2.4) : 0) : 0
                    width: sweep ? track.width / 4 : Math.max(height, track.width * track.part)
                    height: parent.height
                    radius: 4
                    color: Theme.jade
                    Matrix { anchors.fill: parent; mode: 1 }
                    Behavior on width { enabled: win.moving; NumberAnimation { duration: Theme.transitionMs; easing.type: Easing.OutCubic } }
                }
            }
            Ink {
                color: Theme.muted
                numeric: true
                text: sheet.job?.of > 1 ? sheet.job.at + " of " + sheet.job.of : " "
            }
        }
        ListView {
            id: report
            width: parent.width
            height: Math.min(340, contentHeight)
            visible: sheet.finished
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            spacing: Theme.s1
            ScrollBar.vertical: VBar {}
            model: sheet.finished ? [...sheet.done, ...sheet.failed.map(f => ({ error: f }))] : []
            delegate: AbstractButton {
                id: line
                required property var modelData
                property bool keyControl: true
                width: report.width - (report.contentHeight > report.height ? Theme.s3 : 0)
                padding: Theme.s3
                enabled: !modelData.error
                hoverEnabled: true
                Accessible.name: modelData.error || "Open " + modelData.name
                onClicked: sheet.show(modelData)
                HoverHandler { cursorShape: line.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor }
                background: Rectangle {
                    radius: Theme.rButton
                    color: line.hovered && line.enabled ? Theme.hover : Theme.clear
                    border.width: line.visualFocus ? 2 : 0
                    border.color: Theme.mint
                }
                contentItem: Column {
                    spacing: 2
                    RowLayout {
                        width: parent.width
                        visible: !line.modelData.error
                        spacing: Theme.s4
                        Ink { Layout.fillWidth: true; text: line.modelData.name || ""; font.bold: true; font.pixelSize: Theme.cardPx }
                        Ink {
                            numeric: true
                            color: Theme.muted
                            text: ({ playlist: "Playlist", album: "Album", likes: "Liked Songs" })[line.modelData.kind] + "  ·  " + sheet.songs(line.modelData.count)
                        }
                    }
                    Ink {
                        width: parent.width
                        visible: text !== ""
                        color: line.modelData.error ? Theme.rose : Theme.muted
                        wrapMode: Text.Wrap
                        elide: Text.ElideNone
                        text: line.modelData.error || line.modelData.note || ""
                    }
                }
            }
        }
        Row {
            anchors.right: parent.right
            spacing: Theme.s2
            Act {
                pill: true
                text: sheet.busy ? "Stop" : sheet.finished ? "Transfer more" : "Cancel"
                onClicked: {
                    if (sheet.busy)
                        win.send("transferStop")
                    else if (sheet.finished) {
                        win.transfer = null
                        field.forceActiveFocus()
                    } else
                        sheet.close()
                }
            }
            Act {
                pill: true
                primary: true
                enabled: sheet.busy || sheet.finished || sheet.ready
                text: sheet.busy ? "Keep listening" : sheet.finished ? "Done" : "Transfer"
                onClicked: sheet.busy || sheet.finished ? sheet.close() : sheet.begin()
            }
        }
    }
}
