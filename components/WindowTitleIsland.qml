import qs.widgets

WidgetIsland {
    property alias compact: titleWidget.compact

    hoverEnabled: false
    horizontalPadding: 10

    WindowTitleWidget {
        id: titleWidget
    }
}
