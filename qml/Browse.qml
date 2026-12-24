import QtQuick

// Switches between the Home feed and the Library page inside the main panel.
Loader {
    anchors.fill: parent
    source: win.page === "Home" ? "Home.qml" : "LibraryPage.qml"
}
