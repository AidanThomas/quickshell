pragma ComponentBehavior: Bound

import qs.config

import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: group

    property string title: ""
    default property alias rows: groupRows.data

    Layout.fillWidth: true
    spacing: 6

    Text {
        text: group.title
        color: Theme.textMuted
        font.family: Theme.fontFamily
        font.pixelSize: 10
        font.weight: Font.DemiBold
        font.letterSpacing: 1
        font.capitalization: Font.AllUppercase
        Accessible.role: Accessible.Heading
    }

    ColumnLayout {
        id: groupRows
        Layout.fillWidth: true
        spacing: 0
    }
}
