import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

PanelWindow {
    id: win
    required property var shellRoot

    // Deck geometry: one shared set of numbers so the panel, separators, and
    // section stack stay locked together if the height or padding changes.
    readonly property int panelW: 656
    readonly property int panelH: 208
    readonly property int padX: 20
    readonly property int padY: 18
    readonly property int innerH: panelH - 2 * padY
    readonly property int bottomMargin: shellRoot.notchGap
    readonly property int sectionGap: 12
    readonly property string mono: "JetBrainsMono Nerd Font"

    anchors { top: true; left: true; right: true; bottom: true }
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shellRoot.deckOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "orbit-deck"
    WlrLayershell.exclusionMode: ExclusionMode.Ignore

    property real reveal: 0
    Behavior on reveal { NumberAnimation { duration: shellRoot.morphDuration; easing.type: shellRoot.morphEase } }

    // Live system state (sampled only while the deck is mounted and open).
    property real cpuLoad: 0
    property real memFrac: 0
    property real memUsedGiB: 0
    property real cpuTemp: 0
    property real cpuFreq: 0
    property var coreLoads: []
    property var procs: []
    property string netIface: ""
    property real netRx: 0
    property real netTx: 0
    property var netHistory: []
    property var prevCpu: ({})
    property var prevNet: ({ rx: 0, tx: 0, time: 0 })
    property string cpuTempPath: ""

    readonly property var en: Qt.locale("en_US")
    readonly property int batteryPct: Math.max(0, Math.min(100, parseInt(shellRoot.batteryText) || 0))
    readonly property color batteryColor: shellRoot.batteryCharging ? shellRoot.cSuccess : (batteryPct <= 10 ? shellRoot.cDanger : (batteryPct <= 20 ? shellRoot.cWarn : shellRoot.cSuccess))
    readonly property real dayFraction: {
        var d = clock.date
        return Math.max(0, Math.min(1, (d.getHours() * 3600 + d.getMinutes() * 60 + d.getSeconds()) / 86400))
    }
    readonly property real netPeak: {
        var peak = 10240
        for (var i = 0; i < netHistory.length; i++) {
            peak = Math.max(peak, netHistory[i][0], netHistory[i][1])
        }
        return peak
    }

    SystemClock {
        id: clock
        enabled: true
        precision: SystemClock.Minutes
    }

    function weekNumber(d) {
        var t0 = new Date(Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()))
        t0.setUTCDate(t0.getUTCDate() + 4 - (t0.getUTCDay() || 7))
        return Math.ceil(((t0 - Date.UTC(t0.getUTCFullYear(), 0, 1)) / 86400000 + 1) / 7)
    }

    function rateParts(bytes) {
        var b = Math.max(0, Number(bytes) || 0)
        if (b >= 1048576) return [(b / 1048576).toFixed(1), "mb/s"]
        if (b >= 1024) return [String(Math.round(b / 1024)), "kb/s"]
        return [String(Math.round(b)), "b/s"]
    }

    function readView(view) {
        if (!view || !view.path || String(view.path) === "") return ""
        view.reload()
        return String(view.text() || "")
    }

    function refreshTemp() {
        if (cpuTempPath === "") return
        var raw = parseFloat(readView(tempFile))
        if (isFinite(raw) && raw > 0) cpuTemp = raw / 1000
    }

    function sample() {
        // CPU: total and idle deltas from /proc/stat.
        var statText = readView(statFile)
        if (statText !== "") {
            var next = {}
            var cores = []
            var lines = statText.split("\n")
            for (var i = 0; i < lines.length; i++) {
                var line = lines[i]
                if (line.indexOf("cpu") !== 0) break
                var p = line.trim().split(/\s+/)
                var total = 0
                for (var j = 1; j < p.length; j++) total += Number(p[j]) || 0
                var idle = (Number(p[4]) || 0) + (Number(p[5]) || 0)
                var prev = prevCpu[p[0]]
                var usage = 0
                if (prev && total > prev[1]) {
                    usage = 1 - (idle - prev[0]) / (total - prev[1])
                    if (!isFinite(usage)) usage = 0
                    usage = Math.max(0, Math.min(1, usage))
                }
                next[p[0]] = [idle, total]
                if (p[0] === "cpu") cpuLoad = usage
                else cores.push(usage)
            }
            prevCpu = next
            if (cores.length > 0) coreLoads = cores
        }

        // Memory: /proc/meminfo in KiB, shown as GiB used.
        var memText = readView(memFile)
        if (memText !== "") {
            var mTotal = 0
            var mAvail = 0
            var mlines = memText.split("\n")
            for (var k = 0; k < mlines.length; k++) {
                var ml = mlines[k]
                if (ml.indexOf("MemTotal:") === 0) mTotal = parseInt(ml.slice(ml.indexOf(":") + 1), 10) || 0
                else if (ml.indexOf("MemAvailable:") === 0) mAvail = parseInt(ml.slice(ml.indexOf(":") + 1), 10) || 0
                if (mTotal > 0 && mAvail >= 0 && ml.indexOf("MemAvailable:") === 0) break
            }
            if (mTotal > 0 && mAvail > 0) {
                memUsedGiB = (mTotal - mAvail) / 1048576
                memFrac = Math.max(0, Math.min(1, memUsedGiB / (mTotal / 1048576)))
            }
        }

        // CPU frequency from /proc/cpuinfo (average of per-core MHz).
        var cpuInfo = readView(cpuInfoFile)
        if (cpuInfo !== "") {
            var mhz = cpuInfo.match(/cpu MHz\s*:\s*[\d.]+/g) || []
            var sum = 0
            for (var m = 0; m < mhz.length; m++) {
                var parts = mhz[m].split(":")
                sum += parseFloat(parts[1]) || 0
            }
            if (mhz.length > 0) cpuFreq = sum / mhz.length / 1000
        }

        refreshTemp()

        // Network: default-route interface, byte deltas for rate, 20-sample history.
        var routeText = readView(routeFile)
        var iface = ""
        if (routeText !== "") {
            var rlines = routeText.split("\n")
            for (var r = 0; r < rlines.length; r++) {
                var fields = rlines[r].trim().split(/\s+/)
                if (fields.length > 2 && fields[1] === "00000000") {
                    iface = fields[0]
                    break
                }
            }
        }
        if (iface !== netIface) {
            netIface = iface
            prevNet = ({ rx: 0, tx: 0, time: 0 })
            netRx = 0
            netTx = 0
            netHistory = []
        }
        if (netIface !== "") {
            var devText = readView(netFile)
            if (devText !== "") {
                var dlines = devText.split("\n")
                for (var n = 0; n < dlines.length; n++) {
                    var dl = dlines[n].trim()
                    if (dl.indexOf(netIface + ":") !== 0) continue
                    var nums = dl.slice(dl.indexOf(":") + 1).trim().split(/\s+/).map(Number)
                    if (nums.length > 9) {
                        var rx = nums[0]
                        var tx = nums[8]
                        var now = Date.now()
                        if (prevNet.time > 0 && now > prevNet.time && rx >= prevNet.rx && tx >= prevNet.tx) {
                            var dt = (now - prevNet.time) / 1000
                            netRx = (rx - prevNet.rx) / dt
                            netTx = (tx - prevNet.tx) / dt
                        }
                        prevNet = ({ rx: rx, tx: tx, time: now })
                    }
                    break
                }
            }
        }
        netHistory = netHistory.concat([[netRx, netTx]]).slice(-20)

        if (!psProc.running) psProc.running = true
    }

    FileView { id: statFile; path: "/proc/stat"; blockAllReads: true; preload: false; printErrors: false }
    FileView { id: memFile; path: "/proc/meminfo"; blockAllReads: true; preload: false; printErrors: false }
    FileView { id: cpuInfoFile; path: "/proc/cpuinfo"; blockAllReads: true; preload: false; printErrors: false }
    FileView { id: routeFile; path: "/proc/net/route"; blockAllReads: true; preload: false; printErrors: false }
    FileView { id: netFile; path: "/proc/net/dev"; blockAllReads: true; preload: false; printErrors: false }
    FileView { id: tempFile; path: win.cpuTempPath; blockAllReads: true; preload: false; printErrors: false }

    Process {
        id: hwmonScan
        command: ["sh", "-c", "for h in /sys/class/hwmon/hwmon*; do [ -r \"$h/name\" ] || continue; n=$(cat \"$h/name\" 2>/dev/null); case \"$n\" in coretemp|k10temp|zenpower|cpu_thermal) printf '%s' \"$h/temp1_input\"; exit 0;; esac; done"]
        stdout: StdioCollector {
            onStreamFinished: {
                var p = text.trim()
                if (p !== "") {
                    win.cpuTempPath = p
                    win.refreshTemp()
                }
            }
        }
    }

    Process {
        id: psProc
        command: ["ps", "-eo", "comm,%cpu", "--sort=-%cpu", "--no-headers"]
        stdout: StdioCollector {
            onStreamFinished: {
                var out = []
                var rows = text.split("\n")
                for (var i = 0; i < rows.length; i++) {
                    var row = rows[i].trim()
                    if (row === "") continue
                    var m = row.match(/^(.*?)\s+([\d.]+)$/)
                    if (!m) continue
                    var name = m[1].trim()
                    if (name === "ps" || name === "sh" || name === "bash") continue
                    out.push({ name: name, pct: parseFloat(m[2]) || 0 })
                    if (out.length >= 3) break
                }
                win.procs = out
            }
        }
    }

    Timer {
        id: sampler
        interval: 2000
        repeat: true
        running: shellRoot.deckOpen
        triggeredOnStart: true
        onTriggered: win.sample()
    }

    Timer {
        id: closeTimer
        interval: shellRoot.morphDuration + 40
        repeat: false
        onTriggered: if (!shellRoot.deckOpen) shellRoot.finishDeckClose()
    }

    Connections {
        target: shellRoot
        function onDeckOpenChanged() {
            if (shellRoot.deckOpen) {
                closeTimer.stop()
                win.reveal = 1
                stage.forceActiveFocus()
            } else {
                win.reveal = 0
                closeTimer.restart()
            }
        }
    }

    Component.onCompleted: {
        hwmonScan.running = true
        if (shellRoot.deckOpen) {
            reveal = 1
            stage.forceActiveFocus()
        }
    }

    // Visual layer: full-screen transparent click-catcher, panel anchored bottom-center.
    Item {
        id: stage
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: if (shellRoot.deckOpen) shellRoot.closeDeck()

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onClicked: if (shellRoot.deckOpen) shellRoot.closeDeck()
        }

        Rectangle {
            id: shadowSource
            anchors.fill: panel
            radius: 0
            topLeftRadius: panel.topLeftRadius
            topRightRadius: panel.topRightRadius
            bottomLeftRadius: 0
            bottomRightRadius: 0
            color: "#000000"
            visible: false
        }

        MultiEffect {
            source: shadowSource
            x: shadowSource.x
            y: shadowSource.y + 10
            width: shadowSource.width
            height: shadowSource.height
            autoPaddingEnabled: true
            blurEnabled: true
            blur: 1.0
            blurMax: 64
            opacity: 0.62 * panel.opacity
        }

        Rectangle {
            id: panel
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: win.bottomMargin - (1 - win.reveal) * (height + 16)
            width: win.panelW
            height: win.panelH
            opacity: Math.min(1, win.reveal * 2.2)
            scale: 0.96 + 0.04 * win.reveal
            transformOrigin: Item.Bottom
            clip: true
            radius: 0
            topLeftRadius: 28
            topRightRadius: 28
            bottomLeftRadius: 0
            bottomRightRadius: 0
            color: shellRoot.cSurface

            Rectangle {
                anchors.fill: parent
                radius: 0
                topLeftRadius: parent.topLeftRadius
                topRightRadius: parent.topRightRadius
                bottomLeftRadius: 0
                bottomRightRadius: 0
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.06) }
                    GradientStop { position: 0.34; color: Qt.rgba(1, 1, 1, 0) }
                    GradientStop { position: 0.78; color: Qt.rgba(0, 0, 0, 0) }
                    GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.12) }
                }
            }

            // Outline shifted down and clipped at the screen edge, matching the notch:
            // no border along the attached bottom edge, square bottom corners.
            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.bottomMargin: -12
                radius: 0
                topLeftRadius: parent.topLeftRadius
                topRightRadius: parent.topRightRadius
                bottomLeftRadius: 0
                bottomRightRadius: 0
                color: "transparent"
                border.width: 1
                border.color: shellRoot.cAccentLine
            }

            // Swallow clicks inside the panel so only outside clicks dismiss it.
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
                onPressed: function(mouse) { mouse.accepted = true }
            }

            Row {
                id: deckRow
                x: win.padX
                y: win.padY
                height: win.innerH
                spacing: win.sectionGap
                opacity: Math.min(1, win.reveal * 1.25)
                transform: Translate { y: (1 - win.reveal) * 8 }

                // ------------------------------------------------------- CLOCK
                Item {
                    width: 160
                    height: win.innerH

                    Label {
                        id: weekday
                        anchors.top: parent.top
                        anchors.left: parent.left
                        text: win.en.dayName(clock.date.getDay())
                        px: 9.5
                    }

                    Text {
                        id: bigTime
                        anchors.top: weekday.bottom
                        anchors.topMargin: -5
                        anchors.left: parent.left
                        text: Qt.formatTime(clock.date, "HH:mm")
                        color: shellRoot.cText
                        font.family: win.mono
                        font.pixelSize: 46
                        font.weight: Font.DemiBold
                        textFormat: Text.PlainText
                    }

                    Label {
                        id: dateLine
                        anchors.top: bigTime.bottom
                        anchors.topMargin: -5
                        anchors.left: parent.left
                        text: win.en.toString(clock.date, "d MMMM") + " · week " + win.weekNumber(clock.date)
                        px: 9
                        color: shellRoot.cTextDim
                    }

                    Column {
                        id: powerBand
                        anchors.top: dateLine.bottom
                        anchors.topMargin: 7
                        anchors.left: parent.left
                        spacing: 2

                        Row {
                            spacing: 5
                            Rectangle {
                                width: 5
                                height: 5
                                radius: 2.5
                                anchors.verticalCenter: parent.verticalCenter
                                color: shellRoot.powerOverride ? shellRoot.cWarn : shellRoot.cAccent
                            }
                            Text {
                                text: shellRoot.powerProfileLabel + " · " + shellRoot.powerWatts.toFixed(1) + " W"
                                color: shellRoot.cText
                                font.family: win.mono
                                font.pixelSize: 10
                                font.weight: Font.DemiBold
                                textFormat: Text.PlainText
                            }
                        }
                        Text {
                            text: "fan " + (shellRoot.fanPath !== "" ? shellRoot.fanRpm + " rpm" : "-- rpm")
                                  + " · " + (win.cpuTemp > 0 ? Math.round(win.cpuTemp) + " °C" : "-- °C")
                            color: shellRoot.cTextDim
                            font.family: win.mono
                            font.pixelSize: 10
                            textFormat: Text.PlainText
                        }
                    }

                    CapsuleBar {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: metaRow.top
                        anchors.bottomMargin: 16
                        height: 5
                        value: win.dayFraction
                    }

                    Item {
                        id: metaRow
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: 15

                        Label {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            text: shellRoot.batteryIcon
                            px: 11
                            color: shellRoot.cTextMuted
                            font.capitalization: Font.MixedCase
                            font.letterSpacing: 0
                        }
                        Text {
                            anchors.left: parent.left
                            anchors.leftMargin: 17
                            anchors.verticalCenter: parent.verticalCenter
                            text: shellRoot.hasBattery ? shellRoot.batteryText : "--%"
                            color: shellRoot.cText
                            font.family: win.mono
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                            textFormat: Text.PlainText
                        }

                        Label {
                            anchors.right: volumeText.left
                            anchors.rightMargin: 5
                            anchors.verticalCenter: parent.verticalCenter
                            text: shellRoot.volumeIcon
                            px: 11
                            color: shellRoot.cTextMuted
                            font.capitalization: Font.MixedCase
                            font.letterSpacing: 0
                        }
                        Text {
                            id: volumeText
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: shellRoot.volumeText
                            color: shellRoot.cText
                            font.family: win.mono
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                            textFormat: Text.PlainText
                        }
                    }
                }

                VSep {}

                // ------------------------------------------------------ SYSTEM
                Item {
                    width: 240
                    height: win.innerH

                    Row {
                        id: gaugeRow
                        anchors.top: parent.top
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 8

                        RingGauge {
                            value: win.cpuLoad
                            color: shellRoot.cAccent
                            label: "cpu · " + (win.cpuTemp > 0 ? Math.round(win.cpuTemp) + "°" : "--°")
                        }
                        RingGauge {
                            value: win.memFrac
                            color: shellRoot.cAccent
                            label: "mem · " + win.memUsedGiB.toFixed(1) + "g"
                        }
                        RingGauge {
                            value: win.batteryPct / 100
                            color: win.batteryColor
                            label: shellRoot.hasBattery ? "bat · " + win.batteryPct + "%" : "bat · --"
                        }
                    }

                    Item {
                        id: systemLower
                        anchors.top: gaugeRow.bottom
                        anchors.topMargin: 7
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom

                        Item {
                            id: procBlock
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: 132

                            Label {
                                id: procHead
                                anchors.top: parent.top
                                anchors.left: parent.left
                                text: "processes"
                                px: 8.5
                            }

                            Column {
                                anchors.top: procHead.bottom
                                anchors.topMargin: 4
                                anchors.left: parent.left
                                anchors.right: parent.right
                                spacing: 3

                                Repeater {
                                    model: win.procs.length > 0 ? win.procs : [{ name: "—", pct: 0 }, { name: "—", pct: 0 }, { name: "—", pct: 0 }]

                                    Row {
                                        required property var modelData
                                        required property int index
                                        width: procBlock.width
                                        height: 14
                                        spacing: 4

                                        Label {
                                            width: 68
                                            anchors.verticalCenter: parent.verticalCenter
                                            elide: Text.ElideRight
                                            text: modelData.name
                                            px: 9
                                            color: shellRoot.cText
                                            font.capitalization: Font.MixedCase
                                            font.letterSpacing: 0
                                        }
                                        Label {
                                            width: 26
                                            anchors.verticalCenter: parent.verticalCenter
                                            horizontalAlignment: Text.AlignRight
                                            text: Math.round(modelData.pct) + "%"
                                            px: 9
                                            color: shellRoot.cTextDim
                                            font.capitalization: Font.MixedCase
                                            font.letterSpacing: 0
                                        }
                                        CapsuleBar {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 30
                                            height: 4
                                            value: Math.max(0, Math.min(1, modelData.pct / 100))
                                        }
                                    }
                                }
                            }
                        }

                        Item {
                            id: coreBlock
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: 96

                            Label {
                                id: coreHead
                                anchors.top: parent.top
                                anchors.left: parent.left
                                text: "cores"
                                px: 8.5
                            }
                            Label {
                                anchors.top: parent.top
                                anchors.right: parent.right
                                text: win.cpuFreq.toFixed(1) + " ghz"
                                px: 8.5
                            }

                            CoreGraph {
                                anchors.top: coreHead.bottom
                                anchors.topMargin: 5
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                loads: win.coreLoads
                            }
                        }
                    }
                }

                VSep {}

                // ----------------------------------------------------- NETWORK
                Item {
                    width: 160
                    height: win.innerH

                    Label {
                        id: netHead
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        elide: Text.ElideRight
                        text: "net · " + (win.netIface !== "" ? win.netIface : "offline")
                        px: 9.5
                    }

                    SpeedRow {
                        id: downRow
                        anchors.top: netHead.bottom
                        anchors.topMargin: 5
                        width: parent.width
                        tag: "rx"
                        bytes: win.netRx
                    }
                    SpeedRow {
                        id: upRow
                        anchors.top: downRow.bottom
                        width: parent.width
                        tag: "tx"
                        bytes: win.netTx
                    }

                    NetGraph {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: 60
                        history: win.netHistory
                        peak: win.netPeak
                    }
                }
            }
        }
    }

    // ------------------------------------------------------------ COMPONENTS

    component Label: Text {
        property real px: 9
        textFormat: Text.PlainText
        color: win.shellRoot.cTextMuted
        font.family: win.mono
        font.pixelSize: px
        font.letterSpacing: px * 0.12
        font.capitalization: Font.AllUppercase
    }

    component VSep: Item {
        width: 4
        height: win.innerH

        Repeater {
            model: 15

            Rectangle {
                required property int index
                x: (parent.width - width) / 2
                y: index * ((parent.height - height) / 14)
                width: 2.8
                height: 2.8
                radius: width / 2
                color: win.shellRoot.cBorderStrong
            }
        }
    }

    // Continuous capsule meter, matching the island scrubber (rounded track +
    // accent fill). Replaces the old segmented dot bars everywhere in the Deck.
    component CapsuleBar: Item {
        id: meter
        property real value: 0
        property color trackColor: Qt.rgba(1, 1, 1, 0.13)
        property color fillColor: win.shellRoot.cAccent

        Rectangle {
            anchors.fill: parent
            radius: height / 2
            color: meter.trackColor
        }
        Rectangle {
            width: meter.value <= 0 ? 0 : Math.max(meter.height, Math.min(1, meter.value) * parent.width)
            height: parent.height
            radius: height / 2
            color: meter.fillColor
        }
    }

    component RingGauge: Column {
        id: gauge
        property real value: 0
        property color color: win.shellRoot.cAccent
        property string label: ""
        width: 68
        spacing: 4

        Ring {
            anchors.horizontalCenter: parent.horizontalCenter
            size: 58
            thickness: 5
            trackColor: win.shellRoot.cBorderHex
            color: gauge.color
            value: gauge.value
            centerText: String(Math.round(Math.max(0, Math.min(1, gauge.value)) * 100))
            centerSize: 16
            centerBold: true
            centerColor: win.shellRoot.cText
        }

        Label {
            // Trailing letter-spacing extends the layout box past the ink; nudge
            // the caption right so it sits optically centred under the ring.
            x: 1
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: gauge.label
            px: 8.5
        }
    }

    component SpeedRow: Item {
        id: speed
        property string tag: ""
        property real bytes: 0
        readonly property var parts: win.rateParts(bytes)
        width: 160
        height: 29

        Label {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: speed.tag
            px: 9
        }
        Text {
            id: speedValue
            anchors.left: parent.left
            anchors.leftMargin: 22
            anchors.verticalCenter: parent.verticalCenter
            text: speed.parts[0]
            color: win.shellRoot.cText
            font.family: win.mono
            font.pixelSize: 25
            font.weight: Font.DemiBold
            textFormat: Text.PlainText
        }
        Label {
            anchors.left: speedValue.right
            anchors.leftMargin: 5
            anchors.baseline: speedValue.baseline
            text: speed.parts[1]
            px: 8.5
        }
    }

    // Per-core capsule bars in the island equalizer language: thin rounded
    // columns, accent-to-faded gradient, faint full-height tracks.
    component CoreGraph: Item {
        id: coreGraph
        property var loads: []
        readonly property int barCount: 12
        readonly property real gap: 3
        readonly property real barWidth: (width - (barCount - 1) * gap) / barCount

        Row {
            anchors.fill: parent
            spacing: coreGraph.gap

            Repeater {
                model: coreGraph.barCount

                Item {
                    id: coreBar
                    required property int index
                    readonly property real load: Math.max(0, Math.min(1, coreGraph.loads[index] ?? 0))
                    width: coreGraph.barWidth
                    height: coreGraph.height

                    Rectangle {
                        anchors.fill: parent
                        radius: width / 2
                        color: Qt.rgba(1, 1, 1, 0.10)
                    }

                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: coreBar.load > 0 ? Math.max(coreBar.width, coreBar.load * coreGraph.height) : 0
                        radius: Math.min(width, height) / 2
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: win.shellRoot.cAccent }
                            GradientStop { position: 1.0; color: Qt.rgba(win.shellRoot.cAccent.r, win.shellRoot.cAccent.g, win.shellRoot.cAccent.b, 0.45) }
                        }
                        Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                    }
                }
            }
        }
    }

    // Mirrored 20-sample network history: rx rises above the centre line in
    // accent, tx hangs below it in text-dim, both on one shared peak scale.
    component NetGraph: Item {
        id: netGraph
        property var history: []
        property real peak: 10240
        readonly property int barCount: 20
        readonly property real gap: 2
        readonly property real barWidth: (width - (barCount - 1) * gap) / barCount
        readonly property real halfHeight: (height - gap) / 2

        Row {
            anchors.fill: parent
            spacing: netGraph.gap

            Repeater {
                model: netGraph.barCount

                Item {
                    id: netCol
                    required property int index
                    readonly property var pair: netGraph.history[index - netGraph.barCount + netGraph.history.length] ?? [0, 0]
                    readonly property real rxFrac: Math.max(0, Math.min(1, netCol.pair[0] / Math.max(1, netGraph.peak)))
                    readonly property real txFrac: Math.max(0, Math.min(1, netCol.pair[1] / Math.max(1, netGraph.peak)))
                    width: netGraph.barWidth
                    height: netGraph.height

                    Rectangle {
                        x: 0
                        y: 0
                        width: parent.width
                        height: netGraph.halfHeight
                        radius: width / 2
                        color: Qt.rgba(1, 1, 1, 0.08)
                    }
                    Rectangle {
                        x: 0
                        y: netGraph.halfHeight + netGraph.gap
                        width: parent.width
                        height: netGraph.halfHeight
                        radius: width / 2
                        color: Qt.rgba(1, 1, 1, 0.08)
                    }

                    // rx grows up from the centre line; bright at the outer tip.
                    Rectangle {
                        x: 0
                        y: netGraph.halfHeight - height
                        width: parent.width
                        height: netCol.rxFrac > 0 ? Math.max(netCol.width, netCol.rxFrac * netGraph.halfHeight) : 0
                        radius: Math.min(width, height) / 2
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: win.shellRoot.cAccent }
                            GradientStop { position: 1.0; color: Qt.rgba(win.shellRoot.cAccent.r, win.shellRoot.cAccent.g, win.shellRoot.cAccent.b, 0.45) }
                        }
                        Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                    }
                    // tx grows down from the centre line; bright at the outer tip.
                    Rectangle {
                        x: 0
                        y: netGraph.halfHeight + netGraph.gap
                        width: parent.width
                        height: netCol.txFrac > 0 ? Math.max(netCol.width, netCol.txFrac * netGraph.halfHeight) : 0
                        radius: Math.min(width, height) / 2
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Qt.rgba(win.shellRoot.cTextDim.r, win.shellRoot.cTextDim.g, win.shellRoot.cTextDim.b, 0.45) }
                            GradientStop { position: 1.0; color: win.shellRoot.cTextDim }
                        }
                        Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                    }
                }
            }
        }
    }
}
