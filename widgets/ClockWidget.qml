import qs.config
import qs.components
import QtQuick
import Quickshell

Rectangle {
    id: root

    required property Item popupOrigin

    implicitHeight: clockContent.implicitHeight
    implicitWidth: clockContent.implicitWidth
    color: "transparent"

    readonly property var locale: Qt.locale()
    readonly property alias disclosure: calendarPopup.lifecycle

    function toggleCalendar(inputSource = DisclosureLifecycle.ProgrammaticInput) {
        calendarPopup.toggle(inputSource);
    }

    function closeCalendar(reason = DisclosureLifecycle.Programmatic, inputSource = DisclosureLifecycle.ProgrammaticInput) {
        calendarPopup.requestClose(reason, inputSource);
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    ClockReadout {
        id: clockContent
        anchors.centerIn: parent
        date: clock.date
        locale: root.locale
    }

    CalendarPopup {
        id: calendarPopup

        origin: root.popupOrigin
        currentDate: clock.date
    }
}
