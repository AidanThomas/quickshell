pragma ComponentBehavior: Bound

import qs.config

import QtQuick
import QtQuick.Layouts
import Quickshell

ColumnLayout {
    id: root

    property QsMenuHandle menu: null
    property QsMenuEntry expandedEntry: null

    onMenuChanged: expandedEntry = null

    spacing: 2

    QsMenuOpener {
        id: opener
        menu: root.menu
    }

    Text {
        Layout.fillWidth: true
        visible: opener.children.values.length === 0
        text: "No menu actions available"
        color: Theme.textMuted
        font.family: Theme.fontFamily
        font.pixelSize: 11
    }

    Repeater {
        model: opener.children

        ColumnLayout {
            id: entry
            required property QsMenuEntry modelData
            Layout.fillWidth: true
            spacing: 2

            Rectangle {
                Layout.fillWidth: true
                visible: entry.modelData?.isSeparator ?? false
                implicitHeight: 1
                color: Theme.borderSubtle
            }

            DispatchButton {
                Layout.fillWidth: true
                visible: !!entry.modelData && !entry.modelData.isSeparator
                enabled: entry.modelData?.enabled ?? false
                framed: false
                imageSource: entry.modelData?.icon ?? ""
                iconName: {
                    const item = entry.modelData;
                    if (!item || item.buttonType === QsMenuButtonType.None)
                        return "";
                    if (item.checkState === Qt.Checked)
                        return "action.check";
                    return item.checkState === Qt.PartiallyChecked ? "action.partial" : "action.unchecked";
                }
                trailingIconName: entry.modelData?.hasChildren
                    ? (emphasized ? "device.select" : "navigation.next") : ""
                labelAlignment: Text.AlignLeft
                labelPixelSize: 12
                Accessible.checkable: !!entry.modelData && entry.modelData.buttonType !== QsMenuButtonType.None
                Accessible.checked: entry.modelData?.checkState === Qt.Checked
                emphasized: root.expandedEntry === entry.modelData
                text: entry.modelData?.text ?? ""
                Keys.onReturnPressed: clicked()
                Keys.onEnterPressed: clicked()
                onClicked: {
                    const item = entry.modelData;
                    if (!item)
                        return;
                    if (item.hasChildren)
                        root.expandedEntry = emphasized ? null : item;
                    else
                        item.triggered();
                }
            }

            Loader {
                id: submenu
                Layout.fillWidth: true
                Layout.leftMargin: 14
                active: !!entry.modelData && entry.modelData.hasChildren && root.expandedEntry === entry.modelData
                source: "TrayMenu.qml"
                onLoaded: item.menu = Qt.binding(() => entry.modelData)
            }
        }
    }
}
