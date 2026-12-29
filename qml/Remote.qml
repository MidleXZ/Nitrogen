import QtQuick

// A code that opens the remote on a phone. The remote stays on after this closes, until it is turned off.
Sheet {
    id: sheet
    width: 460
    padding: Theme.s8
    readonly property var rows: win.remote?.rows || []
    function start() {
        open()
        if (!win.remote || win.remote.error)
            win.send("remote", { net: desktop.network() })
    }
    contentItem: Column {
        spacing: Theme.s6
        Column {
            width: parent.width
            spacing: Theme.s1
            Ink { width: parent.width; font.bold: true; font.pixelSize: Theme.sectionPx; text: win.remote?.error ? "The remote couldn’t start" : "Phone remote" }
            Ink { width: parent.width; color: win.remote?.error ? Theme.rose : Theme.muted; wrapMode: Text.Wrap; elide: Text.ElideNone; text: win.remote?.error || "Scan this with your phone’s camera. The phone has to be on the same Wi-Fi. No app needed." }
        }
        Rectangle {
            id: plate
            readonly property int count: sheet.rows.length
            readonly property int cell: Math.floor(292 / Math.max(1, count + 8))
            visible: count > 0
            anchors.horizontalCenter: parent.horizontalCenter
            width: cell * (count + 8)
            height: width
            radius: Theme.rCard
            color: Theme.ink
            Accessible.role: Accessible.Graphic
            Accessible.name: "QR code for " + (win.remote?.url || "")
            Canvas {
                anchors.centerIn: parent
                width: plate.cell * plate.count
                height: width
                property var rows: sheet.rows
                onRowsChanged: requestPaint()
                onPaint: {
                    const c = getContext("2d"), n = rows.length, s = plate.cell
                    c.reset()
                    c.fillStyle = Theme.base
                    // The three corners stay solid, because cameras look for them.
                    const corner = (x, y) => (x < 7 || x >= n - 7) && y < 7 || x < 7 && y >= n - 7
                    for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) {
                        if (rows[y][x] !== "1") continue
                        if (corner(x, y)) c.fillRect(x * s, y * s, s, s)
                        else { c.beginPath(); c.arc((x + 0.5) * s, (y + 0.5) * s, s * 0.48, 0, Math.PI * 2); c.fill() }
                    }
                }
            }
        }
        Ink { width: parent.width; visible: plate.count > 0; color: Theme.muted; font.pixelSize: Theme.smallPx; wrapMode: Text.Wrap; elide: Text.ElideNone; text: "Anyone with this code on your network can play, skip, like and change the volume. Each time you turn the remote on it gets a new code." }
        Row {
            anchors.right: parent.right
            spacing: Theme.s2
            Act { visible: plate.count > 0; pill: true; text: "Copy address"; onClicked: { desktop.copy(win.remote.url); win.toast("Address copied") } }
            Act { visible: plate.count > 0; pill: true; text: "Turn off"; onClicked: { win.send("remote"); sheet.close() } }
            Act { pill: true; primary: true; text: win.remote?.error ? "Try again" : "Done"; onClicked: win.remote?.error ? sheet.start() : sheet.close() }
        }
    }
}
