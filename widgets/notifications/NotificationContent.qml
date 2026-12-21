import qs.config

import QtQuick
import QtQuick.Layouts

Column {
    id: root

    required property bool showTimestamp
    property var notification: null
    property string timestamp: ""
    property int maximumBodyLines: 4
    property bool unread: false

    spacing: 4

    RowLayout {
        width: parent.width
        spacing: 5

        Rectangle {
            visible: root.showTimestamp
            Layout.preferredWidth: 6
            Layout.preferredHeight: 6
            radius: 3
            color: root.notification?.urgency === 2 ? Theme.accentRed
                : (root.unread ? Theme.accentAmber : "transparent")
            border.width: root.unread || root.notification?.urgency === 2 ? 0 : 1
            border.color: Theme.textMuted
        }

        Text {
            Layout.fillWidth: true
            font.family: Theme.fontFamily
            text: (root.notification?.urgency === 2 ? "CRITICAL · " : "")
                + (root.notification?.appName ?? "Unknown application")
            color: root.notification?.urgency === 2 ? Theme.accentRed
                : (root.showTimestamp && !root.unread ? Theme.textMuted : Theme.accentCyan)
            font.pixelSize: 10
            font.weight: Font.DemiBold
            elide: Text.ElideRight
            textFormat: Text.PlainText
        }

        Text {
            visible: root.showTimestamp
            text: root.timestamp
            color: Theme.textMuted
            font.family: Theme.fontFamily
            font.pixelSize: 9
        }
    }

    Text {
        width: parent.width
        font.family: Theme.fontFamily
        font.pixelSize: 12
        text: root.notification?.summary ?? ""
        color: root.showTimestamp && !root.unread ? Theme.textMuted : Theme.textPrimary
        font.weight: root.showTimestamp && !root.unread ? Font.Normal : Font.DemiBold
        elide: Text.ElideRight
        textFormat: Text.PlainText
    }

    Text {
        width: parent.width
        visible: text.length > 0
        font.family: Theme.fontFamily
        font.pixelSize: 11
        text: root.notification?.body ?? ""
        color: Theme.textMuted
        wrapMode: Text.Wrap
        textFormat: Text.PlainText
        maximumLineCount: root.maximumBodyLines
        elide: Text.ElideRight
    }
}
