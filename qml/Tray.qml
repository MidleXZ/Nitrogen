import QtQuick
import Qt.labs.platform as Native

// Icon beside the clock. The menu works while every window is closed.
Native.SystemTrayIcon {
    visible: prefs.tray
    icon.source: "qrc:/packaging/nitrogen.svg"
    tooltip: win.now ? win.now.title + " · " + win.now.artist : "Nitrogen"
    onActivated: reason => { if (reason === Native.SystemTrayIcon.Trigger || reason === Native.SystemTrayIcon.DoubleClick) win.bringMain() }
    menu: Native.Menu {
        Native.MenuItem { text: "Open Nitrogen"; onTriggered: win.bringMain() }
        Native.MenuSeparator {}
        Native.MenuItem { text: win.playback.status === "Playing" ? "Pause" : "Play"; enabled: !!win.now; onTriggered: win.press("playpause") }
        Native.MenuItem { text: "Next"; enabled: win.queue.length > 1; onTriggered: win.press("next") }
        Native.MenuItem { text: "Previous"; enabled: !!win.now; onTriggered: win.press("previous") }
        Native.MenuItem { text: win.liked(win.now) ? "Unlike" : "Like"; enabled: !!win.now; onTriggered: win.press("like") }
        Native.MenuSeparator {}
        Native.MenuItem { text: "Quit"; onTriggered: win.leave() }
    }
}
