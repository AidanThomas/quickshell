import qs.components
import qs.config

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import Quickshell

FocusScope {
    id: root

    required property ShellScreen output
    required property LockAuthentication authentication
    required property date date
    property bool primary: true
    readonly property bool showControls: primary || activeFocus
    readonly property real preferredScale: Math.max(1, Math.min(width / 1920, height / 1080))
    readonly property real contentScale: Math.min(preferredScale,
        Math.max(1, width - 48) / panel.width,
        Math.max(1, height - 96) / Math.max(1, panel.implicitHeight))
    readonly property string fallbackWallpaper: (Quickshell.env("HOME") ?? "") + "/.wallpapers/sakura-lake.png"

    focus: true

    function submit(): void {
        if (authentication.retryAllowed) {
            authentication.begin();
            return;
        }
        if (!authentication.acceptingResponse || password.text.length === 0)
            return;

        const response = password.text;
        password.clear();
        authentication.submit(response);
    }

    onActiveFocusChanged: {
        if (activeFocus)
            password.forceActiveFocus(Qt.OtherFocusReason);
        else
            password.clear();
    }

    SessionBackdrop {
        anchors.fill: parent
        output: root.output
        wallpaperPath: WallpaperSource.pathsByOutput[root.output?.name] ?? root.fallbackWallpaper
        synchronousWallpaper: true
        contentScale: root.contentScale
        showLogo: root.showControls
    }

    ColumnLayout {
        id: panel

        width: 420
        anchors.centerIn: parent
        scale: root.contentScale
        spacing: root.height < 650 ? 12 : 28
        visible: root.showControls

        ClockReadout {
            Layout.alignment: Qt.AlignHCenter
            date: root.date
            timePixelSize: root.height < 650 ? 52 : 76
        }

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 8

            NixLogo {
                iconSize: 23
                Layout.preferredWidth: iconSize
                Layout.preferredHeight: iconSize
            }

            Text {
                text: Quickshell.env("USER") ?? ""
                textFormat: Text.PlainText
                color: Theme.textPrimary
                font.family: Theme.fontFamily
                font.pixelSize: 14
                font.weight: Font.Medium
            }
        }

        Controls.TextField {
            id: password

            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 320
            Layout.preferredHeight: 44
            focus: true
            readOnly: !root.authentication.acceptingResponse
            echoMode: root.authentication.responseVisible ? TextInput.Normal : TextInput.Password
            inputMethodHints: Qt.ImhHiddenText | Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
            placeholderText: root.authentication.prompt
            placeholderTextColor: Theme.textMuted
            color: Theme.textPrimary
            font.family: Theme.fontFamily
            font.pixelSize: 14
            Accessible.name: "Password"
            selectByMouse: false
            leftPadding: 12
            rightPadding: 12

            Keys.onReturnPressed: root.submit()
            Keys.onEnterPressed: root.submit()
            Keys.onEscapePressed: clear()

            background: Rectangle {
                radius: Theme.islandRadius
                color: Theme.popupSurface
                border.width: Theme.islandBorderWidth
                border.color: root.authentication.failed ? Theme.accentRed
                    : password.activeFocus ? Theme.borderHover : Theme.borderDefault
            }
        }

        Text {
            Layout.alignment: Qt.AlignHCenter
            Layout.fillWidth: true
            Layout.minimumHeight: 20
            horizontalAlignment: Text.AlignHCenter
            text: root.authentication.statusMessage || (root.authentication.busy ? "Authenticating…" : "")
            textFormat: Text.PlainText
            color: root.authentication.failed ? Theme.accentRed : Theme.textMuted
            font.family: Theme.fontFamily
            font.pixelSize: 12
            wrapMode: Text.Wrap
        }
    }
}
