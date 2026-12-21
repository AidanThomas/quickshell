pragma ComponentBehavior: Bound

import qs.components
import qs.config

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts

Controls.Button {
    id: button

    property string iconName: ""
    property string trailingIconName: ""
    property bool emphasized: false
    property bool framed: true
    property string accessibleLabel: text
    property url imageSource: ""
    property int labelAlignment: Text.AlignHCenter
    property real labelPixelSize: framed ? 11 : (iconName.length > 0 ? 12 : 9)

    implicitHeight: 29
    padding: 7
    leftPadding: 8
    rightPadding: 8
    focusPolicy: Qt.StrongFocus
    hoverEnabled: true
    Accessible.name: accessibleLabel

    function blueTint(opacity: real): color {
        const color = Theme.accentBlue;
        return Qt.rgba(color.r, color.g, color.b, opacity);
    }

    background: Rectangle {
        radius: 7
        color: button.down ? Theme.islandSurfaceActive
            : (button.hovered ? Theme.islandSurfaceHover
                : (button.emphasized ? button.blueTint(button.framed ? 0.16 : 0.08)
                    : (button.framed ? Theme.islandSurface : "transparent")))
        border.width: button.visualFocus ? 2 : (button.framed ? 1 : 0)
        border.color: button.visualFocus ? Theme.textPrimary
            : (button.emphasized ? button.blueTint(0.42) : Theme.borderDefault)

        Behavior on color {
            ColorAnimation {
                duration: MotionPreferences.duration(Theme.motionFeedbackDuration)
                easing.type: Theme.motionFeedbackEasing
            }
        }
    }

    contentItem: RowLayout {
        spacing: 4
        opacity: button.enabled ? 1 : Theme.iconUnavailableOpacity

        ShellIcon {
            visible: button.iconName.length > 0
            name: button.iconName
            iconSize: 13
            color: button.emphasized ? Theme.textPrimary : Theme.textMuted
        }

        Image {
            visible: button.imageSource.toString().length > 0 && status === Image.Ready
            Layout.preferredWidth: 16
            Layout.preferredHeight: 16
            source: button.imageSource
            sourceSize: Qt.size(32, 32)
            fillMode: Image.PreserveAspectFit
        }

        Text {
            Layout.fillWidth: true
            text: button.text
            color: button.emphasized || button.framed || button.hovered ? Theme.textPrimary : Theme.textMuted
            font.family: Theme.fontFamily
            font.pixelSize: button.labelPixelSize
            font.weight: Font.DemiBold
            horizontalAlignment: button.labelAlignment
            textFormat: Text.PlainText
            elide: Text.ElideRight
        }

        ShellIcon {
            visible: button.trailingIconName.length > 0
            name: button.trailingIconName
            iconSize: 13
            color: button.emphasized ? Theme.textPrimary : Theme.textMuted
        }

    }

    HoverHandler { cursorShape: button.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor }
}
