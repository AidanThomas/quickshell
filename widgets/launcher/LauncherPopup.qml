pragma ComponentBehavior: Bound

import qs.components
import qs.config

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland

DisclosurePopup {
    id: root

    enum SearchMode {
        Applications,
        Windows
    }

    property string query: ""
    property int searchMode: LauncherPopup.Applications
    property int selectedIndex: 0
    property bool actionNavigation: false
    property int selectedActionIndex: 0
    readonly property bool commandMode: query.trim().startsWith(">")
    readonly property string normalizedQuery: commandMode
        ? query.trim().slice(1).trim().toLowerCase()
        : query.trim().toLowerCase()
    readonly property var results: buildResults()
    readonly property var selectedResult: results[selectedIndex] ?? null
    readonly property var selectedActions: selectedResult?.kind === "application"
        ? (selectedResult.target?.actions ?? [])
        : []
    readonly property var selectedAction: selectedActions[selectedActionIndex] ?? null

    implicitWidth: 680
    implicitHeight: 438
    originEdge: DisclosureGeometry.Bottom
    // Match the calendar's floating placement: the frame-owned canopy draws a
    // narrow neck through the gap while the launcher body remains visually
    // separate from the persistent bar.
    surfaceGap: (Theme.topBarHeight - Theme.islandHeight) / 2
        + Theme.screenEdgeGap
        + Theme.canopyBackingMargin
    initialFocusTarget: searchField

    function searchableText(...values): string {
        return values.filter(value => value !== undefined && value !== null)
            .join(" ").toLowerCase();
    }

    function score(text: string, needle: string): int {
        if (needle.length === 0)
            return 1;

        if (text === needle)
            return 120;
        if (text.startsWith(needle))
            return 90;

        const wordIndex = text.indexOf(" " + needle);
        if (wordIndex >= 0)
            return 70 - Math.min(wordIndex, 30);

        const index = text.indexOf(needle);
        if (index >= 0)
            return 50 - Math.min(index, 30);

        let cursor = 0;
        for (const character of needle) {
            cursor = text.indexOf(character, cursor);
            if (cursor < 0)
                return 0;
            cursor++;
        }
        return 20;
    }

    function applicationResults(): var {
        const needle = normalizedQuery;
        return DesktopEntries.applications.values
            .filter(entry => entry && !entry.noDisplay)
            .map(entry => {
                const text = searchableText(entry.name, entry.genericName, entry.comment, entry.id, entry.keywords);
                return {
                    kind: "application",
                    title: entry.name,
                    subtitle: entry.genericName || entry.comment || "Application",
                    detail: "Launch",
                    icon: entry.icon ? Quickshell.iconPath(entry.icon, true) : "",
                    fallback: entry.name?.charAt(0).toUpperCase() || "A",
                    target: entry,
                    score: score(text, needle)
                };
            })
            .filter(result => result.score > 0)
            .sort((left, right) => right.score - left.score || left.title.localeCompare(right.title));
    }

    function windowResults(): var {
        const needle = normalizedQuery;
        return ToplevelManager.toplevels.values
            .map(toplevel => {
                const entry = DesktopEntries.heuristicLookup(toplevel.appId);
                const applicationName = entry?.name || readableIdentifier(toplevel.appId) || "Window";
                const title = toplevel.title || applicationName;
                const text = searchableText(title, applicationName, toplevel.appId);
                return {
                    kind: "window",
                    title: title,
                    subtitle: applicationName + (toplevel.activated ? " · Active window" : " · Open window"),
                    detail: "Switch",
                    icon: entry?.icon ? Quickshell.iconPath(entry.icon, true) : "",
                    fallback: applicationName.charAt(0).toUpperCase() || "W",
                    target: toplevel,
                    score: score(text, needle) + (toplevel.activated ? 4 : 0)
                };
            })
            .filter(result => result.score > 0)
            .sort((left, right) => right.score - left.score || left.title.localeCompare(right.title));
    }

    function buildResults(): var {
        if (commandMode) {
            if (normalizedQuery.length === 0)
                return [];
            return [{
                kind: "command",
                title: query.trim().slice(1).trim(),
                subtitle: "Run with the user shell",
                detail: "Run",
                icon: "",
                fallback: ">",
                target: null,
                score: 1
            }];
        }

        if (searchMode === LauncherPopup.Windows)
            return windowResults().slice(0, 12);

        return applicationResults().slice(0, 12);
    }

    function readableIdentifier(identifier: string): string {
        if (!identifier)
            return "";
        const leaf = identifier.split(".").filter(part => part.length > 0).pop() ?? identifier;
        const words = leaf.replace(/[-_]+/g, " ").trim();
        return words.length > 0 ? words.charAt(0).toUpperCase() + words.slice(1) : "";
    }

    function moveSelection(offset: int): void {
        if (results.length === 0)
            return;
        selectedIndex = (selectedIndex + offset + results.length) % results.length;
        resultsList.positionViewAtIndex(selectedIndex, ListView.Contain);
    }

    function cycleSearchMode(): void {
        searchMode = searchMode === LauncherPopup.Applications
            ? LauncherPopup.Windows
            : LauncherPopup.Applications;
    }

    function enterActionNavigation(): void {
        if (selectedActions.length === 0)
            return;

        actionNavigation = true;
        selectedActionIndex = 0;
        actionsList.positionViewAtIndex(0, ListView.Contain);
    }

    function leaveActionNavigation(): void {
        actionNavigation = false;
        selectedActionIndex = 0;
    }

    function moveActionSelection(offset: int): void {
        if (selectedActions.length === 0)
            return;

        selectedActionIndex = (selectedActionIndex + offset + selectedActions.length)
            % selectedActions.length;
        actionsList.positionViewAtIndex(selectedActionIndex, ListView.Contain);
    }

    function activateResult(result = selectedResult): void {
        if (!result)
            return;

        if (result.kind === "application")
            result.target.execute();
        else if (result.kind === "window")
            result.target.activate();
        else if (result.kind === "command")
            Quickshell.execDetached(["sh", "-lc", result.title]);

        requestClose(DisclosureLifecycle.Programmatic, DisclosureLifecycle.Keyboard);
    }

    function activateApplicationAction(action, inputSource = DisclosureLifecycle.Pointer): void {
        if (!action)
            return;

        action.execute();
        requestClose(DisclosureLifecycle.Programmatic, inputSource);
    }

    function resetSearch(): void {
        query = "";
        searchMode = LauncherPopup.Applications;
        selectedIndex = 0;
        leaveActionNavigation();
    }

    onQueryChanged: {
        selectedIndex = 0;
        leaveActionNavigation();
    }
    onSelectedResultChanged: leaveActionNavigation()
    onSearchModeChanged: {
        selectedIndex = 0;
        resultsTransition.restart();
    }
    onResultsChanged: selectedIndex = Math.max(0, Math.min(selectedIndex, results.length - 1))

    Connections {
        target: root.lifecycle

        function onOpened(): void {
            root.resetSearch();
            searchField.forceActiveFocus(Qt.ShortcutFocusReason);
        }

        function onClosed(reason): void {
            root.resetSearch();
        }
    }

    DisclosureSurface {
        anchors.fill: parent
        geometry: root.geometry
        revealProgress: root.revealProgress
        originEdge: root.originEdge
        connected: false
        materialVisible: !root.canopyPresentationActive
        padding: 12

        TechnicalSurface {
            anchors.fill: parent
            anchors.margins: -12
            fillColor: Theme.islandSurface
            outlineWidth: Theme.islandBorderWidth
            outlineColor: Theme.borderDefault
            radius: Math.max(0, Theme.popupRadius - Theme.canopyBackingMargin)
        }

        ColumnLayout {
            anchors.fill: parent
            spacing: 8

            Controls.TextField {
                id: searchField

                Layout.fillWidth: true
                Layout.preferredHeight: 42
                leftPadding: scopePrefix.width + 12
                rightPadding: 48
                color: Theme.textPrimary
                selectionColor: Theme.accentBlue
                selectedTextColor: Theme.textPrimary
                placeholderText: "Type to search"
                placeholderTextColor: Theme.textMuted
                text: root.query
                font.family: Theme.fontFamily
                font.pixelSize: 14
                selectByMouse: true
                focus: true

                onTextEdited: root.query = text

                Keys.onPressed: event => {
                    const controlHeld = (event.modifiers & Qt.ControlModifier) !== 0;
                    if (root.actionNavigation
                            && ((controlHeld && event.key === Qt.Key_N) || event.key === Qt.Key_Down)) {
                        root.moveActionSelection(1);
                        event.accepted = true;
                    } else if (root.actionNavigation
                            && ((controlHeld && event.key === Qt.Key_P) || event.key === Qt.Key_Up)) {
                        root.moveActionSelection(-1);
                        event.accepted = true;
                    } else if (root.actionNavigation && event.key === Qt.Key_Left) {
                        root.leaveActionNavigation();
                        event.accepted = true;
                    } else if (root.actionNavigation
                            && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)) {
                        root.activateApplicationAction(
                            root.selectedAction,
                            DisclosureLifecycle.Keyboard);
                        event.accepted = true;
                    } else if (!root.actionNavigation
                            && !controlHeld
                            && event.key === Qt.Key_Right
                            && searchField.cursorPosition === searchField.text.length
                            && root.selectedActions.length > 0) {
                        root.enterActionNavigation();
                        event.accepted = true;
                    } else if ((controlHeld && event.key === Qt.Key_N) || event.key === Qt.Key_Down) {
                        root.moveSelection(1);
                        event.accepted = true;
                    } else if ((controlHeld && event.key === Qt.Key_P) || event.key === Qt.Key_Up) {
                        root.moveSelection(-1);
                        event.accepted = true;
                    } else if (!root.commandMode && (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab)) {
                        root.cycleSearchMode();
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                        root.activateResult();
                        event.accepted = true;
                    }
                }

                background: Rectangle {
                    radius: 10
                    color: Theme.popupSurfaceRaised
                    border.width: Theme.islandBorderWidth
                    border.color: Theme.borderDefault
                }

                Rectangle {
                    id: scopePrefix

                    anchors {
                        left: parent.left
                        top: parent.top
                        bottom: parent.bottom
                    }
                    width: root.commandMode ? 102 : (root.searchMode === LauncherPopup.Windows ? 104 : 78)
                    radius: 10
                    border.width: 1
                    border.color: root.commandMode
                        ? Qt.rgba(Theme.accentAmber.r, Theme.accentAmber.g, Theme.accentAmber.b, 0.34)
                        : Qt.rgba(Theme.accentBlue.r, Theme.accentBlue.g, Theme.accentBlue.b, 0.34)

                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop {
                            position: 0
                            color: root.commandMode
                                ? Qt.rgba(Theme.accentAmber.r, Theme.accentAmber.g, Theme.accentAmber.b, 0.16)
                                : Qt.rgba(Theme.accentBlue.r, Theme.accentBlue.g, Theme.accentBlue.b, 0.18)
                        }
                        GradientStop {
                            position: 1
                            color: root.commandMode
                                ? Qt.rgba(Theme.accentAmber.r, Theme.accentAmber.g, Theme.accentAmber.b, 0.06)
                                : Qt.rgba(Theme.accentCyan.r, Theme.accentCyan.g, Theme.accentCyan.b, 0.08)
                        }
                    }

                    Row {
                        anchors.centerIn: parent
                        spacing: 7

                        ShellIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: "navigation.search"
                            iconSize: 15
                            color: root.commandMode ? Theme.accentAmber : Theme.textPrimary
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.commandMode
                                ? "Command"
                                : (root.searchMode === LauncherPopup.Windows ? "Windows" : "Apps")
                            color: root.commandMode ? Theme.accentAmber : Theme.textPrimary
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                        }
                    }
                }

                Controls.AbstractButton {
                    id: closeButton

                    anchors {
                        right: parent.right
                        rightMargin: 8
                        verticalCenter: parent.verticalCenter
                    }
                    width: 36
                    height: 26
                    hoverEnabled: true
                    focusPolicy: Qt.NoFocus
                    Accessible.name: "Close launcher"
                    onClicked: root.requestClose(DisclosureLifecycle.OutsideActivation, DisclosureLifecycle.Pointer)

                    background: Rectangle {
                        radius: 6
                        color: closeButton.hovered ? Theme.islandSurfaceHover : "transparent"
                    }

                    contentItem: Text {
                        text: "Esc"
                        color: closeButton.hovered ? Theme.textPrimary : Theme.textMuted
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        font.family: Theme.fontFamily
                        font.pixelSize: 9
                        font.weight: Font.DemiBold
                        font.letterSpacing: 0.3
                    }
                }
            }

            Item {
                id: modeRow

                property Item applicationsTab: null
                property Item windowsTab: null

                Layout.fillWidth: true
                Layout.preferredHeight: 38
                visible: !root.commandMode

                Rectangle {
                    anchors {
                        left: parent.left
                        right: parent.right
                        bottom: parent.bottom
                    }
                    height: 1
                    color: Theme.borderSubtle
                }

                Row {
                    id: modeTabs

                    anchors {
                        left: parent.left
                        bottom: parent.bottom
                    }
                    height: 38
                    spacing: 3

                    Repeater {
                        id: modeRepeater

                        onItemAdded: (index, item) => {
                            if (index === 0)
                                modeRow.applicationsTab = item;
                            else if (index === 1)
                                modeRow.windowsTab = item;
                        }
                        onItemRemoved: (index, item) => {
                            if (modeRow.applicationsTab === item)
                                modeRow.applicationsTab = null;
                            if (modeRow.windowsTab === item)
                                modeRow.windowsTab = null;
                        }

                        model: [
                            { label: "Apps", value: LauncherPopup.Applications },
                            { label: "Windows", value: LauncherPopup.Windows }
                        ]

                        Controls.AbstractButton {
                            id: modeButton

                            required property var modelData
                            width: modeLabel.implicitWidth + 26
                            height: 38
                            hoverEnabled: true
                            focusPolicy: Qt.NoFocus
                            onClicked: {
                                root.searchMode = modelData.value;
                                searchField.forceActiveFocus(Qt.MouseFocusReason);
                            }

                            HoverHandler {
                                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                                cursorShape: Qt.PointingHandCursor
                            }

                            background: Rectangle {
                                radius: 7
                                color: root.searchMode === modeButton.modelData.value
                                    ? Qt.rgba(Theme.accentBlue.r, Theme.accentBlue.g, Theme.accentBlue.b, 0.08)
                                    : (modeButton.hovered ? Theme.islandSurfaceHover : "transparent")

                                Behavior on color {
                                    ColorAnimation {
                                        duration: MotionPreferences.duration(Theme.motionFeedbackDuration)
                                        easing.type: Easing.OutCubic
                                    }
                                }
                            }

                            contentItem: Text {
                                id: modeLabel
                                text: modeButton.modelData.label
                                color: root.searchMode === modeButton.modelData.value ? Theme.textPrimary : Theme.textMuted
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                            }
                        }
                    }
                }

                Rectangle {
                    readonly property Item activeTab: root.searchMode === LauncherPopup.Windows
                        ? modeRow.windowsTab
                        : modeRow.applicationsTab

                    x: activeTab ? modeTabs.x + activeTab.x : modeTabs.x
                    anchors.bottom: parent.bottom
                    width: activeTab ? activeTab.width : 0
                    height: 2
                    radius: 1
                    visible: width > 0
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: Theme.accentBlue }
                        GradientStop { position: 1; color: Theme.accentCyan }
                    }

                    Behavior on x {
                        NumberAnimation {
                            duration: MotionPreferences.duration(Theme.motionStateDuration)
                            easing.type: Easing.OutCubic
                        }
                    }

                    Behavior on width {
                        NumberAnimation {
                            duration: MotionPreferences.duration(Theme.motionStateDuration)
                            easing.type: Easing.OutCubic
                        }
                    }
                }

                Text {
                    anchors {
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                    }
                    text: root.results.length + (root.results.length === 1 ? " result" : " results")
                    color: Theme.textMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                    font.letterSpacing: 0.45
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 10

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    ListView {
                        id: resultsList

                        anchors.fill: parent
                        clip: true
                        spacing: 4
                        model: root.results
                        currentIndex: root.selectedIndex
                        boundsBehavior: Flickable.StopAtBounds

                        NumberAnimation {
                            id: resultsTransition

                            target: resultsList
                            property: "opacity"
                            from: 0.45
                            to: 1
                            duration: MotionPreferences.duration(Theme.motionStateDuration)
                            easing.type: Easing.OutCubic
                        }

                        delegate: Controls.AbstractButton {
                            id: resultButton

                            required property var modelData
                            required property int index
                            width: ListView.view.width
                            height: 62
                            rightPadding: 12
                            hoverEnabled: true
                            focusPolicy: Qt.NoFocus
                            Accessible.name: modelData.title
                            Accessible.description: modelData.subtitle

                            onHoveredChanged: {
                                if (hovered)
                                    root.selectedIndex = index;
                            }
                            onClicked: root.activateResult(modelData)

                            HoverHandler {
                                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                                cursorShape: Qt.PointingHandCursor
                            }

                            background: Rectangle {
                                radius: 9
                                color: "transparent"
                                border.width: resultButton.index === root.selectedIndex ? 1 : 0
                                border.color: Qt.rgba(Theme.accentBlue.r, Theme.accentBlue.g, Theme.accentBlue.b, 0.34)
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop {
                                        position: 0
                                        color: resultButton.index === root.selectedIndex
                                            ? Qt.rgba(Theme.accentBlue.r, Theme.accentBlue.g, Theme.accentBlue.b, 0.22)
                                            : (resultButton.hovered
                                                ? Theme.islandSurfaceHover
                                                : (resultButton.index % 2 === 1 ? Qt.rgba(1, 1, 1, 0.025) : "transparent"))
                                    }
                                    GradientStop {
                                        position: 1
                                        color: resultButton.index === root.selectedIndex
                                            ? Qt.rgba(Theme.accentCyan.r, Theme.accentCyan.g, Theme.accentCyan.b, 0.09)
                                            : (resultButton.hovered
                                                ? Theme.islandSurfaceHover
                                                : (resultButton.index % 2 === 1 ? Qt.rgba(1, 1, 1, 0.025) : "transparent"))
                                    }
                                }
                            }

                            contentItem: RowLayout {
                                spacing: 11

                                Rectangle {
                                    Layout.preferredWidth: 40
                                    Layout.preferredHeight: 40
                                    color: "transparent"

                                    Image {
                                        anchors.fill: parent
                                        anchors.margins: 7
                                        source: resultButton.modelData.icon
                                        fillMode: Image.PreserveAspectFit
                                        visible: status === Image.Ready
                                        sourceSize: Qt.size(48, 48)
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        visible: parent.children[0].status !== Image.Ready
                                        text: resultButton.modelData.fallback
                                        color: resultButton.modelData.kind === "command" ? Theme.accentAmber : Theme.textPrimary
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 14
                                        font.weight: Font.Bold
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 1

                                    Text {
                                        Layout.fillWidth: true
                                        text: resultButton.modelData.title
                                        color: Theme.textPrimary
                                        elide: Text.ElideRight
                                        maximumLineCount: 1
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 14
                                        font.weight: Font.DemiBold
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: resultButton.modelData.subtitle
                                        color: Theme.textMuted
                                        elide: Text.ElideRight
                                        maximumLineCount: 1
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 10
                                    }
                                }

                                Text {
                                    visible: resultButton.index === root.selectedIndex
                                    text: resultButton.modelData.detail
                                    color: Theme.accentCyan
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 10
                                    font.letterSpacing: 0.4
                                }
                            }
                        }
                    }

                    Column {
                        anchors.centerIn: parent
                        width: Math.min(parent.width - 40, 330)
                        spacing: 8
                        visible: root.results.length === 0

                        Text {
                            width: parent.width
                            text: root.query.length === 0 ? "Start anywhere" : "No matches"
                            color: Theme.textPrimary
                            horizontalAlignment: Text.AlignHCenter
                            font.family: Theme.fontFamily
                            font.pixelSize: 14
                            font.weight: Font.DemiBold
                            font.letterSpacing: 0.7
                        }

                        Text {
                            width: parent.width
                            text: root.commandMode
                                ? "Type a command after > to run it explicitly."
                                : (root.query.length === 0
                                    ? (root.searchMode === LauncherPopup.Windows
                                        ? "Search the windows that are already open."
                                        : "Search for an application to launch, or begin with > for command mode.")
                                    : "Try fewer words or choose another source.")
                            color: Theme.textMuted
                            wrapMode: Text.Wrap
                            horizontalAlignment: Text.AlignHCenter
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                        }
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 188
                    Layout.fillHeight: true
                    radius: 10
                    color: Theme.islandSurface
                    border.width: 1
                    border.color: Theme.borderSubtle
                    visible: root.selectedActions.length > 0

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 8

                        Rectangle {
                            Layout.preferredWidth: 48
                            Layout.preferredHeight: 48
                            color: "transparent"

                            Image {
                                anchors.fill: parent
                                anchors.margins: 9
                                source: root.selectedResult?.icon ?? ""
                                fillMode: Image.PreserveAspectFit
                                visible: status === Image.Ready
                                sourceSize: Qt.size(64, 64)
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: parent.children[0].status !== Image.Ready
                                text: root.selectedResult?.fallback ?? ""
                                color: root.selectedResult?.kind === "command" ? Theme.accentAmber : Theme.accentBlue
                                font.family: Theme.fontFamily
                                font.pixelSize: 16
                                font.weight: Font.Bold
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: root.selectedResult?.title ?? ""
                            color: Theme.textPrimary
                            wrapMode: Text.Wrap
                            maximumLineCount: 3
                            elide: Text.ElideRight
                            font.family: Theme.fontFamily
                            font.pixelSize: 14
                            font.weight: Font.DemiBold
                        }

                        Text {
                            Layout.fillWidth: true
                            text: root.selectedResult?.subtitle ?? ""
                            color: Theme.textMuted
                            wrapMode: Text.Wrap
                            maximumLineCount: 3
                            elide: Text.ElideRight
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.topMargin: 2
                            height: 1
                            color: Theme.borderSubtle
                        }

                        ListView {
                            id: actionsList

                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 4
                            clip: true
                            model: root.selectedActions
                            currentIndex: root.actionNavigation ? root.selectedActionIndex : -1
                            boundsBehavior: Flickable.StopAtBounds

                            delegate: Controls.AbstractButton {
                                id: actionButton

                                required property var modelData
                                required property int index
                                width: ListView.view.width
                                height: 36
                                leftPadding: 10
                                rightPadding: 10
                                hoverEnabled: true
                                focusPolicy: Qt.NoFocus
                                Accessible.name: modelData.name
                                onClicked: root.activateApplicationAction(modelData)

                                HoverHandler {
                                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                                    cursorShape: Qt.PointingHandCursor
                                }

                                background: Rectangle {
                                    radius: 7
                                    color: root.actionNavigation && actionButton.index === root.selectedActionIndex
                                        ? Qt.rgba(Theme.accentBlue.r, Theme.accentBlue.g, Theme.accentBlue.b, 0.16)
                                        : (actionButton.hovered ? Theme.islandSurfaceHover : "transparent")
                                    border.width: 1
                                    border.color: root.actionNavigation && actionButton.index === root.selectedActionIndex
                                        ? Qt.rgba(Theme.accentBlue.r, Theme.accentBlue.g, Theme.accentBlue.b, 0.42)
                                        : (actionButton.hovered ? Theme.borderDefault : Theme.borderSubtle)
                                }

                                contentItem: RowLayout {
                                    spacing: 7

                                    Image {
                                        Layout.preferredWidth: 16
                                        Layout.preferredHeight: 16
                                        source: actionButton.modelData.icon
                                            ? Quickshell.iconPath(actionButton.modelData.icon, true)
                                            : ""
                                        fillMode: Image.PreserveAspectFit
                                        sourceSize: Qt.size(32, 32)
                                        visible: source.toString().length > 0 && status === Image.Ready
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: actionButton.modelData.name
                                        color: Theme.textPrimary
                                        elide: Text.ElideRight
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 11
                                        font.weight: Font.DemiBold
                                    }
                                }
                            }
                        }
                    }
                }
            }

        }
    }
}
