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
    readonly property int panelW: 892
    readonly property int panelH: 184
    readonly property int padX: 20
    readonly property int padY: 18
    readonly property int innerH: panelH - 2 * padY
    readonly property int bottomMargin: shellRoot.panelMargin
    readonly property int sectionGap: 12
    readonly property string mono: "JetBrainsMono Nerd Font"

    anchors { top: true; left: true; right: true; bottom: true }
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shellRoot.deckOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "orbit-deck"
    WlrLayershell.exclusionMode: ExclusionMode.Ignore

    property real reveal: 0
    Behavior on reveal { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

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
    readonly property string artSource: {
        var p = shellRoot.activePlayer
        return p && p.trackArtUrl ? String(p.trackArtUrl) : ""
    }
    readonly property string mediaHeader: {
        var p = shellRoot.activePlayer
        return p && p.identity ? String(p.identity) : "media"
    }
    readonly property string mediaTitleText: {
        if (!shellRoot.mediaActive) return "Nothing playing"
        return shellRoot.mediaTitle !== "" ? String(shellRoot.mediaTitle) : "Untitled"
    }
    readonly property string mediaArtistText: {
        if (!shellRoot.mediaActive) return "no active player"
        return shellRoot.mediaArtist !== "" ? String(shellRoot.mediaArtist) : "Unknown artist"
    }

    // MPRIS position is not reactive in Quickshell; poll it once per second while
    // the deck is mounted, and keep a local copy for the seek bar and time labels.
    property real mediaPos: 0
    readonly property real mediaDur: shellRoot.mediaLength
    readonly property real mediaFrac: mediaDur > 0 ? Math.max(0, Math.min(1, mediaPos / mediaDur)) : 0

    function syncMediaPos() {
        if (!shellRoot.mediaActive) {
            mediaPos = 0
            return
        }
        var p = shellRoot.activePlayer
        if (!p) {
            mediaPos = 0
            return
        }
        var raw = Number(p.position) || 0
        if (raw < 0) raw = 0
        mediaPos = mediaDur > 0 ? Math.min(raw, mediaDur) : raw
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
        interval: 240
        repeat: false
        onTriggered: if (!shellRoot.deckOpen) shellRoot.finishDeckClose()
    }

    Timer {
        id: mediaPosTimer
        interval: 1000
        repeat: true
        running: shellRoot.deckOpen && shellRoot.mediaActive
        triggeredOnStart: true
        onTriggered: win.syncMediaPos()
    }

    Connections {
        target: shellRoot
        function onDeckOpenChanged() {
            if (shellRoot.deckOpen) {
                closeTimer.stop()
                win.reveal = 1
                win.syncMediaPos()
                stage.forceActiveFocus()
            } else {
                win.reveal = 0
                closeTimer.restart()
            }
        }
        function onActivePlayerChanged() { win.syncMediaPos() }
        function onMediaPlayingChanged() { win.syncMediaPos() }
        function onMediaTitleChanged() { win.syncMediaPos() }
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
            radius: panel.radius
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
            anchors.bottomMargin: win.bottomMargin + (1 - win.reveal) * (height + win.bottomMargin + 16)
            width: win.panelW
            height: win.panelH
            opacity: win.reveal
            radius: 28
            color: shellRoot.cSurface
            border.width: 1
            border.color: shellRoot.cAccentLine

            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.06) }
                    GradientStop { position: 0.34; color: Qt.rgba(1, 1, 1, 0) }
                    GradientStop { position: 0.78; color: Qt.rgba(0, 0, 0, 0) }
                    GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.12) }
                }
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

                    BarSeg {
                        id: dayBar
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: metaRow.top
                        anchors.bottomMargin: 16
                        height: 5
                        bars: 24
                        f: win.dayFraction
                        onColor: shellRoot.cAccent
                        offColor: Qt.rgba(1, 1, 1, 0.14)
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
                        spacing: 12

                        RingGauge {
                            width: 72
                            value: win.cpuLoad
                            label: "cpu · " + (win.cpuTemp > 0 ? Math.round(win.cpuTemp) + "°" : "--°")
                            onColor: shellRoot.cAccent
                            offColor: Qt.rgba(1, 1, 1, 0.14)
                        }
                        RingGauge {
                            width: 72
                            value: win.memFrac
                            label: "mem · " + win.memUsedGiB.toFixed(1) + "g"
                            onColor: shellRoot.cAccent
                            offColor: Qt.rgba(1, 1, 1, 0.14)
                        }
                        RingGauge {
                            width: 72
                            value: win.batteryPct / 100
                            label: shellRoot.hasBattery ? "bat · " + win.batteryPct + "%" : "bat · --"
                            onColor: shellRoot.cAccent
                            offColor: Qt.rgba(1, 1, 1, 0.14)
                        }
                    }

                    Item {
                        id: systemLower
                        anchors.top: gaugeRow.bottom
                        anchors.topMargin: 6
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom

                        Item {
                            id: procBlock
                            anchors.left: parent.left
                            anchors.top: parent.top
                            width: 132
                            height: 63

                            Label {
                                id: procHead
                                anchors.top: parent.top
                                anchors.left: parent.left
                                text: "processes"
                                px: 8.5
                            }

                            Column {
                                anchors.top: procHead.bottom
                                anchors.topMargin: 3
                                anchors.left: parent.left
                                anchors.right: parent.right
                                spacing: 2

                                Repeater {
                                    model: win.procs.length > 0 ? win.procs : [{ name: "—", pct: 0 }, { name: "—", pct: 0 }, { name: "—", pct: 0 }]

                                    Row {
                                        id: procRow
                                        required property var modelData
                                        required property int index
                                        width: procBlock.width
                                        height: 13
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
                                        BarSeg {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 30
                                            height: 4
                                            bars: 6
                                            f: Math.max(0, Math.min(1, modelData.pct / 100))
                                            onColor: shellRoot.cAccent
                                            offColor: Qt.rgba(1, 1, 1, 0.12)
                                            spacing: 2
                                        }
                                    }
                                }
                            }
                        }

                        Item {
                            id: coreBlock
                            anchors.right: parent.right
                            anchors.top: parent.top
                            width: 96
                            height: 63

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

                            Row {
                                id: coreGrid
                                width: parent.width
                                readonly property int n: win.coreLoads.length > 0 ? win.coreLoads.length : 12
                                readonly property real d: Math.min(7, (width - (n - 1) * spacing) / Math.max(1, n))
                                anchors.top: coreHead.bottom
                                anchors.topMargin: 3
                                anchors.horizontalCenter: parent.horizontalCenter
                                spacing: 2

                                Repeater {
                                    model: coreGrid.n

                                    Column {
                                        id: coreCol
                                        required property int index
                                        readonly property int lvl: Math.round(1 + 5 * (win.coreLoads[coreCol.index] ?? 0))
                                        spacing: 2

                                        Repeater {
                                            model: 6

                                            Rectangle {
                                                required property int index
                                                readonly property int up: 6 - index
                                                width: coreGrid.d
                                                height: coreGrid.d
                                                radius: coreGrid.d / 2
                                                color: up > coreCol.lvl ? Qt.rgba(1, 1, 1, 0.12) : (up === coreCol.lvl ? shellRoot.cText : shellRoot.cTextMuted)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                VSep {}

                // ----------------------------------------------------- NETWORK
                Item {
                    width: 156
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
                        icon: "\u{F0045}"
                        bytes: win.netRx
                    }
                    SpeedRow {
                        id: upRow
                        anchors.top: downRow.bottom
                        width: parent.width
                        icon: "\u{F005D}"
                        bytes: win.netTx
                    }

                    Row {
                        id: netHist
                        readonly property real d: (width - 19 * spacing) / 20
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        spacing: 2
                        height: 8 * d + 7 * 2

                        Repeater {
                            model: 20

                            Column {
                                id: netCol
                                required property int index
                                readonly property var pair: win.netHistory[index - 20 + win.netHistory.length] ?? [0, 0]
                                readonly property int rxLvl: pair[0] > 0 ? Math.min(4, Math.max(1, Math.ceil(4 * pair[0] / win.netPeak))) : 0
                                readonly property int txLvl: pair[1] > 0 ? Math.min(4, Math.max(1, Math.ceil(4 * pair[1] / win.netPeak))) : 0
                                spacing: 2

                                Repeater {
                                    model: 8

                                    Rectangle {
                                        required property int index
                                        readonly property bool tx: index >= 4
                                        readonly property int level: tx ? index - 3 : 4 - index
                                        readonly property bool lit: level <= (tx ? netCol.txLvl : netCol.rxLvl)
                                        width: netHist.d
                                        height: netHist.d
                                        radius: netHist.d / 2
                                        color: lit ? (tx ? shellRoot.cTextDim : shellRoot.cAccent) : Qt.rgba(1, 1, 1, 0.11)
                                    }
                                }
                            }
                        }
                    }
                }

                VSep {}

                // ------------------------------------------------------- MEDIA
                Item {
                    width: 212
                    height: win.innerH

                    Label {
                        id: mediaHead
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.rightMargin: 10
                        elide: Text.ElideRight
                        text: win.mediaHeader
                        px: 9.5
                    }
                    Rectangle {
                        anchors.right: parent.right
                        anchors.verticalCenter: mediaHead.verticalCenter
                        width: 4
                        height: 4
                        radius: 2
                        color: shellRoot.mediaPlaying ? shellRoot.cAccent : shellRoot.cTextFaint
                    }

                    Row {
                        id: artRow
                        anchors.top: mediaHead.bottom
                        anchors.topMargin: 6
                        anchors.left: parent.left
                        width: parent.width
                        spacing: 10

                        Rectangle {
                            id: artFrame
                            width: 64
                            height: 64
                            radius: 16
                            color: shellRoot.cSurfaceInset
                            border.width: 1
                            border.color: shellRoot.cBorder
                            clip: false

                            Text {
                                anchors.centerIn: parent
                                visible: artImage.status !== Image.Ready
                                text: "󰝚"
                                color: shellRoot.cAccent
                                font.family: win.mono
                                font.pixelSize: 24
                            }
                            Item {
                                id: artClip
                                anchors.fill: parent
                                anchors.margins: 4
                                visible: false

                                Image {
                                    id: artImage
                                    anchors.fill: parent
                                    source: win.artSource
                                    sourceSize: Qt.size(168, 168)
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    cache: true
                                    smooth: true
                                }
                            }
                            Rectangle {
                                id: artMask
                                anchors.fill: artClip
                                radius: 12
                                color: "black"
                                visible: false
                                layer.enabled: true
                            }
                            MultiEffect {
                                anchors.fill: artClip
                                source: artImage
                                maskEnabled: true
                                maskSource: artMask
                                visible: artImage.status === Image.Ready
                            }
                        }

                        Item {
                            width: 138
                            height: 64

                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width
                                spacing: 3

                                Text {
                                    width: parent.width
                                    text: win.mediaTitleText
                                    color: shellRoot.mediaActive ? shellRoot.cText : shellRoot.cTextMuted
                                    font.family: win.mono
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                    wrapMode: Text.Wrap
                                    maximumLineCount: 2
                                    elide: Text.ElideRight
                                    textFormat: Text.PlainText
                                }
                                Text {
                                    width: parent.width
                                    text: win.mediaArtistText
                                    color: shellRoot.cTextMuted
                                    font.family: win.mono
                                    font.pixelSize: 10
                                    elide: Text.ElideRight
                                    textFormat: Text.PlainText
                                }
                            }
                        }
                    }

                    Item {
                        id: progress
                        anchors.top: artRow.bottom
                        anchors.topMargin: 8
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: 6

                        BarSeg {
                            anchors.fill: parent
                            bars: 24
                            f: win.mediaFrac
                            onColor: shellRoot.cAccent
                            offColor: Qt.rgba(1, 1, 1, 0.14)
                        }
                        MouseArea {
                            anchors.fill: parent
                            enabled: !!shellRoot.activePlayer && shellRoot.activePlayer.canSeek && win.mediaDur > 0
                            onClicked: function(mouse) {
                                var f = Math.max(0, Math.min(1, mouse.x / width))
                                shellRoot.seekMediaTo(f)
                                win.mediaPos = f * win.mediaDur
                                mediaPosTimer.restart()
                            }
                        }
                    }

                    Item {
                        id: timeRow
                        anchors.top: progress.bottom
                        anchors.topMargin: 4
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: 12

                        Label {
                            anchors.left: parent.left
                            anchors.baseline: parent.bottom
                            text: shellRoot.activePlayer ? shellRoot.mediaTime(win.mediaPos) : "0:00"
                            px: 9
                            color: shellRoot.cTextMuted
                            font.capitalization: Font.MixedCase
                            font.letterSpacing: 0
                        }
                        Label {
                            anchors.right: parent.right
                            anchors.baseline: parent.bottom
                            visible: win.mediaDur > 0
                            text: shellRoot.mediaTime(win.mediaDur)
                            px: 9
                            color: shellRoot.cTextMuted
                            font.capitalization: Font.MixedCase
                            font.letterSpacing: 0
                        }
                    }

                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        height: 26
                        spacing: 12

                        TransportButton {
                            glyph: "󰒮"
                            iconSize: 15
                            available: !!shellRoot.activePlayer && shellRoot.activePlayer.canGoPrevious
                            onTriggered: if (shellRoot.activePlayer && shellRoot.activePlayer.canGoPrevious) shellRoot.activePlayer.previous()
                        }
                        Rectangle {
                            id: playBtn
                            anchors.verticalCenter: parent.verticalCenter
                            width: 26
                            height: 26
                            radius: 13
                            opacity: playArea.enabled ? 1 : 0.35
                            color: playArea.containsMouse ? Qt.lighter(shellRoot.cAccent, 1.08) : shellRoot.cAccent

                            Text {
                                anchors.centerIn: parent
                                text: shellRoot.mediaPlaying ? "󰏤" : "󰐊"
                                color: shellRoot.cOnAccent
                                font.family: win.mono
                                font.pixelSize: 12
                            }
                            MouseArea {
                                id: playArea
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: !!shellRoot.activePlayer && shellRoot.activePlayer.canTogglePlaying
                                onClicked: if (shellRoot.activePlayer && shellRoot.activePlayer.canTogglePlaying) shellRoot.activePlayer.togglePlaying()
                            }
                        }
                        TransportButton {
                            glyph: "󰒭"
                            iconSize: 15
                            available: !!shellRoot.activePlayer && shellRoot.activePlayer.canGoNext
                            onTriggered: if (shellRoot.activePlayer && shellRoot.activePlayer.canGoNext) shellRoot.activePlayer.next()
                        }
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

    component BarSeg: Row {
        id: seg
        property int bars: 24
        property real f: 0
        property color onColor: win.shellRoot.cAccent
        property color offColor: Qt.rgba(1, 1, 1, 0.14)
        readonly property int lit: Math.round(bars * Math.max(0, Math.min(1, f)))
        spacing: seg.barSpacing
        property real barSpacing: 3

        Repeater {
            model: seg.bars

            Rectangle {
                required property int index
                width: (seg.width - (seg.bars - 1) * seg.barSpacing) / Math.max(1, seg.bars)
                height: seg.height
                radius: Math.min(width, height) / 2
                color: index < seg.lit ? seg.onColor : seg.offColor
            }
        }
    }

    component RingGauge: Column {
        id: gauge
        property real value: 0
        property real dotSize: 3.3
        property color onColor: win.shellRoot.cAccent
        property color offColor: Qt.rgba(1, 1, 1, 0.14)
        property string label: ""
        spacing: 4

        Item {
            width: 62
            height: 62
            anchors.horizontalCenter: parent.horizontalCenter

            Repeater {
                model: 28

                Rectangle {
                    required property int index
                    readonly property real angle: index / 28 * Math.PI * 2 - Math.PI / 2
                    readonly property real k: Math.max(0, Math.min(1, gauge.value * 28 - index))
                    x: 31 + Math.cos(angle) * 26.5 - width / 2
                    y: 31 + Math.sin(angle) * 26.5 - height / 2
                    width: gauge.dotSize
                    height: gauge.dotSize
                    radius: width / 2
                    color: k <= 0 ? gauge.offColor
                        : k >= 1 ? gauge.onColor
                        : Qt.rgba(gauge.offColor.r + (gauge.onColor.r - gauge.offColor.r) * k,
                                  gauge.offColor.g + (gauge.onColor.g - gauge.offColor.g) * k,
                                  gauge.offColor.b + (gauge.onColor.b - gauge.offColor.b) * k,
                                  gauge.offColor.a + (gauge.onColor.a - gauge.offColor.a) * k)
                }
            }

            Text {
                anchors.centerIn: parent
                text: Math.round(Math.max(0, Math.min(1, gauge.value)) * 100)
                color: win.shellRoot.cText
                font.family: win.mono
                font.pixelSize: 19
                font.weight: Font.DemiBold
                textFormat: Text.PlainText
            }
        }

        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            text: gauge.label
            px: 8.5
        }
    }

    component SpeedRow: Item {
        id: speed
        property string icon: ""
        property real bytes: 0
        readonly property var parts: win.rateParts(bytes)
        width: 156
        height: 29

        Label {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: speed.icon
            px: 13
            color: win.shellRoot.cTextMuted
            font.capitalization: Font.MixedCase
            font.letterSpacing: 0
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
            color: win.shellRoot.cTextMuted
        }
    }

    component TransportButton: Item {
        id: tb
        property string glyph: ""
        property real iconSize: 15
        property bool available: true
        property bool hovered: area.containsMouse
        signal triggered()
        width: 16
        height: 26
        enabled: available
        opacity: available ? 1 : 0.32

        Text {
            anchors.centerIn: parent
            text: tb.glyph
            color: tb.hovered ? win.shellRoot.cAccent : win.shellRoot.cText
            font.family: win.mono
            font.pixelSize: tb.iconSize
            textFormat: Text.PlainText
        }
        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            onClicked: tb.triggered()
        }
    }
}
