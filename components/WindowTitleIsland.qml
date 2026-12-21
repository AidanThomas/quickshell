import qs.widgets

WidgetIsland {
    id: root

    property alias compact: titleWidget.compact

    hoverEnabled: false
    horizontalPadding: 10

    WindowTitleWidget {
        id: titleWidget
    }
}
