import QtQuick

// Two columns of preferences on a wide page, one on a narrow page.
Grid {
    readonly property bool wide: width >= 1040
    readonly property real cell: wide ? (width - columnSpacing) / 2 : width
    width: parent ? parent.width : 0
    columns: wide ? 2 : 1
    columnSpacing: Theme.s16
    rowSpacing: Theme.s8
}
