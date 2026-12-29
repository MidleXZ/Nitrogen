import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs
import QtQuick.Layouts

// Copies libraries over Wi-Fi, Liner and Glyph libraries on this computer, and playlists, albums and songs from links.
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
    readonly property bool sent: job?.sent !== undefined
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
    // The page with the code from the other computer.
    property bool receiving: false
    property alias code: codeField.text
    readonly property bool sharing: busy && !!job.code
    readonly property bool coded: codeField.text.replace(/[^a-z0-9]/gi, "").length === 8
    function share() {
        open()
        if (busy)
            return
        receiving = false
        win.send("transfer", { wifi: "send", net: desktop.network() })
    }
    function begin() {
        if (busy)
            return
        if (receiving) {
            if (coded)
                win.send("transfer", { wifi: "receive", code: codeField.text, net: desktop.network() })
        } else if (ready)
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
    function add(files) {
        win.send("transfer", { files: files.map(f => desktop.path(f)) })
    }
    FileDialog {
        id: filePick
        title: "Choose songs"
        fileMode: FileDialog.OpenFiles
        nameFilters: ["Music (*.mp3 *.m4a *.aac *.flac *.ogg *.oga *.wav *.mp4 *.mka)"]
        onAccepted: sheet.add(selectedFiles)
    }
    FolderDialog {
        id: folderPick
        title: "Choose a folder with music"
        onAccepted: sheet.add([selectedFolder])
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
    onClosed: {
        // The code is only good while it is shown.
        if (sharing)
            win.send("transferStop")
        if (finished)
            win.transfer = null
        if (!busy)
            receiving = false
    }
    onJobChanged: {
        // The other properties may still hold the previous job here.
        const lists = job?.done
        if (!lists)
            return
        if (lists.length && !job.failed.length) {
            if (receiving)
                codeField.clear()
            else
                field.clear()
            receiving = false
        }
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
                text: sheet.busy ? sheet.job.step : !sheet.finished ? (sheet.receiving ? "Receive music" : "Transfer music") : sheet.sent ? "Your music was sent" : sheet.done.length ? "Your music is here" : "Nothing was transferred"
            }
            Ink {
                width: parent.width
                color: Theme.muted
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                text: sheet.sharing ? "On the other computer, open Transfer music in Nitrogen, choose Receive and type this code. Keep this open until the music has arrived."
                    : sheet.busy ? "You can close this and keep listening. Songs appear in your library when everything is read."
                    : sheet.finished && sheet.sent ? (sheet.job.sent || "The other computer") + " now has your liked songs, albums and playlists."
                    : sheet.finished ? (sheet.done.length ? "Open a list to start listening." : "Your library has not changed.")
                    : sheet.receiving ? "On the computer that has the music, open Transfer music in Nitrogen and choose Send. Both must be on the same Wi-Fi."
                    : "Copy from another computer" + (win.apps.length ? " or an app on this one" : "") + ", or paste public links."
            }
        }
        Column {
            width: parent.width
            spacing: Theme.s3
            visible: sheet.receiving && !sheet.busy && !sheet.finished
            Entry {
                id: codeField
                width: parent.width
                height: 60
                horizontalAlignment: TextInput.AlignHCenter
                font.pixelSize: Theme.sectionPx
                font.bold: true
                font.capitalization: Font.AllUppercase
                font.letterSpacing: 4
                maximumLength: 12
                inputMethodHints: Qt.ImhNoPredictiveText | Qt.ImhUppercaseOnly
                placeholderText: "Code"
                Accessible.name: "Code from the other computer"
                onAccepted: sheet.begin()
            }
            Ink {
                width: parent.width
                color: Theme.muted
                font.pixelSize: Theme.smallPx
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                text: "The music joins your library. Nothing here is removed, and playlists with the same name become one."
            }
        }
        Rectangle {
            width: parent.width
            height: 104
            radius: Theme.rButton
            color: Theme.inset
            visible: sheet.sharing
            Ink {
                anchors.centerIn: parent
                font.pixelSize: 44
                font.bold: true
                font.letterSpacing: 6
                numeric: true
                text: (sheet.job?.code || "").replace(/(.{4})/, "$1 ")
                Accessible.name: "Code " + (sheet.job?.code || "").split("").join(" ")
            }
        }
        Column {
            width: parent.width
            spacing: Theme.s4
            visible: !sheet.busy && !sheet.finished && !sheet.receiving
            Column {
                width: parent.width
                spacing: Theme.s2
                Rectangle {
                    width: parent.width
                    height: 60
                    radius: Theme.rButton
                    color: Theme.inset
                    Column {
                        anchors { left: parent.left; leftMargin: Theme.s4; right: ways.left; rightMargin: Theme.s4; verticalCenter: parent.verticalCenter }
                        Ink { width: parent.width; text: "Another computer"; font.bold: true }
                        Ink { width: parent.width; text: "Over Wi-Fi, with Nitrogen on both"; color: Theme.muted; font.pixelSize: Theme.smallPx }
                    }
                    Row {
                        id: ways
                        anchors { right: parent.right; rightMargin: Theme.s3; verticalCenter: parent.verticalCenter }
                        spacing: Theme.s2
                        Act { pill: true; outlined: true; text: "Send"; hint: "Send your music to another computer"; onClicked: sheet.share() }
                        Act { pill: true; outlined: true; text: "Receive"; hint: "Get the music of another computer"; onClicked: { sheet.receiving = true; codeField.forceActiveFocus() } }
                    }
                }
                Rectangle {
                    width: parent.width
                    height: 60
                    radius: Theme.rButton
                    color: Theme.inset
                    Column {
                        anchors { left: parent.left; leftMargin: Theme.s4; right: picks.left; rightMargin: Theme.s4; verticalCenter: parent.verticalCenter }
                        Ink { width: parent.width; text: "Files on this computer"; font.bold: true }
                        Ink { width: parent.width; text: "MP3, M4A, FLAC, OGG or WAV"; color: Theme.muted; font.pixelSize: Theme.smallPx }
                    }
                    Row {
                        id: picks
                        anchors { right: parent.right; rightMargin: Theme.s3; verticalCenter: parent.verticalCenter }
                        spacing: Theme.s2
                        Act { pill: true; outlined: true; text: "Files…"; hint: "Add songs from this computer"; onClicked: filePick.open() }
                        Act { pill: true; outlined: true; text: "Folder…"; hint: "Add every song in a folder"; onClicked: folderPick.open() }
                    }
                }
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
                text: sheet.busy ? "Stop" : sheet.finished ? (sheet.done.length || sheet.sent ? "Transfer more" : "Try again") : sheet.receiving ? "Back" : "Cancel"
                onClicked: {
                    if (sheet.busy)
                        win.send("transferStop")
                    else if (sheet.finished) {
                        win.transfer = null;
                        (sheet.receiving ? codeField : field).forceActiveFocus()
                    } else if (sheet.receiving)
                        sheet.receiving = false
                    else
                        sheet.close()
                }
            }
            Act {
                pill: true
                primary: true
                visible: !sheet.sharing
                enabled: sheet.busy || sheet.finished || (sheet.receiving ? sheet.coded : sheet.ready)
                text: sheet.busy ? "Keep listening" : sheet.finished ? "Done" : sheet.receiving ? "Receive" : "Transfer"
                onClicked: sheet.busy || sheet.finished ? sheet.close() : sheet.begin()
            }
        }
    }
}
