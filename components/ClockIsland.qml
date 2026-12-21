import qs.widgets

InteractiveIsland {
    id: root

    horizontalPadding: 14
    disclosure: clockWidget.disclosure
    accessibleName: "Clock and calendar"
    tooltipText: "Open calendar"

    onPrimaryTriggered: inputSource => clockWidget.toggleCalendar(inputSource)
    onEscapeRequested: clockWidget.closeCalendar(
        DisclosureLifecycle.Escape,
        DisclosureLifecycle.Keyboard
    )

    ClockWidget {
        id: clockWidget
        popupOrigin: root
    }
}
