pragma ComponentBehavior: Bound

import qs.components
import qs.config

import QtQuick
import QtQuick.Layouts

Item {
    id: row

    property string iconName: ""
    property string title: ""
    property string detail: ""
    property string value: ""
    property color tone: Theme.textMuted
    property bool showRule: true
    property bool actionEnabled: true
    property string actionText: ""
    signal activated(bool keyboard)

    Layout.fillWidth: true
    implicitHeight: Math.max(40, rowContent.implicitHeight + 12)

    Rectangle {
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
        }
        height: 1
        color: Theme.borderSubtle
        visible: row.showRule
    }

    RowLayout {
        id: rowContent
        width: parent.width - 16
        anchors.centerIn: parent
        spacing: 9

        ShellIcon {
            name: row.iconName
            iconSize: 15
            color: row.tone
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            Text {
                Layout.fillWidth: true
                text: row.title
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: Theme.textPrimary
                font.family: Theme.fontFamily
                font.pixelSize: 13
                font.weight: Font.DemiBold
            }

            Text {
                Layout.fillWidth: true
                visible: text.length > 0
                text: row.detail
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                color: Theme.textMuted
                font.family: Theme.fontFamily
                font.pixelSize: 11
            }
        }

        Text {
            visible: text.length > 0
            text: row.value
            color: row.tone
            font.family: Theme.fontFamily
            font.pixelSize: 10
        }

        DispatchButton {
            visible: text.length > 0
            enabled: row.actionEnabled
            text: row.actionText
            accessibleLabel: text + " · " + row.title
            onClicked: row.activated(visualFocus)
        }
    }
}
