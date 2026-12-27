import qs.config

import QtQuick
import QtQuick.Effects

Item {
    id: root

    required property string name

    property color color: Theme.textPrimary
    property real iconSize: 16
    property point opticalOffset: Qt.point(0, 0)
    property bool unavailable: false
    property bool preserveSourceColors: false

    readonly property var semanticSources: ({
        "action.check": "check-fill-mask.svg",
        "action.dismiss": "x-fill-mask.svg",
        "action.partial": "minus-fill-mask.svg",
        "action.unchecked": "circle-fill-mask.svg",
        "audio.microphone": "microphone-fill-mask.svg",
        "audio.microphoneMuted": "microphone-slash-fill-mask.svg",
        "audio.muted": "speaker-x-fill-mask.svg",
        "audio.volumeHigh": "speaker-high-fill-mask.svg",
        "audio.volumeLow": "speaker-low-fill-mask.svg",
        "calendar.today": "calendar-fill-mask.svg",
        "device.select": "caret-down-fill-mask.svg",
        "media.next": "skip-forward-fill-mask.svg",
        "media.nextGradient": "skip-forward-gradient.svg",
        "media.pause": "pause-fill-mask.svg",
        "media.pauseGradient": "pause-gradient.svg",
        "media.play": "play-fill-mask.svg",
        "media.playGradient": "play-gradient.svg",
        "media.previous": "skip-back-fill-mask.svg",
        "media.previousGradient": "skip-back-gradient.svg",
        // Keep a dedicated asset URL so Qt does not reuse an older rasterized mask.
        "navigation.search": "magnifying-glass-mask.svg",
        "navigation.next": "caret-right-fill-mask.svg",
        "navigation.previous": "caret-left-fill-mask.svg",
        "navigation.command": "terminal-window-fill-mask.svg",
        "notifications.default": "bell-fill-mask.svg",
        "notifications.ringing": "bell-ringing-fill-mask.svg",
        "notifications.muted": "bell-slash-fill-mask.svg",
        "notifications.dnd": "moon-fill-mask.svg",
        "notifications.dismiss": "trash-fill-mask.svg",
        "notifications.markRead": "check-bold-mask.svg",
        "session.lock": "lock-key-fill-mask.svg",
        "session.suspend": "moon-fill-mask.svg",
        "session.logout": "sign-out-fill-mask.svg",
        "session.restart": "arrow-clockwise-fill-mask.svg",
        "session.power": "power-fill-mask.svg",
        "system.applications": "squares-four-fill-mask.svg",
        "system.attention": "warning-circle-fill-mask.svg",
        "system.batteryCharging": "battery-charging-vertical-fill-mask.svg",
        "system.batteryEmpty": "battery-vertical-empty-fill-mask.svg",
        "system.batteryLow": "battery-vertical-low-fill-mask.svg",
        "system.batteryMedium": "battery-vertical-medium-fill-mask.svg",
        "system.batteryHigh": "battery-vertical-high-fill-mask.svg",
        "system.batteryFull": "battery-vertical-full-fill-mask.svg",
        "system.bluetooth": "bluetooth-fill-mask.svg",
        "system.caffeine": "coffee-fill-mask.svg",
        "system.camera": "video-camera-fill-mask.svg",
        "system.controls": "cpu-fill-mask.svg",
        "system.desktop": "desktop-fill-mask.svg",
        "system.ethernet": "network-fill-mask.svg",
        "system.ethernetOffline": "network-slash-fill-mask.svg",
        "system.network": "globe-simple-fill-mask.svg",
        "system.networkAlert": "warning-circle-fill-mask.svg",
        "system.privacy": "shield-fill-mask.svg",
        "system.screenshare": "screencast-fill-mask.svg",
        "system.upload": "caret-up-fill-mask.svg",
        "system.download": "caret-down-fill-mask.svg",
        "system.vpn": "lock-key-fill-mask.svg",
        "system.wifi": "wifi-high-fill-mask.svg",
        "system.wifiOffline": "wifi-slash-fill-mask.svg"
    })
    readonly property string assetName: semanticSources[name] ?? ""

    implicitWidth: iconSize
    implicitHeight: iconSize
    opacity: unavailable ? Theme.iconUnavailableOpacity : 1

    Image {
        id: sourceImage

        anchors.centerIn: parent
        anchors.horizontalCenterOffset: root.opticalOffset.x
        anchors.verticalCenterOffset: root.opticalOffset.y
        width: root.iconSize
        height: root.iconSize
        source: root.assetName.length > 0
            ? Qt.resolvedUrl("../assets/icons/" + root.assetName)
            : ""
        // Qt rasterizes SVG images at sourceSize before applying effects.
        // Supersample once so small filled silhouettes retain crisp edges.
        sourceSize: Qt.size(Math.ceil(root.iconSize * 2), Math.ceil(root.iconSize * 2))
        fillMode: Image.PreserveAspectFit
        smooth: true
        mipmap: false
        cache: false
        layer.enabled: true
        layer.textureSize: Qt.size(Math.ceil(width * 2), Math.ceil(height * 2))
        layer.smooth: true
        layer.effect: MultiEffect {
            // Gradient and multicolour assets opt out of the normal semantic tint.
            colorization: root.preserveSourceColors ? 0 : 1
            colorizationColor: root.color
        }
    }

    Behavior on opacity {
        NumberAnimation {
            duration: MotionPreferences.duration(Theme.motionStateDuration)
            easing.type: Theme.motionStateEasing
        }
    }
}
