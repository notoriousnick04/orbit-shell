import QtQuick

// Slim overflow bar shared by every scrollable island list/grid.
// Bind `flick` to a Flickable/ListView/GridView and `theme` to shellRoot.
Item {
    id: bar
    property var flick: null
    property var theme: null
    readonly property real maxY: flick ? Math.max(0, flick.contentHeight - flick.height) : 0
    readonly property bool overflowing: flick !== null && maxY > 0.5
    readonly property bool active: flick !== null && (flick.moving || flick.flicking) || barMouse.containsMouse || barMouse.pressed

    visible: overflowing
    implicitWidth: 5
    implicitHeight: 0
    opacity: overflowing ? (active ? 1 : 0.85) : 0
    Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: bar.theme ? bar.theme.cSurfaceInset : "transparent"
    }

    Rectangle {
        id: thumb
        width: parent.width
        radius: width / 2
        height: Math.max(28, bar.height * (bar.flick ? Math.min(1, bar.flick.height / Math.max(1, bar.flick.contentHeight)) : 1))
        y: {
            if (!bar.flick) return 0
            var travel = Math.max(0, bar.height - height)
            return travel * Math.max(0, Math.min(1, bar.flick.contentY / Math.max(1, bar.maxY)))
        }
        color: (barMouse.containsMouse || barMouse.pressed) && bar.theme ? bar.theme.cAccent
             : (bar.theme ? bar.theme.cAccentLine : "transparent")
        Behavior on color { ColorAnimation { duration: 120 } }
    }

    MouseArea {
        id: barMouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton
        cursorShape: Qt.PointingHandCursor
        property real dragOffset: 0

        function scrollTo(mouseY) {
            if (!bar.flick) return
            var travel = Math.max(0, bar.height - thumb.height)
            if (bar.maxY <= 0 || travel <= 0) return
            var top = Math.max(0, Math.min(travel, mouseY - dragOffset))
            bar.flick.contentY = top / travel * bar.maxY
        }
        onPressed: (mouse) => {
            dragOffset = (mouse.y >= thumb.y && mouse.y <= thumb.y + thumb.height) ? (mouse.y - thumb.y) : thumb.height / 2
            scrollTo(mouse.y)
        }
        onPositionChanged: (mouse) => { if (pressed) scrollTo(mouse.y) }
    }
}
