pragma ComponentBehavior: Bound

import qs.components
import qs.config
import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: root

    required property NetworkActivity activity
    Layout.fillWidth: true
    spacing: 6

    function rateText(rate: real): string {
        if (!activity.previous)
            return "—";
        if (rate >= 1048576)
            return (rate / 1048576).toFixed(1) + " MiB/s";
        return (rate / 1024).toFixed(1) + " KiB/s";
    }

    RowLayout {
        Layout.fillWidth: true
        ShellIcon { name: "system.upload"; color: Theme.accentBlue; iconSize: 13 }
        Text {
            text: "Upload  " + root.rateText(root.activity.latest.upload)
            color: Theme.textPrimary
            font.family: Theme.fontFamily
            font.pixelSize: 11
        }
        Item { Layout.fillWidth: true }
        ShellIcon { name: "system.download"; color: Theme.accentCyan; iconSize: 13 }
        Text {
            text: "Download  " + root.rateText(root.activity.latest.download)
            color: Theme.textPrimary
            font.family: Theme.fontFamily
            font.pixelSize: 11
        }
    }

    Rectangle {
        id: chart
        Layout.fillWidth: true
        implicitHeight: 76
        radius: 7
        color: Theme.popupSurfaceRaised
        border.color: Theme.borderSubtle
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            x: 8
            width: parent.width - 16
            height: 1
            color: Theme.borderDefault
        }
        Row {
            anchors.fill: parent
            anchors.margins: 8
            spacing: 2
            Repeater {
                model: root.activity.samples
                Item {
                    required property var modelData
                    width: Math.max(1, (chart.width - 16 - 2 * (root.activity.samples.length - 1)) / root.activity.samples.length)
                    height: chart.height - 16
                    Rectangle {
                        anchors.bottom: parent.verticalCenter
                        width: parent.width
                        height: 1 + (parent.height / 2 - 2) * root.activity.level(parent.modelData.upload)
                        color: Theme.accentBlue
                        opacity: parent.modelData.upload > 0 ? 0.9 : 0.15
                        radius: 1
                    }
                    Rectangle {
                        anchors.top: parent.verticalCenter
                        width: parent.width
                        height: 1 + (parent.height / 2 - 2) * root.activity.level(parent.modelData.download)
                        color: Theme.accentCyan
                        opacity: parent.modelData.download > 0 ? 0.9 : 0.15
                        radius: 1
                    }
                }
            }
        }
    }
    Text {
        text: "Last 24 seconds · " + root.activity.interfaceName
        color: Theme.textMuted
        font.family: Theme.fontFamily
        font.pixelSize: 10
    }
}
