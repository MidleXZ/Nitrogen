import QtQuick
import QtQuick.Layouts

// What the listener played. Every number comes from the list of plays on this computer.
Item {
    id: page
    property alias view: scroll
    property int span: 0
    readonly property var tally: win.recap || null
    readonly property bool ready: !!tally
    readonly property bool blank: ready && !tally.plays
    readonly property var spans: ["This month", "This year", "All time"]
    function ask() {
        const now = new Date();
        const since = span === 0 ? new Date(now.getFullYear(), now.getMonth(), 1) : span === 1 ? new Date(now.getFullYear(), 0, 1) : null;
        win.send("recap", { since: since ? Math.floor(since.getTime() / 1000) : 0, offset: -now.getTimezoneOffset() * 60 });
    }
    onSpanChanged: ask()
    Component.onCompleted: ask()
    Arrival { id: arrive; blocks: 4 }
    component Stat: Column {
        property string value
        property string label
        Ink { text: parent.value; numeric: true; font.pixelSize: Theme.titlePx; font.bold: true }
        Ink { text: parent.label; color: Theme.muted }
    }
    ColumnLayout {
        anchors.fill: parent
        spacing: Theme.s4
        RowLayout {
            Layout.fillWidth: true
            Layout.rightMargin: Theme.s3
            spacing: Theme.s3
            opacity: arrive.of(0)
            Act { Layout.leftMargin: -Theme.s2; glyph: "arrow-left"; hint: "Back"; onClicked: win.back() }
            Ink { Layout.fillWidth: true; text: "Nitrogen Recap"; font.bold: true; font.pixelSize: Theme.titlePx; Layout.preferredHeight: Theme.titleLine }
            Act { visible: page.ready && !page.blank; text: "Share"; glyph: "share-2"; pill: true; outlined: true; onClicked: shareSheet.get().recap(page.tally, page.spans[page.span]) }
            Segments { cell: 98; options: page.spans; current: page.span; onPicked: index => page.span = index }
        }
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            StateMessage {
                anchors.centerIn: parent
                width: Math.min(parent.width, 480)
                height: implicitHeight
                visible: page.blank
                centered: true
                art: "chart-column"
                title: page.span === 2 ? "Your Recap starts now" : "Nothing played in this time yet"
                message: "Songs you play for a while are counted here, on this computer only."
                onTriggered: win.focusSearch()
            }
            ScrollPage {
                id: scroll
                anchors.fill: parent
                visible: page.ready && !page.blank
                contentHeight: stack.height + Theme.s16
                Column {
                    id: stack
                    width: scroll.width - Theme.s3
                    spacing: Theme.s12
                    Flow {
                        width: parent.width
                        spacing: Theme.s12
                        opacity: arrive.of(1)
                        Column {
                            // The digits leave room for descenders they never have.
                            spacing: -Theme.s4
                            Wordmark { size: Math.min(150, page.width * 0.13); pitch: Math.max(3, Math.round(size / 24 * dpr)); text: Math.round((page.tally?.secs || 0) / 60).toLocaleString(Qt.locale("en_US"), "f", 0) }
                            Ink { text: "minutes of music"; font.pixelSize: Theme.sectionPx; font.bold: true }
                        }
                        Grid {
                            topPadding: Theme.s6
                            columns: 2
                            columnSpacing: Theme.s12
                            rowSpacing: Theme.s4
                            Stat { value: page.tally?.plays || 0; label: page.tally?.plays === 1 ? "play" : "plays" }
                            Stat { value: page.tally?.artistCount || 0; label: page.tally?.artistCount === 1 ? "artist" : "artists" }
                            Stat { value: page.tally?.days || 0; label: page.tally?.days === 1 ? "day with music" : "days with music" }
                            Stat { value: page.tally?.streak || 0; label: "days in a row" }
                        }
                    }
                    Grid {
                        id: pair
                        readonly property bool wide: width >= 900
                        width: parent.width
                        columns: wide ? 2 : 1
                        spacing: Theme.s12
                        opacity: arrive.of(2)
                        readonly property real cell: wide ? (width - spacing) / 2 : width
                        Column {
                            width: pair.cell
                            spacing: Theme.s2
                            SectionTitle { text: "Your songs" }
                            Repeater {
                                model: page.tally?.songs.slice(0, 5) || []
                                Item {
                                    required property var modelData
                                    required property int index
                                    width: parent.width
                                    height: 56
                                    SongRow { width: parent.width - 76; dense: true; song: parent.modelData.song; position: parent.index }
                                    Ink { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; numeric: true; color: Theme.mint; font.bold: true; text: parent.modelData.plays + (parent.modelData.plays === 1 ? " play" : " plays") }
                                }
                            }
                        }
                        Column {
                            width: pair.cell
                            spacing: Theme.s2
                            SectionTitle { text: "Your artists" }
                            Repeater {
                                model: page.tally?.artists.slice(0, 5) || []
                                Item {
                                    id: star
                                    required property var modelData
                                    required property int index
                                    width: parent.width
                                    height: 56
                                    Art { id: face; width: 44; height: 44; anchors.verticalCenter: parent.verticalCenter; rounding: 22; url: star.modelData.cover || "" }
                                    Column {
                                        x: 60
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: parent.width - x
                                        spacing: 6
                                        RowLayout {
                                            width: parent.width
                                            Ink { Layout.fillWidth: true; text: star.modelData.name; font.bold: true; font.pixelSize: Theme.cardPx }
                                            Ink { text: Math.max(1, Math.round(star.modelData.secs / 60)) + " min"; numeric: true; color: Theme.muted }
                                        }
                                        Rectangle {
                                            width: Math.max(8, parent.width * star.modelData.secs / Math.max(1, page.tally.artists[0].secs) * arrive.of(3))
                                            height: 8
                                            radius: 4
                                            color: Theme.jade
                                            Matrix { anchors.fill: parent; mode: 1 }
                                        }
                                    }
                                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                                    TapHandler { onTapped: win.artistPage(star.modelData.name, star.modelData.name) }
                                }
                            }
                        }
                    }
                    Column {
                        width: parent.width
                        spacing: Theme.s4
                        opacity: arrive.of(3)
                        SectionTitle { text: "Badges" }
                        Grid {
                            id: shelf
                            width: parent.width
                            columns: width >= 1000 ? 6 : 4
                            columnSpacing: Theme.s4
                            rowSpacing: Theme.s6
                            Repeater {
                                model: page.tally?.badges || []
                                Column {
                                    id: badge
                                    required property var modelData
                                    readonly property bool earned: modelData.have >= modelData.want
                                    width: (shelf.width + shelf.columnSpacing) / shelf.columns - shelf.columnSpacing
                                    spacing: 2
                                    Accessible.role: Accessible.StaticText
                                    Accessible.name: modelData.name + ", " + modelData.what + (earned ? ", earned" : ", " + modelData.have + " of " + modelData.want)
                                    DotGlyph { width: 96; height: 96; x: -Theme.s2; glyph: badge.modelData.glyph; opacity: badge.earned ? 1 : 0.28 }
                                    Ink { width: parent.width; text: badge.modelData.name; font.bold: true; color: badge.earned ? Theme.ink : Theme.muted }
                                    Ink { width: parent.width; text: badge.modelData.what; color: Theme.muted; font.pixelSize: Theme.smallPx; wrapMode: Text.Wrap; elide: Text.ElideNone }
                                    Ink { visible: !badge.earned; text: badge.modelData.have.toLocaleString(Qt.locale("en_US"), "f", 0) + " of " + badge.modelData.want.toLocaleString(Qt.locale("en_US"), "f", 0); numeric: true; color: Theme.mint; font.pixelSize: Theme.smallPx }
                                }
                            }
                        }
                    }
                    Column {
                        width: parent.width
                        spacing: Theme.s4
                        opacity: arrive.of(3)
                        SectionTitle { text: "When you listen" }
                        Row {
                            id: day
                            width: Math.min(parent.width, 960)
                            readonly property real most: Math.max(1, ...(page.tally?.hours || [1]))
                            Repeater {
                                model: 24
                                Item {
                                    id: hour
                                    required property int index
                                    readonly property real part: (page.tally?.hours[index] || 0) / day.most
                                    width: day.width / 24
                                    height: 150
                                    Accessible.role: Accessible.StaticText
                                    Accessible.name: index + ":00, " + Math.round((page.tally?.hours[index] || 0) / 60) + " minutes"
                                    // One dot for each tenth of the busiest hour.
                                    Repeater {
                                        model: 10
                                        Rectangle {
                                            required property int index
                                            readonly property bool lit: hour.part * 10 > index
                                            width: lit ? 9 : 4
                                            height: width
                                            radius: width / 2
                                            x: (parent.width - width) / 2
                                            y: 114 - index * 12 - height / 2
                                            color: lit ? Theme.mix(Theme.blue, Theme.mint, index / 9) : Theme.track
                                        }
                                    }
                                    Ink { anchors.horizontalCenter: parent.horizontalCenter; y: 126; visible: hour.index % 6 === 0; text: hour.index === 0 ? "12 AM" : hour.index < 12 ? hour.index + " AM" : hour.index === 12 ? "12 PM" : (hour.index - 12) + " PM"; color: Theme.muted; font.pixelSize: Theme.smallPx }
                                    HoverHandler { id: over }
                                    Tip { target: hour; label: Math.round((page.tally?.hours[hour.index] || 0) / 60) + " min"; wanted: over.hovered }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
