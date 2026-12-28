import QtQuick

Item {
    id: art
    property string url
    property real rounding: width >= 88 ? Theme.rCard : Theme.rButton
    readonly property int pixels: Math.max(32, Math.min(1024, Math.ceil(width * Screen.devicePixelRatio / 32) * 32))
    readonly property bool loaded: picture.status === Image.Ready
    // Set while the page is still finding out which cover belongs here.
    property bool busy: false
    readonly property bool waiting: busy || picture.status === Image.Loading
    property string last
    // The next cover grows out of dots over the one before.
    onUrlChanged: {
        if (win.moving && last && picture.filled)
            before.url = last;
        Qt.callLater(settle);
    }
    function settle() {
        // The page can close before a delayed call arrives.
        if (typeof win === "undefined" || picture.status === Image.Loading)
            return;
        last = loaded ? url : "";
        if (loaded && win.moving && before.url && before.url !== url)
            fade.restart();
        else if (!fade.running)
            before.url = "";
    }
    Loader {
        anchors.fill: parent
        active: !picture.filled && !before.active
        sourceComponent: Rectangle {
            radius: art.rounding
            gradient: Gradient {
                GradientStop { position: 0; color: Theme.surface }
                GradientStop { position: 1; color: Theme.night }
            }
            Matrix { anchors.fill: parent; mode: 4; visible: !art.waiting }
        }
    }
    Loader {
        id: before
        property string url
        anchors.fill: parent
        active: url !== ""
        sourceComponent: Sleeve { url: before.url; pixels: art.pixels; corner: art.rounding }
    }
    Sleeve {
        id: picture
        anchors.fill: parent
        url: art.url
        pixels: art.pixels
        corner: art.rounding
        onStatusChanged: art.settle()
        NumberAnimation {
            id: fade
            target: picture
            property: "progress"
            from: 0
            to: 1
            duration: win.moving ? Math.round(Theme.pageMs * (art.width > 160 ? 2 : 1.3)) : 0
            onFinished: before.url = ""
        }
    }
    // A cover that replaces another one fades over it instead.
    Loading {
        busy: art.waiting && !picture.filled
        rounding: art.rounding
        shape: art.rounding * 2 >= art.width ? Skeleton.Rings : art.width >= 88 ? Skeleton.Record : Skeleton.Plain
    }
}
