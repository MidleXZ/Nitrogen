import QtQuick
import QtQuick.Dialogs

// Turns a line of the lyrics or the Recap into a picture. Nothing leaves the computer until the listener posts it.
Sheet {
    id: sheet
    width: Math.min(860, win.width - Theme.s16)
    padding: Theme.s8
    // The Recap when there is one, otherwise a line of the lyrics.
    property var tally: null
    property string span
    property int line: 0
    property var song: null
    property var lines: []
    readonly property var verse: lines.map(l => l.text).filter(t => !!t)
    readonly property var stats: tally ? [[tally.plays, tally.plays === 1 ? "play" : "plays"], [tally.artistCount, tally.artistCount === 1 ? "artist" : "artists"], [tally.streak, "days in a row"]] : []
    function lyric(at) {
        tally = null
        song = win.now
        lines = win.lyrics.lines || []
        // The list on the card leaves out the empty lines.
        line = Math.max(0, lines.slice(0, Math.max(0, at) + 1).filter(l => !!l.text).length - 1)
        open()
    }
    function recap(numbers, when) {
        song = numbers.songs[0]?.song || null
        span = when
        tally = numbers
        open()
    }
    function take(done) {
        if (!card.grabToImage(shot => done(shot), Qt.size(1080, 1350)))
            win.toast("The picture couldn’t be made.")
    }
    FileDialog {
        id: saver
        title: "Save the picture"
        fileMode: FileDialog.SaveFile
        nameFilters: ["Picture (*.png)"]
        defaultSuffix: "png"
        currentFile: "file:" + (sheet.tally ? "Nitrogen Recap" : "Nitrogen lyric") + ".png"
        onAccepted: { const file = selectedFile; sheet.take(shot => win.toast(shot.saveToFile(file) ? "Picture saved" : "The picture couldn’t be saved there.")) }
    }
    contentItem: Row {
        spacing: Theme.s8
        Item {
            id: preview
            height: Math.min(560, win.height - 160)
            width: height * 0.8
            Rectangle {
                id: card
                width: 1080
                height: 1350
                scale: preview.height / height
                transformOrigin: Item.TopLeft
                color: Theme.night
                clip: true
                layer.enabled: true
                layer.smooth: true
                layer.mipmap: true
                Echo { anchors.fill: parent; shape: 2; pitch: 13; reach: height; url: sheet.song?.cover || ""; phase: 12; sound: 0; light: sheet.tally ? 0.34 : 0.62; place: Qt.point(0, 400) }
                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        GradientStop { position: 0; color: Qt.alpha(Theme.night, sheet.tally ? 0.5 : 0) }
                        GradientStop { position: 0.62; color: Qt.alpha(Theme.night, 0.86) }
                        GradientStop { position: 1; color: Theme.night }
                    }
                }
                Column {
                    visible: !sheet.tally
                    x: 88
                    width: parent.width - 2 * x
                    anchors.bottom: foot.top
                    anchors.bottomMargin: 72
                    spacing: 56
                    Ink {
                        width: parent.width
                        text: sheet.verse[sheet.line] || ""
                        font.bold: true
                        font.pixelSize: text.length > 90 ? 62 : text.length > 45 ? 78 : 96
                        font.letterSpacing: -2
                        lineHeight: 0.88
                        wrapMode: Text.Wrap
                        elide: Text.ElideNone
                    }
                    Row {
                        width: parent.width
                        spacing: 32
                        Art { width: 136; height: 136; rounding: 24; url: sheet.song?.cover || "" }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 168
                            Ink { width: parent.width; text: sheet.song?.title || ""; font.bold: true; font.pixelSize: 42 }
                            Ink { width: parent.width; text: sheet.song?.artist || ""; color: Theme.muted; font.pixelSize: 34 }
                        }
                    }
                }
                Column {
                    visible: !!sheet.tally
                    x: 88
                    y: 88
                    width: parent.width - 2 * x
                    spacing: 40
                    Ink { text: "My music, " + sheet.span.toLowerCase(); font.bold: true; font.pixelSize: 40; color: Theme.mint }
                    Column {
                        spacing: -36
                        Wordmark { size: 260; pitch: 12; text: Math.round((sheet.tally?.secs || 0) / 60).toLocaleString(Qt.locale("en_US"), "f", 0) }
                        Ink { text: "minutes of music"; font.bold: true; font.pixelSize: 52 }
                    }
                    Row {
                        spacing: 72
                        Repeater {
                            model: sheet.stats
                            Column {
                                required property var modelData
                                Ink { text: parent.modelData[0]; numeric: true; font.bold: true; font.pixelSize: 64 }
                                Ink { text: parent.modelData[1]; color: Theme.muted; font.pixelSize: 32 }
                            }
                        }
                    }
                    Column {
                        width: parent.width
                        spacing: 24
                        Repeater {
                            model: sheet.tally?.songs.slice(0, 3) || []
                            Row {
                                id: best
                                required property var modelData
                                width: parent.width
                                spacing: 28
                                Art { width: 104; height: 104; rounding: 18; url: best.modelData.song.cover || "" }
                                Column {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width - 132
                                    Ink { width: parent.width; text: best.modelData.song.title; font.bold: true; font.pixelSize: 36 }
                                    Ink { width: parent.width; text: best.modelData.song.artist; color: Theme.muted; font.pixelSize: 30 }
                                }
                            }
                        }
                    }
                }
                Wordmark { id: foot; x: 88; anchors.bottom: parent.bottom; anchors.bottomMargin: 64; size: 58; pitch: 4 }
            }
        }
        Column {
            width: sheet.availableWidth - preview.width - Theme.s8
            spacing: Theme.s4
            Ink { width: parent.width; font.bold: true; font.pixelSize: Theme.sectionPx; text: sheet.tally ? "Share your Recap" : "Share this lyric" }
            Ink { width: parent.width; color: Theme.muted; wrapMode: Text.Wrap; elide: Text.ElideNone; text: "Copy the picture and paste it into a post or a chat, or save it as a file." }
            Row {
                visible: !sheet.tally && sheet.verse.length > 1
                spacing: Theme.s2
                Act { glyph: "arrow-up"; hint: "Line before"; outlined: true; enabled: sheet.line > 0; onClicked: sheet.line-- }
                Act { glyph: "arrow-down"; hint: "Next line"; outlined: true; enabled: sheet.line < sheet.verse.length - 1; onClicked: sheet.line++ }
                Ink { anchors.verticalCenter: parent.verticalCenter; text: "Another line"; color: Theme.muted }
            }
            Act { text: "Copy picture"; glyph: "copy"; primary: true; pill: true; onClicked: sheet.take(shot => { desktop.copyPicture(shot.image); win.toast("Picture copied") }) }
            Act { text: "Save as a file…"; glyph: "download"; outlined: true; pill: true; onClicked: saver.open() }
            Act { text: "Close"; pill: true; onClicked: sheet.close() }
        }
    }
}
