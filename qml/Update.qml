import QtQuick
import QtQuick.Controls

// Asks before updating. Opens by itself when a newer release is found.
Sheet {
    id: sheet
    width: 620
    padding: Theme.s8
    property bool reading: false
    readonly property string step: updater.state
    // What the download table and later sections say is already handled here.
    readonly property string news: updater.notes.split(/^## Download/m)[0].trim()
    closePolicy: step === "loading" ? Popup.NoAutoClose : Popup.CloseOnEscape
    onStepChanged: if (step === "found") { reading = false; open() } else if (step === "") close()
    Component.onCompleted: if (step === "found" && !opened) open()
    onClosed: updater.dismiss()
    contentItem: Column {
        spacing: Theme.s6
        Column {
            width: parent.width
            spacing: Theme.s1
            Ink {
                width: parent.width
                font.bold: true
                font.pixelSize: Theme.sectionPx
                text: sheet.step === "failed" ? "The update didn’t work" : sheet.step === "loading" ? "Downloading Nitrogen " + updater.version : sheet.reading ? "What’s new in " + updater.version : "Nitrogen " + updater.version + " is out"
            }
            Ink {
                width: parent.width
                color: Theme.muted
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                text: sheet.step === "failed" ? "Nothing was changed. You can get the new version from the download page."
                    : sheet.step === "loading" ? (Qt.platform.os === "osx" ? "Nitrogen closes when this is done, and the installer opens." : "Nitrogen closes and opens again when this is done.")
                    : "You have " + Qt.application.version + ". Do you want to update? Your library stays where it is." + (updater.installs ? "" : " This opens the download page.")
            }
        }
        ScrollView {
            id: pane
            width: parent.width
            height: Math.min(320, news.implicitHeight)
            visible: sheet.reading && sheet.step === "found"
            contentWidth: availableWidth
            ScrollBar.vertical: VBar { parent: pane; anchors { top: parent.top; bottom: parent.bottom; right: parent.right } }
            Text {
                id: news
                width: pane.availableWidth - Theme.s4
                text: sheet.news || "This release has no notes."
                textFormat: Text.MarkdownText
                wrapMode: Text.Wrap
                color: Theme.ink
                linkColor: Theme.mint
                font.family: Theme.family
                font.pixelSize: Theme.bodyPx
                lineHeight: 1.2
                onLinkActivated: link => { if (link.startsWith("https://")) Qt.openUrlExternally(link) }
            }
        }
        Rectangle {
            id: track
            width: parent.width
            height: 8
            radius: 4
            color: Theme.track
            visible: sheet.step === "loading"
            Accessible.role: Accessible.ProgressBar
            Accessible.name: "Downloaded " + Math.round(updater.progress * 100) + "%"
            Rectangle {
                width: Math.max(height, track.width * updater.progress)
                height: parent.height
                radius: 4
                color: Theme.jade
                Matrix { anchors.fill: parent; mode: 1 }
            }
        }
        Item {
            width: parent.width
            height: choices.height
            Act {
                pill: true
                bare: true
                visible: sheet.step === "found"
                text: "No. Don’t ask me again"
                onClicked: {
                    prefs.askUpdates = false
                    sheet.close()
                    win.toast("You can turn this back on in Settings, under Playback.")
                }
            }
            Row {
                id: choices
                anchors.right: parent.right
                spacing: Theme.s2
                Act {
                    pill: true
                    text: sheet.step === "loading" ? "Cancel" : sheet.step === "failed" ? "Close" : "No"
                    onClicked: sheet.close()
                }
                Act {
                    pill: true
                    outlined: true
                    visible: sheet.step === "found" && !sheet.reading
                    text: "Lemme see what’s new first"
                    onClicked: sheet.reading = true
                }
                Act {
                    pill: true
                    primary: true
                    visible: sheet.step !== "loading"
                    text: sheet.step === "failed" ? "Open download page" : "Yeah"
                    onClicked: sheet.step === "found" && updater.installs ? updater.install() : updater.openPage()
                }
            }
        }
    }
}
