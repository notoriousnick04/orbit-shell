import QtQuick

// Shared arc ring: full track circle plus a rounded progress arc that starts at
// 12 o'clock. The island status rings and the Deck gauges both use this so the
// stroke, cap and track geometry cannot drift between them.
Item {
    id: ring

    required property real size
    required property real thickness
    required property color color
    required property color trackColor
    required property color centerColor
    property real value: 0
    property string centerText: ""
    property real centerSize: 9
    property bool centerBold: false
    property string centerFamily: "JetBrainsMono Nerd Font"

    width: size
    height: size
    implicitWidth: size
    implicitHeight: size

    onSizeChanged: canvas.requestPaint()
    onThicknessChanged: canvas.requestPaint()
    onColorChanged: canvas.requestPaint()
    onTrackColorChanged: canvas.requestPaint()
    onValueChanged: canvas.requestPaint()

    Canvas {
        id: canvas
        anchors.fill: parent
        antialiasing: true
        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            var cx = width / 2
            var cy = height / 2
            var r = Math.max(0, width / 2 - ring.thickness)
            ctx.lineWidth = ring.thickness
            ctx.lineCap = "round"

            ctx.strokeStyle = ring.trackColor
            ctx.beginPath()
            ctx.arc(cx, cy, r, 0, Math.PI * 2, false)
            ctx.stroke()

            var pct = Math.max(0, Math.min(1, ring.value))
            if (pct > 0) {
                var start = -Math.PI / 2
                var end = start + Math.PI * 2 * pct
                ctx.strokeStyle = ring.color
                ctx.beginPath()
                ctx.arc(cx, cy, r, start, end, false)
                ctx.stroke()
            }
        }
        Component.onCompleted: requestPaint()
    }

    Text {
        anchors.centerIn: parent
        visible: ring.centerText !== ""
        text: ring.centerText
        color: ring.centerColor
        font.family: ring.centerFamily
        font.pixelSize: ring.centerSize
        font.bold: ring.centerBold
        textFormat: Text.PlainText
    }
}
