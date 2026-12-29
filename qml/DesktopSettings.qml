import QtQuick

Pair {
    id: page
    Column {
        width: page.cell
        spacing: Theme.s6
        Setting {
            visible: Qt.platform.os === "windows"
            title: "Global shortcuts"
            hint: "Work in every app. Ctrl+Alt with Space plays or pauses, Left and Right change songs, Up and Down change the volume, L likes the song."
            Toggle { checked: prefs.shortcuts; hint: "Global shortcuts"; onToggled: prefs.shortcuts = !prefs.shortcuts }
        }
        Ink {
            width: parent.width
            visible: prefs.shortcuts && desktop.taken.length > 0
            color: Theme.rose
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            text: "Already used by another app: " + desktop.taken.join(", ") + "."
        }
        Setting {
            title: "Icon in the tray"
            hint: "Play, skip and like from beside the clock."
            Toggle { checked: prefs.tray; hint: "Icon in the tray"; onToggled: prefs.tray = !prefs.tray }
        }
        Setting {
            title: "Keep playing when closed"
            hint: "Closing the window leaves Nitrogen in the tray. Quit from the icon’s menu."
            opacity: prefs.tray ? 1 : 0.45
            Toggle { checked: prefs.trayClose && prefs.tray; enabled: prefs.tray; hint: "Keep playing when closed"; onToggled: prefs.trayClose = !prefs.trayClose }
        }
        Setting {
            visible: Qt.platform.os === "windows"
            title: "Start with Windows"
            hint: "Opens Nitrogen when you sign in."
            Toggle { checked: desktop.autostart; hint: "Start with Windows"; onToggled: desktop.autostart = !desktop.autostart }
        }
    }
    Column {
        width: page.cell
        spacing: Theme.s6
        Setting {
            title: "Song pop-up"
            hint: "Shows each new song in the corner while another app is in front."
            Toggle { checked: prefs.songPopup; hint: "Song pop-up"; onToggled: prefs.songPopup = !prefs.songPopup }
        }
        Setting {
            title: "Floating lyrics"
            hint: "Keeps the current line above other windows. Drag it anywhere."
            Toggle { checked: prefs.floatLyrics; hint: "Floating lyrics"; onToggled: prefs.floatLyrics = !prefs.floatLyrics }
        }
        Setting {
            title: "Mini player"
            hint: "What it shows beside the controls."
            Segments { cell: 76; options: ["Cover", "Record", "Cassette", "Lyrics"]; current: prefs.miniStyle; onPicked: index => prefs.miniStyle = index }
        }
        Setting {
            title: "Phone remote"
            hint: "Scan a code and control Nitrogen from your phone."
            Act { text: win.remote?.url ? "Show code…" : "Turn on…"; glyph: "smartphone"; outlined: true; pill: true; onClicked: remoteSheet.get().start() }
        }
        Setting {
            title: "Listen together"
            hint: "Another computer on your Wi-Fi plays along."
            Act { text: "Open…"; glyph: "users"; outlined: true; pill: true; onClicked: roomSheet.get().open() }
        }
        Setting {
            title: "Discord status"
            hint: "Shows your friends the song you play. Needs an application ID, which you create for free at discord.com/developers."
            Toggle { checked: prefs.discordOn; hint: "Discord status"; onToggled: prefs.discordOn = !prefs.discordOn }
        }
        Row {
            visible: prefs.discordOn
            spacing: Theme.s2
            Entry {
                id: app
                width: Math.min(260, page.cell - portal.width - Theme.s2)
                placeholderText: "Application ID"
                text: prefs.discordId
                maximumLength: 21
                inputMethodHints: Qt.ImhDigitsOnly
                wrong: text !== "" && !/^\d{15,21}$/.test(text)
                onTextEdited: if (!wrong) prefs.discordId = text
            }
            Act { id: portal; height: app.height; text: "Open the page"; outlined: true; pill: true; onClicked: Qt.openUrlExternally("https://discord.com/developers/applications") }
        }
        Ink {
            width: parent.width
            visible: prefs.discordOn && text !== ""
            color: app.wrong ? Theme.rose : Theme.muted
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            text: app.wrong ? "An application ID is 15 to 21 digits." : prefs.discordId ? win.discord : "Paste the ID to start."
        }
    }
}
