pragma ComponentBehavior: Bound

import qs.config

import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: root
    implicitWidth: bars.implicitWidth
    implicitHeight: Theme.islandHeight - Theme.islandPaddingVertical * 2

    property int barCount: 32
    property bool active: true
    property bool fillWidth: false
    property real barWidth: 2

    function resetLevels(): void {
        for (let i = 0; i < levels.count; i++)
            levels.setProperty(i, "level", 0);
    }

    function barColor(level) {
        const mix = Math.max(0, Math.min(1, level)) * 0.3;
        return Qt.rgba(
            Theme.visualizerBar.r * (1 - mix) + Theme.visualizerPeak.r * mix,
            Theme.visualizerBar.g * (1 - mix) + Theme.visualizerPeak.g * mix,
            Theme.visualizerBar.b * (1 - mix) + Theme.visualizerPeak.b * mix,
            1
        );
    }

    ListModel {
        id: levels
    }

    Component.onCompleted: {
        for (let i = 0; i < root.barCount; i++) {
            levels.append({
                "level": 0
            });
        }
    }

    Process {
        id: cava
        property bool retryEnabled: true

        running: root.active && retryEnabled && !MotionPreferences.reducedMotion
        command: ["cava", "-p", Quickshell.shellPath("config/cava.conf")]

        // Quickshell can start before PipeWire is ready. Cava exits when that
        // happens, so retry instead of leaving the visualizer permanently idle.
        onExited: {
            retryEnabled = false;
            if (root.active && !MotionPreferences.reducedMotion)
                cavaRestartTimer.restart();
        }

        stdout: SplitParser {
            onRead: data => {
                const values = data.trim().split(";");

                for (let i = 0; i < values.length && i < levels.count; i++) {
                    const value = Number(values[i]);
                    levels.setProperty(i, "level", value / 100);
                }
            }
        }
    }

    Timer {
        id: cavaRestartTimer
        interval: 2000
        onTriggered: cava.retryEnabled = true
    }

    Connections {
        target: MotionPreferences

        function onReducedMotionChanged(): void {
            if (MotionPreferences.reducedMotion) {
                cavaRestartTimer.stop();
                root.resetLevels();
            } else if (root.active) {
                cava.retryEnabled = true;
            }
        }
    }

    onActiveChanged: {
        if (root.active && !MotionPreferences.reducedMotion) {
            cava.retryEnabled = true;
        } else {
            cavaRestartTimer.stop();
            root.resetLevels();
        }
    }

    Row {
        id: bars
        anchors.verticalCenter: parent.verticalCenter
        width: root.fillWidth ? root.width : implicitWidth
        spacing: root.fillWidth && root.barCount > 1
            ? Math.max(1, (width - root.barCount * root.barWidth) / (root.barCount - 1))
            : 1

        Repeater {
            model: levels

            Rectangle {
                required property real level

                width: root.barWidth
                height: 2 + level * (root.height - 2)
                anchors.verticalCenter: parent.verticalCenter
                color: root.barColor(level)
                opacity: 0.4 + level * 0.55
                radius: 1

                Behavior on height {
                    enabled: !MotionPreferences.reducedMotion
                    NumberAnimation {
                        duration: Theme.motionAmbientDuration
                        easing.type: Theme.motionAmbientEasing
                    }
                }

                Behavior on opacity {
                    enabled: !MotionPreferences.reducedMotion
                    NumberAnimation {
                        duration: Theme.motionAmbientDuration
                        easing.type: Theme.motionAmbientEasing
                    }
                }
            }
        }
    }
}
