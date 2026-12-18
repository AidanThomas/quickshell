pragma Singleton

import QtQuick
import Quickshell

Singleton {
    readonly property string fontFamily: "RobotoMono Nerd Font Propo"

    // Base surfaces
    readonly property color glassBarSurface: "#48111620"
    readonly property color glassFrameSurface: "#32111620"
    readonly property color islandSurface: "#B8151924"
    readonly property color islandSurfaceHover: "#D21E2433"
    readonly property color islandSurfaceActive: "#D920293A"
    readonly property color secondarySurface: "#D12B2852"
    readonly property color popupSurface: "#D9111621"
    readonly property color popupSurfaceRaised: "#E71C2230"
    readonly property color glassEdgeHighlight: "#30FFFFFF"
    readonly property color glassSheen: "#14FFFFFF"
    readonly property color shadowColor: "#52000000"

    // Borders
    readonly property color borderDefault: "#24FFFFFF"
    readonly property color borderHover: "#55FFFFFF"
    readonly property color borderSubtle: "#16FFFFFF"

    // Typography
    readonly property color textPrimary: "#F5F7FF"
    readonly property color textMuted: "#AAB2C5"
    readonly property real iconUnavailableOpacity: 0.45

    // Semantic accents
    readonly property color accentCyan: "#2DEBFF"
    readonly property color accentBlue: "#7C6CFF"
    readonly property color accentAmber: "#FFCC33"
    readonly property color accentRed: "#FF4D78"
    readonly property color accentPrivacy: "#F3A3DD"

    // Ambient telemetry
    readonly property color visualizerBar: "#44D7FF"
    readonly property color visualizerPeak: "#A76BFF"

    // Shared island geometry
    readonly property int topBarHeight: 52
    readonly property int islandHeight: 36
    readonly property int islandRadius: 18
    readonly property int barSegmentRadius: 14
    readonly property int popupRadius: barSegmentRadius
    readonly property int surfaceCutSize: 0
    readonly property int islandBorderWidth: 1
    readonly property int islandPaddingHorizontal: 10
    readonly property int islandPaddingVertical: 4
    readonly property int islandGap: 10
    // Match Hyprland's configured gaps_out so floating shell surfaces share
    // the same distance from output edges as tiled windows.
    readonly property int screenEdgeGap: 10
    // Keep expanded-surface framing in the same rhythm as the gaps between
    // compact pill widgets in the bar.
    readonly property int canopyBackingMargin: islandGap

    // Semantic motion roles. Reduced-motion resolution belongs to
    // MotionPreferences so these values continue to describe normal motion.
    readonly property int motionFeedbackDuration: 140
    readonly property int motionStateDuration: 240
    readonly property int motionSpatialDuration: 360
    readonly property int motionDisclosureDuration: 240
    readonly property int motionTransientDuration: 240
    readonly property int motionAmbientDuration: 45

    readonly property int motionFeedbackEasing: Easing.OutCubic
    readonly property int motionStateEasing: Easing.InOutCubic
    readonly property int motionSpatialEasing: Easing.InOutCubic
    readonly property int motionDisclosureEasing: Easing.InOutCubic
    readonly property int motionTransientEasing: Easing.OutCubic
    readonly property int motionAmbientEasing: Easing.OutCubic

}
