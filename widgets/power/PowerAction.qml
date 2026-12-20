pragma ComponentBehavior: Bound
import qs.components
import qs.config
import QtQuick
import QtQuick.Controls as Controls

Controls.Button {
    id: button
    required property var sessionAction
    property bool compact: false
    padding: compact ? 5 : 8
    implicitHeight: Math.max(compact ? 60 : 74, buttonContent.implicitHeight + topPadding + bottomPadding)
    text: sessionAction.title
    enabled: !PowerSession.busy && PowerSession.available(sessionAction.key)
    focusPolicy: Qt.StrongFocus
    hoverEnabled: true
    Accessible.name: text
    Accessible.description: PowerSession.availabilityText(sessionAction.key)

    readonly property color tone: sessionAction.key === "PowerOff" ? Theme.accentRed
        : sessionAction.confirmation ? Theme.accentAmber : Theme.textPrimary

    background: Rectangle {
        radius: Theme.popupRadius
        color: button.down ? Theme.islandSurfaceActive
            : button.hovered ? Theme.islandSurfaceHover : Theme.islandSurface
        border.width: button.visualFocus ? 2 : 1
        border.color: button.visualFocus ? Theme.accentCyan
            : button.hovered ? button.tone : Theme.borderDefault
        Behavior on color {
            ColorAnimation { duration: MotionPreferences.duration(Theme.motionFeedbackDuration) }
        }
    }

    contentItem: Item {
        Column {
            id: buttonContent
            anchors.centerIn: parent
            width: parent.width
            spacing: button.compact ? 4 : 7
            opacity: button.enabled ? 1 : Theme.iconUnavailableOpacity
            ShellIcon {
                anchors.horizontalCenter: parent.horizontalCenter
                name: button.sessionAction.icon
                iconSize: button.compact ? 19 : 23
                color: button.hovered ? button.tone : Theme.textPrimary
            }
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: button.text
                color: Theme.textPrimary
                font.family: Theme.fontFamily
                font.pixelSize: 12
            }
            Text {
                width: parent.width
                visible: text.length > 0
                text: PowerSession.availabilityText(button.sessionAction.key)
                wrapMode: Text.WordWrap
                horizontalAlignment: Text.AlignHCenter
                color: Theme.textMuted
                font.family: Theme.fontFamily
                font.pixelSize: 10
            }
        }
    }

    Keys.onReturnPressed: event => {
        if (!event.isAutoRepeat)
            button.clicked();
    }
    Keys.onEnterPressed: event => {
        if (!event.isAutoRepeat)
            button.clicked();
    }
    onClicked: PowerSession.select(sessionAction.key)
}
