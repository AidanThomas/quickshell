import qs.config
import QtQuick

Row {
    id: root

    required property date date
    property var locale: Qt.locale()
    property int timePixelSize: 22
    readonly property int datePixelSize: Math.round(timePixelSize * 10 / 22)

    spacing: Math.round(timePixelSize * 7 / 22)

    Row {
        anchors.verticalCenter: parent.verticalCenter
        spacing: 0

        Text {
            anchors.baseline: minuteText.baseline
            text: root.locale.toString(root.date, "HH")
            color: Theme.textPrimary
            font.family: Theme.fontFamily
            font.pixelSize: root.timePixelSize
            font.weight: Font.Bold
            font.letterSpacing: 0
        }

        Text {
            id: minuteText

            text: root.locale.toString(root.date, "mm")
            color: Theme.textPrimary
            font.family: Theme.fontFamily
            font.pixelSize: root.timePixelSize
            font.weight: Font.Light
            font.letterSpacing: 0
        }
    }

    Column {
        anchors.verticalCenter: parent.verticalCenter
        spacing: 0

        Text {
            text: root.locale.toString(root.date, "d MMM")
            color: Theme.textPrimary
            font.family: Theme.fontFamily
            font.pixelSize: root.datePixelSize
            font.weight: Font.Normal
            font.letterSpacing: 0
        }

        Text {
            text: root.locale.toString(root.date, "ddd")
            color: Theme.textMuted
            font.family: Theme.fontFamily
            font.pixelSize: root.datePixelSize
            font.weight: Font.Normal
            font.letterSpacing: 0
        }
    }
}
