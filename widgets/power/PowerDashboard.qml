pragma ComponentBehavior: Bound
import qs.config
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes

Item {
    id: root

    property bool compact: false
    property real pixelScale: 1
    readonly property real pixelSize: 1 / Math.max(0.25, pixelScale)
    readonly property int padding: compact ? 14 : 24
    readonly property int gap: compact ? Theme.islandGap : 16
    readonly property real memoryUsed: PowerSession.memoryTotal > 0
        ? Math.max(0, PowerSession.memoryTotal - PowerSession.memoryAvailable) : -1
    readonly property real memoryRatio: memoryUsed >= 0 ? memoryUsed / PowerSession.memoryTotal : -1
    readonly property real cacheRatio: PowerSession.memoryTotal > 0
        ? Math.min(1 - memoryRatio, Math.max(0, PowerSession.memoryCache / PowerSession.memoryTotal)) : -1
    readonly property real storageRatio: PowerSession.storageTotal > 0
        ? PowerSession.storageUsed / PowerSession.storageTotal : -1

    implicitWidth: 860
    implicitHeight: quadrants.implicitHeight

    function alignPixel(value: real): real {
        return Math.round(value / pixelSize) * pixelSize;
    }

    function gib(kib: real): string {
        return (kib / 1048576).toFixed(1) + " GiB";
    }

    function uptimeText(seconds: real): string {
        if (seconds < 0)
            return "Unavailable";
        return Math.floor(seconds / 86400) + "d " + Math.floor(seconds % 86400 / 3600)
            + "h " + Math.floor(seconds % 3600 / 60) + "m";
    }

    function focusAction(key: string): void {
        const index = PowerSession.actions.findIndex(action => action.key === key);
        if (index < 0)
            return;
        const button = index < 2 ? temporaryActions.itemAt(index) : endingActions.itemAt(index - 2);
        button?.forceActiveFocus(Qt.TabFocusReason);
    }

    component Caption: Text {
        color: Theme.textMuted
        font.family: Theme.fontFamily
        font.pixelSize: 11
        elide: Text.ElideRight
        Layout.fillWidth: true
    }

    component Reading: Text {
        color: Theme.textPrimary
        font.family: Theme.fontFamily
        font.pixelSize: root.compact ? 26 : 34
        font.weight: Font.Medium
        elide: Text.ElideRight
        Layout.fillWidth: true
    }

    component Quadrant: ColumnLayout {
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        Layout.alignment: Qt.AlignVCenter
        Layout.margins: root.padding
        spacing: root.compact ? 6 : 10
    }

    component Gauge: ColumnLayout {
        id: gauge
        required property string title
        required property real ratio
        required property string detail
        property string secondaryDetail: ""
        property color accent: ratio >= 0.8 ? Theme.accentAmber : Theme.accentBlue

        Layout.fillWidth: true
        Layout.preferredWidth: 1
        spacing: root.compact ? 4 : 6

        Item {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: root.compact ? 66 : 90
            Layout.preferredHeight: Layout.preferredWidth

            Shape {
                id: arc
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                readonly property real stroke: root.compact ? 5 : 7
                readonly property real diameter: Math.max(0, Math.min(width, height) - stroke)

                ShapePath {
                    strokeColor: Theme.borderDefault
                    strokeWidth: arc.stroke
                    fillColor: "transparent"
                    capStyle: ShapePath.FlatCap

                    PathAngleArc {
                        centerX: arc.width / 2
                        centerY: arc.height / 2
                        radiusX: arc.diameter / 2
                        radiusY: arc.diameter / 2
                        startAngle: 135
                        sweepAngle: 270
                        moveToStart: true
                    }
                }

                ShapePath {
                    strokeColor: gauge.ratio > 0 ? gauge.accent : "transparent"
                    strokeWidth: arc.stroke
                    fillColor: "transparent"
                    capStyle: ShapePath.FlatCap

                    PathAngleArc {
                        centerX: arc.width / 2
                        centerY: arc.height / 2
                        radiusX: arc.diameter / 2
                        radiusY: arc.diameter / 2
                        startAngle: 135
                        sweepAngle: Math.max(0, Math.min(1, gauge.ratio)) * 270
                        moveToStart: true
                    }
                }
            }

            Text {
                anchors.centerIn: parent
                text: gauge.ratio >= 0 ? Math.round(gauge.ratio * 100) + "%" : "—"
                color: Theme.textPrimary
                font.family: Theme.fontFamily
                font.pixelSize: root.compact ? 16 : 21
                font.weight: Font.Medium
            }
        }

        Caption {
            text: gauge.title
            horizontalAlignment: Text.AlignHCenter
        }

        Text {
            Layout.fillWidth: true
            text: gauge.detail
            color: Theme.textPrimary
            font.family: Theme.fontFamily
            font.pixelSize: 12
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
        }

        Caption {
            text: gauge.secondaryDetail
            horizontalAlignment: Text.AlignHCenter
            // The storage gauge shares the second detail line's alignment.
        }
    }

    Repeater {
        model: 4

        Rectangle {
            required property int index
            width: (root.width - root.gap) / 2
            height: (root.height - root.gap) / 2
            x: (index % 2) * (width + root.gap)
            y: Math.floor(index / 2) * (height + root.gap)
            radius: Theme.popupRadius
            color: Theme.popupSurface
            border.color: Theme.borderDefault
        }
    }

    GridLayout {
        id: quadrants
        anchors.fill: parent
        columns: 2
        rows: 2
        columnSpacing: root.gap
        rowSpacing: root.gap
        uniformCellWidths: true
        uniformCellHeights: true

        Quadrant {
            Layout.row: 0
            Layout.column: 0

            RowLayout {
                Layout.fillWidth: true
                spacing: 9
                Repeater {
                    id: temporaryActions
                    model: PowerSession.actions.slice(0, 2)

                    PowerAction {
                        required property var modelData
                        sessionAction: modelData
                        compact: root.compact
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.fillHeight: true
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 9
                Repeater {
                    id: endingActions
                    model: PowerSession.actions.slice(2)

                    PowerAction {
                        required property var modelData
                        sessionAction: modelData
                        compact: root.compact
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.fillHeight: true
                    }
                }
            }
        }

        Quadrant {
            Layout.row: 0
            Layout.column: 1

            Caption { text: "CPU utilization" }
            Reading { text: PowerSession.cpu >= 0 ? Math.round(PowerSession.cpu) + "%" : "—" }

            Item {
                id: plot
                Layout.fillWidth: true
                Layout.preferredHeight: root.compact ? 70 : 100

                readonly property real slotWidth: width / PowerSession.historyLength

                Repeater {
                    model: 5
                    Rectangle {
                        required property int index
                        width: plot.width
                        height: root.pixelSize
                        y: root.alignPixel(index * (plot.height - height) / 4)
                        color: Theme.borderSubtle
                    }
                }

                Repeater {
                    model: PowerSession.historyLength

                    Rectangle {
                        id: sample
                        required property int index
                        readonly property int sampleIndex: index - (PowerSession.historyLength - PowerSession.history.length)
                        readonly property real utilization: sampleIndex >= 0
                            ? PowerSession.history[sampleIndex] : -1
                        readonly property color tone: utilization >= 75 ? Theme.accentAmber : Theme.accentCyan

                        anchors.bottom: plot.bottom
                        x: root.alignPixel(index * plot.slotWidth)
                        width: Math.max(0, root.alignPixel((index + 1) * plot.slotWidth - root.pixelSize) - x)
                        height: utilization >= 0
                            ? Math.max(root.pixelSize, root.alignPixel(plot.height * utilization / 100)) : 0
                        radius: Math.min(1, width / 2)
                        antialiasing: true

                        gradient: Gradient {
                            GradientStop { position: 0; color: sample.tone }
                            GradientStop { position: 1; color: Qt.alpha(sample.tone, 0.22) }
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Caption { text: "60s ago"; font.pixelSize: 10 }
                Caption { text: "Now"; font.pixelSize: 10; horizontalAlignment: Text.AlignRight }
            }
        }

        Quadrant {
            Layout.row: 1
            Layout.column: 0

            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                Gauge {
                    title: "Memory"
                    ratio: root.memoryRatio
                    detail: root.memoryUsed >= 0
                        ? (root.memoryUsed / 1048576).toFixed(1) + " / " + root.gib(PowerSession.memoryTotal)
                        : "Unavailable"
                    secondaryDetail: root.cacheRatio >= 0
                        ? Math.round(root.cacheRatio * 100) + "% cache" : ""
                }

                Gauge {
                    title: "Storage"
                    ratio: root.storageRatio
                    accent: ratio >= 0.9 ? Theme.accentAmber : Theme.accentBlue
                    detail: root.storageRatio >= 0 ? root.gib(PowerSession.storageAvailable) + " free" : "Unavailable"
                }
            }
        }

        Quadrant {
            Layout.row: 1
            Layout.column: 1

            Caption { text: "CPU temperature" }
            Reading { text: PowerSession.temperature >= 0 ? Math.round(PowerSession.temperature) + "°C" : "—" }

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 23
                Layout.topMargin: root.compact ? 0 : 8

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: root.alignPixel(6)
                    radius: height / 2
                    antialiasing: true
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: Theme.accentCyan }
                        GradientStop { position: 0.55; color: Theme.accentBlue }
                        GradientStop { position: 0.8; color: Theme.accentAmber }
                        GradientStop { position: 1; color: Theme.accentRed }
                    }
                }

                Rectangle {
                    visible: PowerSession.temperature >= 0
                    anchors.verticalCenter: parent.verticalCenter
                    width: root.alignPixel(3)
                    height: root.alignPixel(16)
                    radius: 1
                    antialiasing: true
                    x: root.alignPixel((parent.width - width) * Math.max(0, Math.min(1, (PowerSession.temperature - 20) / 70)))
                    color: Theme.textPrimary
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Caption { text: PowerSession.temperature >= 0 ? "20°C" : "Unavailable" }
                Caption { text: PowerSession.temperature >= 0 ? "90°C" : ""; horizontalAlignment: Text.AlignRight }
            }

            Flow {
                Layout.fillWidth: true
                Layout.topMargin: root.compact ? 2 : 12
                spacing: 12

                Text {
                    text: "Uptime  " + root.uptimeText(PowerSession.uptime)
                    color: Theme.textMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                }

                Text {
                    text: PowerSession.sessions >= 0 ? "Sessions  " + PowerSession.sessions : "Sessions unavailable"
                    color: Theme.textMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                }

                Text {
                    visible: PowerSession.restartRecommended
                    text: "Restart recommended"
                    color: Theme.accentAmber
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                }
            }
        }
    }

}
