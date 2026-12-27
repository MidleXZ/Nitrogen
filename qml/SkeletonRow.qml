import QtQuick

// The outline of a song row.
Item {
    id: row
    property bool numbered: false
    implicitHeight: numbered ? 52 : Theme.s16
    Skeleton { x: Theme.s2; anchors.verticalCenter: parent.verticalCenter; width: 44; height: 44; visible: !row.numbered }
    Column {
        x: Theme.s16 + Theme.s1
        anchors.verticalCenter: parent.verticalCenter
        spacing: 6
        Skeleton { width: Math.min(240, row.width * 0.42); height: 14 }
        Skeleton { width: Math.min(120, row.width * 0.22); height: 11; visible: !row.numbered }
    }
    Skeleton { visible: row.width > 740; x: row.width * 0.62; anchors.verticalCenter: parent.verticalCenter; width: 150; height: 11 }
}
