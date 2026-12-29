import QtQuick

// Plays the same song at the same moment on several computers of one network.
Sheet {
    id: sheet
    width: 520
    padding: Theme.s8
    readonly property var room: win.together
    readonly property bool hosting: room?.role === "host"
    readonly property bool following: room?.role === "guest"
    readonly property bool on: hosting || following
    readonly property var people: room?.people || []
    readonly property bool coded: codeField.text.replace(/[^a-z0-9]/gi, "").length === 8
    property alias code: codeField.text
    function join() {
        if (coded)
            win.send("together", { code: codeField.text, net: desktop.network() })
    }
    onOpened: if (!on) codeField.forceActiveFocus()
    contentItem: Column {
        spacing: Theme.s6
        Column {
            width: parent.width
            spacing: Theme.s1
            Ink {
                width: parent.width
                font.bold: true
                font.pixelSize: Theme.sectionPx
                text: sheet.following ? sheet.room.busy ? "Looking for the other computer…" : "Listening with " + sheet.room.name : sheet.people.length ? "Listening with " + sheet.people.join(", ") : "Listen together"
            }
            Ink {
                width: parent.width
                color: sheet.room?.error ? Theme.rose : Theme.muted
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                text: sheet.room?.error ? sheet.room.error
                    : sheet.following ? "The other computer chooses the music. Your volume stays your own."
                    : sheet.hosting ? "Type this code in Nitrogen on the other computer, under Listen together. What you play here plays there too."
                    : "Two computers on the same Wi-Fi play the same song in step. One of them chooses the music."
            }
        }
        Rectangle {
            width: parent.width
            height: 104
            radius: Theme.rButton
            color: Theme.inset
            visible: sheet.hosting && !!sheet.room.code
            Ink {
                anchors.centerIn: parent
                font.pixelSize: 44
                font.bold: true
                font.letterSpacing: 6
                numeric: true
                text: (sheet.room?.code || "").replace(/(.{4})/, "$1 ")
                Accessible.name: "Code " + (sheet.room?.code || "").split("").join(" ")
            }
        }
        Column {
            width: parent.width
            visible: !sheet.on
            spacing: Theme.s4
            Rectangle {
                width: parent.width
                height: 60
                radius: Theme.rButton
                color: Theme.inset
                Column {
                    anchors { left: parent.left; leftMargin: Theme.s4; right: begin.left; rightMargin: Theme.s4; verticalCenter: parent.verticalCenter }
                    Ink { width: parent.width; text: "Choose the music here"; font.bold: true }
                    Ink { width: parent.width; text: "Shows a code for the others"; color: Theme.muted; font.pixelSize: Theme.smallPx }
                }
                Act { id: begin; anchors { right: parent.right; rightMargin: Theme.s3; verticalCenter: parent.verticalCenter } pill: true; outlined: true; text: "Start"; hint: "Choose the music here"; onClicked: win.send("together", { net: desktop.network() }) }
            }
            Row {
                width: parent.width
                spacing: Theme.s2
                Entry {
                    id: codeField
                    width: parent.width - enter.width - Theme.s2
                    height: 52
                    horizontalAlignment: TextInput.AlignHCenter
                    font.pixelSize: Theme.sectionPx
                    font.bold: true
                    font.capitalization: Font.AllUppercase
                    font.letterSpacing: 4
                    maximumLength: 12
                    inputMethodHints: Qt.ImhNoPredictiveText | Qt.ImhUppercaseOnly
                    placeholderText: "Code"
                    Accessible.name: "Code from the other computer"
                    onAccepted: sheet.join()
                }
                Act { id: enter; height: codeField.height; pill: true; primary: true; text: "Join"; enabled: sheet.coded; onClicked: sheet.join() }
            }
        }
        Row {
            anchors.right: parent.right
            spacing: Theme.s2
            Act { visible: sheet.on; pill: true; text: sheet.hosting ? "Stop" : "Leave"; onClicked: win.send("together") }
            Act { pill: true; primary: sheet.on; text: sheet.on ? "Keep listening" : "Close"; onClicked: sheet.close() }
        }
    }
}
