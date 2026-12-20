pragma ComponentBehavior: Bound

import qs.components
import qs.config
import qs.widgets.system

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import Quickshell.Services.SystemTray

Item {
    id: inspector

    required property DispatchStatus status
    property bool active: false
    property SystemTrayItem selectedItem: null

    readonly property int rowHeight: 42
    readonly property int rowSpacing: 3
    readonly property string selectedTitle: selectedItem?.title || selectedItem?.tooltipTitle
        || selectedItem?.id || "Unknown application"
    readonly property bool selectedAttention: selectedItem?.status === Status.NeedsAttention
    readonly property bool hasMenu: !!selectedItem?.hasMenu && !!selectedItem.menu

    Layout.fillWidth: true
    Layout.fillHeight: true

    function selectItem(item: SystemTrayItem, focusMenu: bool) {
        if (!item || !status.trayItems.includes(item))
            return;

        if (selectedItem !== item) {
            selectedItem = item;
            menuViewport.contentY = 0;
        }
        if (focusMenu)
            menuViewport.forceActiveFocus(Qt.TabFocusReason);
    }

    function ensureSelection() {
        if (!active)
            return;
        if (selectedItem && status.trayItems.includes(selectedItem))
            return;

        const items = status.trayItems;
        selectedItem = items.find(item => item?.status === Status.NeedsAttention) ?? items[0] ?? null;
        menuViewport.contentY = 0;
        const selection = selectedItem;
        Qt.callLater(() => {
            if (!inspector.active || inspector.selectedItem !== selection)
                return;
            const index = inspector.status.trayItems.indexOf(selection);
            listViewport.contentY = Math.max(0, Math.min(
                index * (inspector.rowHeight + inspector.rowSpacing),
                listViewport.contentHeight - listViewport.height));
        });
    }

    function revealFocusedItem(viewport: Flickable) {
        const item = viewport.Window.window?.activeFocusItem;
        let ancestor = item?.parent;
        while (ancestor && ancestor !== viewport.contentItem)
            ancestor = ancestor.parent;
        if (!ancestor)
            return;

        const top = item.mapToItem(viewport.contentItem, 0, 0).y;
        if (top < viewport.contentY)
            viewport.contentY = Math.max(0, top);
        else if (top + item.height > viewport.contentY + viewport.height)
            viewport.contentY = Math.max(0, Math.min(
                top + item.height - viewport.height, viewport.contentHeight - viewport.height));
    }

    onActiveChanged: {
        if (active)
            ensureSelection();
        else
            selectedItem = null;
    }

    Connections {
        target: inspector.status

        function onTrayItemsChanged() {
            inspector.ensureSelection();
        }
    }

    Connections {
        target: listViewport.Window.window
        enabled: inspector.active

        function onActiveFocusItemChanged() {
            inspector.revealFocusedItem(listViewport);
            inspector.revealFocusedItem(menuViewport);
        }
    }

    RowLayout {
        anchors.fill: parent
        spacing: 10
        visible: inspector.status.trayItems.length > 0

        Flickable {
            id: listViewport

            Layout.preferredWidth: Math.min(138, Math.max(90, inspector.width * 0.36))
            Layout.fillHeight: true
            contentWidth: width
            contentHeight: inspector.active ? Math.max(0,
                inspector.status.trayItems.length * (inspector.rowHeight + inspector.rowSpacing) - inspector.rowSpacing) : 0
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.VerticalFlick
            clip: true

            Controls.ScrollBar.vertical: Controls.ScrollBar {}

            Column {
                id: appList
                width: listViewport.width - (listViewport.contentHeight > listViewport.height ? 6 : 0)
                spacing: inspector.rowSpacing

                Repeater {
                    model: inspector.active ? SystemTray.items : null

                    TrayItemSelector {
                        id: selector

                        required property SystemTrayItem modelData
                        trayItem: modelData
                        width: appList.width
                        height: inspector.rowHeight
                        selected: inspector.selectedItem === trayItem
                        onInspectRequested: focusMenu => inspector.selectItem(trayItem, focusMenu)
                    }
                }
            }
        }

        Rectangle {
            Layout.fillHeight: true
            Layout.preferredWidth: 1
            color: Theme.borderSubtle
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.fillHeight: true
            spacing: 7

            Item {
                Layout.fillWidth: true
                implicitHeight: 48

                RowLayout {
                    anchors.fill: parent
                    anchors.bottomMargin: 5
                    spacing: 8

                    Item {
                        Layout.preferredWidth: 30
                        Layout.preferredHeight: 30

                        Image {
                            id: selectedIcon
                            anchors.fill: parent
                            source: inspector.selectedItem?.icon ?? ""
                            sourceSize: Qt.size(60, 60)
                            fillMode: Image.PreserveAspectFit
                        }

                        ShellIcon {
                            anchors.centerIn: parent
                            visible: selectedIcon.status !== Image.Ready
                            name: "system.applications"
                            iconSize: 24
                            color: Theme.textMuted
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        spacing: 2

                        Text {
                            Layout.fillWidth: true
                            text: inspector.selectedTitle
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            color: Theme.textPrimary
                            font.family: Theme.fontFamily
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                            Accessible.role: Accessible.Heading
                        }

                        Text {
                            Layout.fillWidth: true
                            visible: inspector.selectedAttention
                            text: "Attention required"
                            color: Theme.accentAmber
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            elide: Text.ElideRight
                        }
                    }

                    DispatchButton {
                        visible: !!inspector.selectedItem && !inspector.selectedItem.onlyMenu
                        text: "Open"
                        accessibleLabel: "Activate " + inspector.selectedTitle
                        onClicked: inspector.selectedItem?.activate()
                        Keys.onReturnPressed: clicked()
                        Keys.onEnterPressed: clicked()
                    }
                }

                Rectangle {
                    anchors {
                        left: parent.left
                        right: parent.right
                        bottom: parent.bottom
                    }
                    height: 1
                    color: Theme.borderSubtle
                }
            }

            Flickable {
                id: menuViewport

                Layout.fillWidth: true
                Layout.fillHeight: true
                contentWidth: width
                contentHeight: menuContent.implicitHeight
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: Flickable.VerticalFlick
                clip: true

                Controls.ScrollBar.vertical: Controls.ScrollBar {}

                ColumnLayout {
                    id: menuContent
                    width: menuViewport.width - (menuViewport.contentHeight > menuViewport.height ? 6 : 0)
                    spacing: 6

                    Text {
                        Layout.fillWidth: true
                        visible: !inspector.hasMenu
                        text: "No menu actions available"
                        color: Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        wrapMode: Text.Wrap
                    }

                    Loader {
                        Layout.fillWidth: true
                        active: inspector.active && inspector.hasMenu
                        sourceComponent: TrayMenu {
                            menu: inspector.selectedItem?.menu ?? null
                        }
                    }
                }
            }
        }
    }

    Text {
        anchors.centerIn: parent
        width: parent.width
        visible: inspector.status.trayItems.length === 0
        text: "No background applications"
        textFormat: Text.PlainText
        horizontalAlignment: Text.AlignHCenter
        color: Theme.textMuted
        font.family: Theme.fontFamily
        font.pixelSize: 12
    }
}
