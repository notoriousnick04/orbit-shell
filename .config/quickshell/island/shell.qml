import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Notifications
import Quickshell.Services.Mpris
import Quickshell.Services.Polkit
import QtQuick
import QtQuick.Layouts

ShellRoot {
    id: root

    property var notifications: []

    function pushNotification(notification) {
        var now = Date.now()
        var item = {
            id: String(now) + "-" + Math.random(),
            appName: notification.appName || "Notification",
            summary: notification.summary || "",
            body: notification.body || "",
            ts: now
        }
        var arr = notifications.slice()
        arr.unshift(item)
        if (arr.length > 3) arr = arr.slice(0, 3)
        notifications = arr
    }

    function pruneNotifications() {
        var now = Date.now()
        var arr = []
        for (var i = 0; i < notifications.length; i++) {
            if ((now - notifications[i].ts) < 5000) arr.push(notifications[i])
        }
        if (arr.length !== notifications.length) notifications = arr
    }

    NotificationServer {
        id: notifServer
        onNotification: function(notification) {
            notification.tracked = true
            root.pushNotification(notification)
        }
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.pruneNotifications()
    }

    Timer {
        id: panelWindowCloseTimer
        interval: 220
        repeat: false
        onTriggered: if (!root.panelOpen) root.panelWindowMode = false
    }

    property bool launcherOpen: false
    property bool wallpaperPickerOpen: false
    property bool settingsOpen: false
    property bool polkitOpen: false
    property bool keybindsOpen: false
    property bool powerOpen: false
    property bool panelOpen: launcherOpen || wallpaperPickerOpen || settingsOpen || polkitOpen || keybindsOpen || powerOpen
    property bool panelWindowMode: false
    property bool hoverExpanded: false
    property bool expanded: panelOpen
    onPanelOpenChanged: {
        if (panelOpen) { panelWindowCloseTimer.stop(); panelWindowMode = true }
        else panelWindowCloseTimer.restart()
    }

    property string clockText: Qt.formatDateTime(new Date(), "HH:mm")
    property string volumeText: "--%"
    property string volumeIcon: "󰕾"
    property bool volumeMuted: false
    property string batteryText: ""
    property string batteryIcon: "󰁹"
    property bool hasBattery: false
    property bool batteryCharging: false
    property string batteryPath: ""

    property string searchText: ""
    property int selectedIndex: 0
    property var appResults: []
    property var allApps: []

    property string wallpaperDir: "/home/anatolio/Pictures/Wallpapers"
    property string wallpaperPath: ""
    property var wallpaperFiles: []
    property int wallpaperIndex: 0
    property string settingsSection: "network" // network, bluetooth, appearance, defaults
    property string settingsFocus: "sidebar" // sidebar, content
    property int settingsSideIndex: 0
    property int settingsNetIndex: 0
    property int settingsBtIndex: 0
    property string defaultBrowser: "..."
    property string defaultFileManager: "..."
    property string selectedBrowser: ""
    property string selectedFileManager: ""
    property var browserOptions: []
    property var fileManagerOptions: []
    property int defaultsIndex: 0
    property var settingsSections: ["network", "bluetooth", "appearance", "defaults"]

    property string polkitPassword: ""
    property string polkitMessage: ""
    property string polkitPrompt: "Password"
    property bool polkitResponseVisible: false
    property string polkitSupp: ""
    property bool polkitSuppError: false

    property bool wifiEnabled: false
    property string wifiSsid: "Not connected"
    property var wifiNetworks: []
    property string wifiPasswordSsid: ""
    property string wifiPassword: ""

    property bool btEnabled: false
    property var btDevices: []

    property int brightnessValue: 50
    property bool hasBrightness: false
    property bool nightLightEnabled: false

    property int volumeValue: 50
    property bool volumeMutedState: false

    property bool wallpaperEnabled: true

    property bool osdVisible: false
    property string osdLabel: ""
    property string osdIcon: ""
    property int osdValue: 0
    property int lastBrightnessValue: -1
    property int lastVolumePercent: -1

    property var activePlayer: {
        var vals = Mpris.players ? Mpris.players.values : []
        var first = null
        for (var i = 0; i < vals.length; i++) {
            var p = vals[i]
            if (!p) continue
            if (!first) first = p
            if (p.playbackState === MprisPlaybackState.Playing) return p
        }
        return first
    }
    property bool mediaPlaying: activePlayer ? activePlayer.playbackState === MprisPlaybackState.Playing : false
    property bool mediaActive: activePlayer ? (activePlayer.playbackState === MprisPlaybackState.Playing || activePlayer.playbackState === MprisPlaybackState.Paused) : false
    property string mediaTitle: activePlayer && activePlayer.trackTitle ? activePlayer.trackTitle : ""
    property string mediaArtist: activePlayer && activePlayer.trackArtist ? activePlayer.trackArtist : ""
    property string mediaText: {
        if (!mediaActive) return ""
        var t = mediaTitle
        var a = mediaArtist
        if (a !== "" && t !== "") return a + " - " + t
        return t !== "" ? t : (mediaPlaying ? "Playing" : "Paused")
    }

    property string accentColor: "#a6e3a1"

    PolkitAgent {
        id: polkitAgent
        onIsActiveChanged: {
            if (isActive) root.openPolkit()
            else root.closePolkit(false)
        }
        onFlowChanged: {
            root.syncPolkitFlow()
            if (flow) {
                // re-sync when flow signals
            }
        }
    }

    Connections {
        target: polkitAgent.flow
        ignoreUnknownSignals: true
        function onIsResponseRequiredChanged() { root.syncPolkitFlow(); if (polkitAgent.flow && polkitAgent.flow.isResponseRequired) polkitPassInput.forceActiveFocus() }
        function onSupplementaryMessageChanged() { root.syncPolkitFlow() }
        function onSupplementaryIsErrorChanged() { root.syncPolkitFlow() }
        function onInputPromptChanged() { root.syncPolkitFlow() }
        function onIsCompletedChanged() { if (polkitAgent.flow && polkitAgent.flow.isCompleted) root.closePolkit(false) }
        function onFailedChanged() { root.syncPolkitFlow() }
    }

    function syncPolkitFlow() {
        var f = polkitAgent.flow
        if (!f) return
        root.polkitMessage = f.message || f.actionId || "Authentication required"
        root.polkitPrompt = f.inputPrompt && f.inputPrompt !== "" ? f.inputPrompt : "Password"
        root.polkitResponseVisible = f.responseVisible
        root.polkitSupp = f.supplementaryMessage || ""
        root.polkitSuppError = !!f.supplementaryIsError
    }

    function openPolkit() {
        launcherOpen = false
        wallpaperPickerOpen = false
        settingsOpen = false
        keybindsOpen = false
        powerOpen = false
        searchText = ""
        selectedIndex = 0
        root.polkitOpen = true
        root.polkitPassword = ""
        root.polkitSupp = ""
        root.polkitSuppError = false
        syncPolkitFlow()
        polkitPassInput.forceActiveFocus()
    }

    function closePolkit(cancel) {
        if (cancel && polkitAgent.flow && !polkitAgent.flow.isCompleted) {
            polkitAgent.flow.cancelAuthenticationRequest()
        }
        root.polkitOpen = false
        root.polkitPassword = ""
        root.polkitSupp = ""
    }

    function submitPolkit() {
        var f = polkitAgent.flow
        if (!f || !f.isResponseRequired) return
        f.submit(root.polkitPassword)
        root.polkitPassword = ""
    }

    function loadApps() {
        var src = DesktopEntries.applications
        var list = src && src.values ? src.values : []
        var apps = []
        for (var i = 0; i < list.length; i++) {
            var app = list[i]
            if (!app || app.noDisplay) continue
            apps.push({
                name: app.name || "",
                genericName: app.genericName || "",
                icon: app.icon || "",
                entry: app,
                nameLower: (app.name || "").toLowerCase(),
                genericLower: (app.genericName || "").toLowerCase()
            })
        }
        apps.sort(function(a, b) { return a.nameLower.localeCompare(b.nameLower) })
        allApps = apps
    }

    function refreshApps() {
        loadApps()
        var q = searchText.toLowerCase().trim()
        if (q === "") {
            appResults = allApps.slice(0, 8)
        } else {
            var out = []
            for (var i = 0; i < allApps.length && out.length < 8; i++) {
                var a = allApps[i]
                if (a.nameLower.indexOf(q) !== -1 || a.genericLower.indexOf(q) !== -1) out.push(a)
            }
            appResults = out
        }
        if (selectedIndex >= appResults.length) selectedIndex = Math.max(0, appResults.length - 1)
    }

    function closePanels() {
        launcherOpen = false
        wallpaperPickerOpen = false
        settingsOpen = false
        keybindsOpen = false
        powerOpen = false
        if (polkitOpen) closePolkit(true)
        polkitOpen = false
        searchText = ""
        selectedIndex = 0
    }

    function openLauncher() {
        wallpaperPickerOpen = false
        settingsOpen = false
        keybindsOpen = false
        powerOpen = false
        searchText = ""
        selectedIndex = 0
        launcherOpen = true
        refreshApps()
        if (appResults.length === 0) launcherRetryTimer.restart()
        searchInput.forceActiveFocus()
    }
    function closeLauncher() {
        launcherOpen = false
        searchText = ""
        selectedIndex = 0
    }
    function toggleLauncher() {
        if (launcherOpen) closeLauncher()
        else openLauncher()
    }

    function openWallpaperPicker() {
        launcherOpen = false
        settingsOpen = false
        keybindsOpen = false
        powerOpen = false
        searchText = ""
        wallpaperPickerOpen = true
        wallpaperIndex = Math.max(0, wallpaperFiles.indexOf(wallpaperPath))
        loadSavedWallpaper.running = true
        loadWallpapers.running = true
    }
    function closeWallpaperPicker() { wallpaperPickerOpen = false }
    function toggleWallpaperPicker() {
        if (wallpaperPickerOpen) closeWallpaperPicker()
        else openWallpaperPicker()
    }

    function openSettings() {
        launcherOpen = false
        wallpaperPickerOpen = false
        keybindsOpen = false
        powerOpen = false
        searchText = ""
        settingsOpen = true
        settingsFocus = "sidebar"
        settingsSideIndex = Math.max(0, settingsSections.indexOf(settingsSection))
        refreshQuickSettings()
    }
    function closeSettings() { settingsOpen = false }

    function openKeybinds() {
        launcherOpen = false
        wallpaperPickerOpen = false
        settingsOpen = false
        powerOpen = false
        if (polkitOpen) closePolkit(true)
        polkitOpen = false
        keybindsOpen = true
    }
    function closeKeybinds() { keybindsOpen = false }
    function toggleKeybinds() {
        if (keybindsOpen) closeKeybinds()
        else openKeybinds()
    }

    function openPowerMenu() {
        launcherOpen = false
        wallpaperPickerOpen = false
        settingsOpen = false
        keybindsOpen = false
        if (polkitOpen) closePolkit(true)
        polkitOpen = false
        powerOpen = true
    }
    function closePowerMenu() { powerOpen = false }
    function togglePowerMenu() {
        if (powerOpen) closePowerMenu()
        else openPowerMenu()
    }
    function toggleSettings() {
        if (settingsOpen) closeSettings()
        else openSettings()
    }

    function launchSelected() {
        if (appResults.length === 0) return
        var idx = Math.max(0, Math.min(selectedIndex, appResults.length - 1))
        var app = appResults[idx]
        if (app && app.entry && app.entry.execute) app.entry.execute()
        closeLauncher()
    }

    function setWallpaper(path) {
        wallpaperPath = path
        saveWallpaper.command = ["sh", "-c", "mkdir -p /home/anatolio/.config/quickshell && printf '%s' " + "'" + path.replace(/'/g, "'\\''") + "' > /home/anatolio/.config/quickshell/wallpaper.txt"]
        saveWallpaper.running = true
        closeWallpaperPicker()
    }

    function shellQuote(s) {
        return "'" + String(s).replace(/'/g, "'\''") + "'"
    }

    function runCmd(cmd) {
        settingsCmd.running = false
        settingsCmd.command = ["sh", "-c", cmd]
        settingsCmd.running = true
    }

    function refreshWifi() { wifiStatusProc.running = true; wifiListProc.running = true }
    function refreshBt() { btStatusProc.running = true; btListProc.running = true }
    function refreshBrightness() { brightnessProc.running = true }
    function refreshSound() { volumeProc.running = true }
    function refreshDefaults() { defaultAppsProc.running = true }
    function cycleDefault(dir) {
        var opts = []
        var current = ""
        var kind = root.defaultsIndex
        if (kind === 0) { opts = root.browserOptions; current = root.selectedBrowser || root.defaultBrowser }
        else { opts = root.fileManagerOptions; current = root.selectedFileManager || root.defaultFileManager }
        if (!opts || opts.length === 0) return
        var idx = opts.indexOf(current)
        if (idx < 0) idx = 0
        idx = (idx + dir + opts.length) % opts.length
        var val = opts[idx]
        if (kind === 0) root.selectedBrowser = val
        else root.selectedFileManager = val
    }
    function applyDefault() {
        var kind = root.defaultsIndex
        if (kind === 0) {
            var val = root.selectedBrowser || root.defaultBrowser
            if (!val || val === "...") return
            root.runCmd("xdg-settings set default-web-browser " + shellQuote(val))
        } else {
            var val2 = root.selectedFileManager || root.defaultFileManager
            if (!val2 || val2 === "...") return
            root.runCmd("xdg-mime default " + shellQuote(val2) + " inode/directory application/x-gnome-saved-search")
        }
        defaultsRefreshTimer.restart()
    }
    function refreshQuickSettings() { refreshWifi(); refreshBt(); refreshBrightness(); refreshSound(); refreshDefaults() }

    function bumpVolume(dir) {
        var cur = parseInt(root.volumeText) || 0
        var next = dir === "5%+" ? Math.min(150, cur + 5) : Math.max(0, cur - 5)
        root.volumeMuted = false
        root.volumeText = next + "%"
        if (next === 0) root.volumeIcon = "󰖁"
        else if (next < 35) root.volumeIcon = "󰕿"
        else if (next < 70) root.volumeIcon = "󰖀"
        else root.volumeIcon = "󰕾"
        root.lastVolumePercent = next
        showOsd(root.volumeIcon, "Volume", next)
        runCmd("wpctl set-volume -l 1.5 @DEFAULT_AUDIO_SINK@ " + dir)
    }
    function toggleMute() {
        root.volumeMuted = !root.volumeMuted
        root.lastVolumePercent = parseInt(root.volumeText) || 0
        showOsd(root.volumeMuted ? "󰖁" : root.volumeIcon, root.volumeMuted ? "Volume (muted)" : "Volume", parseInt(root.volumeText) || 0)
        runCmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle")
    }
    function bumpBrightness(dir) {
        var next = dir === "5%+" ? Math.min(100, root.brightnessValue + 5) : Math.max(1, root.brightnessValue - 5)
        root.brightnessValue = next
        root.lastBrightnessValue = next
        showOsd("󰃠", "Brightness", next)
        runCmd("brightnessctl set " + next + "%")
    }

    function showOsd(icon, label, value) {
        osdIcon = icon
        osdLabel = label
        osdValue = Math.max(0, Math.min(150, value))
        osdVisible = true
        osdHideTimer.restart()
    }

    property real pendingVolume: -1
    property int pendingBrightness: -1

    function setVolumePercent(pct) {
        pct = Math.max(0, Math.min(150, pct))
        root.volumeMuted = false
        root.volumeText = pct + "%"
        if (pct === 0) root.volumeIcon = "󰖁"
        else if (pct < 35) root.volumeIcon = "󰕿"
        else if (pct < 70) root.volumeIcon = "󰖀"
        else root.volumeIcon = "󰕾"
        root.lastVolumePercent = pct
        if (!root.settingsOpen) showOsd(root.volumeIcon, "Volume", pct)
        pendingVolume = pct / 100
        volumeApplyTimer.restart()
    }

    function setBrightnessPercent(pct) {
        pct = Math.max(1, Math.min(100, pct))
        root.brightnessValue = pct
        root.lastBrightnessValue = pct
        if (!root.settingsOpen) showOsd("󰃠", "Brightness", pct)
        pendingBrightness = pct
        brightnessApplyTimer.restart()
    }

    IpcHandler {
        target: "island"
        function toggleLauncher(): void { root.toggleLauncher() }
        function openLauncher(): void { root.openLauncher() }
        function closeLauncher(): void { root.closeLauncher() }
        function toggleWallpaperPicker(): void { root.toggleWallpaperPicker() }
        function openWallpaperPicker(): void { root.openWallpaperPicker() }
        function closeWallpaperPicker(): void { root.closeWallpaperPicker() }
        function toggleSettings(): void { root.toggleSettings() }
        function openSettings(): void { root.openSettings() }
        function closeSettings(): void { root.closeSettings() }
        function toggleKeybinds(): void { root.toggleKeybinds() }
        function openKeybinds(): void { root.openKeybinds() }
        function closeKeybinds(): void { root.closeKeybinds() }
        function togglePowerMenu(): void { root.togglePowerMenu() }
        function openPowerMenu(): void { root.openPowerMenu() }
        function closePowerMenu(): void { root.closePowerMenu() }
        function volumeUp(): void { root.bumpVolume("5%+") }
        function volumeDown(): void { root.bumpVolume("5%-") }
        function volumeMute(): void { root.toggleMute() }
        function brightnessUp(): void { root.bumpBrightness("5%+") }
        function brightnessDown(): void { root.bumpBrightness("5%-") }
    }

    Process { id: settingsCmd; command: ["sh", "-c", "true"] }
    Process {
        id: defaultAppsProc
        command: ["sh", "-c", "echo BROWSER=$(xdg-settings get default-web-browser 2>/dev/null); echo FILEMAN=$(xdg-mime query default inode/directory 2>/dev/null); echo BROWSERS=$(grep -l 'x-scheme-handler/https' /usr/share/applications/*.desktop 2>/dev/null | xargs -r -n1 basename | sort -u | tr '\\n' ',' ); echo FILEMANS=$(grep -l 'inode/directory' /usr/share/applications/*.desktop 2>/dev/null | xargs -r -n1 basename | sort -u | tr '\\n' ',')"]
        property var lines: []
        stdout: SplitParser { onRead: function(line) { defaultAppsProc.lines.push(line.trim()) } }
        onRunningChanged: {
            if (running) { lines = [] }
            else {
                var browsers = []
                var filemans = []
                for (var i=0;i<lines.length;i++) {
                    var l = lines[i]
                    if (l.indexOf("BROWSER=") === 0) root.defaultBrowser = l.slice(8) || "Not set"
                    if (l.indexOf("FILEMAN=") === 0) root.defaultFileManager = l.slice(8) || "Not set"
                    if (l.indexOf("BROWSERS=") === 0) browsers = l.slice(9).split(",").map(function(x){ return x.trim() }).filter(function(x){ return x !== "" })
                    if (l.indexOf("FILEMANS=") === 0) filemans = l.slice(9).split(",").map(function(x){ return x.trim() }).filter(function(x){ return x !== "" })
                }
                root.browserOptions = browsers
                root.fileManagerOptions = filemans
                if (root.selectedBrowser === "" || browsers.indexOf(root.selectedBrowser) === -1) root.selectedBrowser = root.defaultBrowser
                if (root.selectedFileManager === "" || filemans.indexOf(root.selectedFileManager) === -1) root.selectedFileManager = root.defaultFileManager
            }
        }
    }

    Timer { id: wifiRefreshTimer; interval: 1500; repeat: false; onTriggered: root.refreshWifi() }
    Timer { id: wifiRefreshTimer2; interval: 4000; repeat: false; onTriggered: root.refreshWifi() }
    Timer { id: btRefreshTimer; interval: 1500; repeat: false; onTriggered: root.refreshBt() }
    Timer { id: defaultsRefreshTimer; interval: 400; repeat: false; onTriggered: root.refreshDefaults() }
    Timer { id: osdHideTimer; interval: 1500; repeat: false; onTriggered: root.osdVisible = false }
    Timer {
        id: volumeApplyTimer; interval: 60; repeat: false
        onTriggered: if (root.pendingVolume >= 0) { root.runCmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ " + root.pendingVolume.toFixed(2)); root.pendingVolume = -1 }
    }
    Timer {
        id: brightnessApplyTimer; interval: 60; repeat: false
        onTriggered: if (root.pendingBrightness >= 0) { root.runCmd("brightnessctl set " + root.pendingBrightness + "%"); root.pendingBrightness = -1 }
    }
    Timer {
        id: launcherRetryTimer
        interval: 300
        repeat: true
        property int tries: 0
        onTriggered: {
            if (!root.launcherOpen) { tries = 0; stop(); return }
            root.refreshApps()
            tries += 1
            if (root.appResults.length > 0 || tries >= 10) { tries = 0; stop() }
        }
        onRunningChanged: if (running) tries = 0
    }

    Process {
        id: wifiStatusProc
        command: ["sh", "-c", "nmcli -t -f WIFI g 2>/dev/null; echo '---'; nmcli -t -f ACTIVE,SSID dev wifi 2>/dev/null | grep '^yes:' | head -1 | cut -d: -f2-"]
        property var lines: []
        stdout: SplitParser { onRead: function(line) { wifiStatusProc.lines.push(line.trim()) } }
        onRunningChanged: {
            if (running) lines = []
            else {
                var enabled = false
                var ssid = ""
                for (var i = 0; i < lines.length; i++) {
                    if (lines[i] === "enabled") enabled = true
                    if (lines[i] !== "enabled" && lines[i] !== "disabled" && lines[i] !== "---" && ssid === "" && i > 0) ssid = lines[i]
                }
                root.wifiEnabled = enabled
                root.wifiSsid = ssid !== "" ? ssid : (enabled ? "Not connected" : "Wi-Fi off")
                if (root.wifiPasswordSsid !== "" && root.wifiSsid === root.wifiPasswordSsid) {
                    root.wifiPasswordSsid = ""
                    root.wifiPassword = ""
                }
            }
        }
    }

    Process {
        id: btStatusProc
        command: ["sh", "-c", "bluetoothctl show 2>/dev/null | grep 'Powered:' | head -1"]
        stdout: SplitParser {
            onRead: function(line) {
                root.btEnabled = line.indexOf("yes") !== -1
            }
        }
    }

    Process {
        id: brightnessProc
        command: ["sh", "-c", "brightnessctl -m 2>/dev/null | head -1"]
        stdout: SplitParser {
            onRead: function(line) {
                var parts = line.split(",")
                if (parts.length >= 4) {
                    var p = parts[3].replace("%", "").trim()
                    var n = parseInt(p)
                    if (!isNaN(n)) {
                        var changed = root.lastBrightnessValue !== -1 && n !== root.lastBrightnessValue
                        root.brightnessValue = n
                        root.hasBrightness = true
                        if (changed) root.showOsd("󰃠", "Brightness", n)
                        root.lastBrightnessValue = n
                    }
                }
            }
        }
    }

    Timer {
        interval: 200
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: if (!brightnessProc.running) brightnessProc.running = true
    }

    Process {
        id: wifiListProc
        command: ["sh", "-c", "nmcli -t -f IN-USE,SSID,SIGNAL,SECURITY dev wifi list --rescan no 2>/dev/null | head -8"]
        property var nets: []
        stdout: SplitParser {
            onRead: function(line) {
                var parts = line.split(":")
                if (parts.length >= 4) {
                    var active = parts[0] === "*"
                    var ssid = parts[1] || ""
                    if (ssid === "") return
                    wifiListProc.nets.push({ active: active, ssid: ssid, signal: parts[2] || "", security: parts.slice(3).join(":") || "open" })
                }
            }
        }
        onRunningChanged: {
            if (running) nets = []
            else root.wifiNetworks = nets.slice()
        }
    }

    Process {
        id: btListProc
        command: ["sh", "-c", "bluetoothctl devices 2>/dev/null | head -8"]
        property var devs: []
        stdout: SplitParser {
            onRead: function(line) {
                var m = line.match(/^Device\s+([0-9A-F:]+)\s+(.+)$/)
                if (m) btListProc.devs.push({ mac: m[1], name: m[2] })
            }
        }
        onRunningChanged: {
            if (running) devs = []
            else root.btDevices = devs.slice()
        }
    }

    Process {
        id: ensureWallpaperDir
        command: ["sh", "-c", "mkdir -p " + root.wallpaperDir]
        Component.onCompleted: running = true
    }

    Process {
        id: loadSavedWallpaper
        command: ["sh", "-c", "cat /home/anatolio/.config/quickshell/wallpaper.txt 2>/dev/null"]
        stdout: SplitParser {
            onRead: function(line) {
                var p = line.trim()
                if (p !== "") root.wallpaperPath = p
            }
        }
        Component.onCompleted: running = true
    }


    Process { id: saveWallpaper; command: ["sh", "-c", "true"] }

    Process {
        id: loadWallpapers
        command: ["sh", "-c", "find " + root.wallpaperDir + " -maxdepth 1 -type f \\( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' -o -iname '*.gif' \\) | sort"]
        property var files: []
        stdout: SplitParser {
            onRead: function(line) {
                var p = line.trim()
                if (p !== "") loadWallpapers.files.push(p)
            }
        }
        onRunningChanged: {
            if (running) files = []
            else {
                root.wallpaperFiles = files.slice()
                var idx = root.wallpaperFiles.indexOf(root.wallpaperPath)
                if (idx >= 0) root.wallpaperIndex = idx
                else root.wallpaperIndex = Math.max(0, Math.min(root.wallpaperIndex, root.wallpaperFiles.length - 1))
            }
        }
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.clockText = Qt.formatDateTime(new Date(), "HH:mm")
    }

    Process {
        id: volumeProc
        command: ["sh", "-c", "wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null"]
        stdout: SplitParser {
            onRead: function(line) {
                var m = line.match(/Volume:\s*([0-9.]+)/)
                if (m) {
                    var pct = Math.round(parseFloat(m[1]) * 100)
                    var muted = line.indexOf("[MUTED]") !== -1
                    var changed = root.lastVolumePercent !== -1 && (pct !== root.lastVolumePercent || muted !== root.volumeMuted)
                    root.volumeMuted = muted
                    root.volumeText = pct + "%"
                    if (muted || pct === 0) root.volumeIcon = "󰖁"
                    else if (pct < 35) root.volumeIcon = "󰕿"
                    else if (pct < 70) root.volumeIcon = "󰖀"
                    else root.volumeIcon = "󰕾"
                    if (changed) root.showOsd(root.volumeIcon, muted ? "Volume (muted)" : "Volume", pct)
                    root.lastVolumePercent = pct
                } else {
                    root.volumeText = "--%"
                    root.volumeIcon = "󰖁"
                    root.volumeMuted = false
                }
            }
        }
    }
    Timer {
        interval: 200
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: if (!volumeProc.running) volumeProc.running = true
    }

    Process {
        id: batteryDetect
        command: ["sh", "-c", "ls -d /sys/class/power_supply/BAT* 2>/dev/null | head -1"]
        stdout: SplitParser {
            onRead: function(line) {
                var p = line.trim()
                if (p.length > 0) {
                    root.batteryPath = p
                    root.hasBattery = true
                    batteryPoll.running = true
                    batteryPoll.triggered()
                } else {
                    root.hasBattery = false
                }
            }
        }
        Component.onCompleted: running = true
    }

    Process {
        id: batteryProc
        command: ["sh", "-c", root.batteryPath !== "" ? "cat " + root.batteryPath + "/capacity 2>/dev/null; echo '---'; cat " + root.batteryPath + "/status 2>/dev/null" : "echo ''"]
        property var lines: []
        stdout: SplitParser {
            onRead: function(line) { batteryProc.lines.push(line.trim()) }
        }
        onRunningChanged: {
            if (running) {
                lines = []
            } else {
                var cap = ""
                var status = ""
                for (var i = 0; i < lines.length; i++) {
                    if (lines[i] === "---") continue
                    if (cap === "") cap = lines[i]
                    else if (status === "") status = lines[i]
                }
                if (cap !== "" && cap !== "''") {
                    var pct = parseInt(cap)
                    var charging = status === "Charging" || status === "Full"
                    root.batteryCharging = charging
                    root.batteryText = cap + "%"
                    if (charging) root.batteryIcon = ""
                    else if (pct >= 90) root.batteryIcon = "󰁹"
                    else if (pct >= 70) root.batteryIcon = "󰂁"
                    else if (pct >= 50) root.batteryIcon = "󰁿"
                    else if (pct >= 30) root.batteryIcon = "󰁽"
                    else if (pct >= 10) root.batteryIcon = "󰁻"
                    else root.batteryIcon = "󰂎"
                }
            }
        }
    }
    Timer {
        id: batteryPoll
        interval: 500
        running: false
        repeat: true
        onTriggered: { if (root.hasBattery && root.batteryPath !== "") batteryProc.running = true }
    }


    // Dynamic island
    PanelWindow {
        id: win
        anchors { top: true; left: true; right: true }
        margins.top: 8
        exclusiveZone: 0
        color: "transparent"
        implicitHeight: root.panelWindowMode ? (screen ? screen.height : 1080) : 180
        mask: root.panelWindowMode ? null : pillMask
        WlrLayershell.keyboardFocus: root.panelOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        Region { id: pillMask; item: hoverMaskRect }

        // Stable mask area for hover state (avoids mask/hover flicker during animation)
        Item {
            id: hoverMaskRect
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            width: root.hoverExpanded ? 560 : (root.mediaPlaying ? (root.batteryCharging ? 270 : 256) : (root.batteryCharging ? 176 : 150))
            height: root.hoverExpanded ? 180 : 44
            visible: false
        }

        MouseArea {
            anchors.fill: parent
            enabled: root.panelOpen
            onClicked: root.closePanels()
        }

        Rectangle {
            id: pill
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            radius: root.panelOpen ? 22 : height / 2
            color: "#18181d"
            border.color: root.mediaPlaying ? root.accentColor : (root.panelOpen ? "#5f5f66" : "#3a3a42")
            border.width: root.mediaPlaying ? 2 : 1
            clip: true

            implicitHeight: root.settingsOpen ? 420 : (root.wallpaperPickerOpen ? (pickerCol.implicitHeight + 28) : (root.launcherOpen ? (launcherCol.implicitHeight + 28) : (root.polkitOpen ? 190 : (root.keybindsOpen ? 430 : (root.powerOpen ? 120 : (root.hoverExpanded ? Math.max(52, expandedCol.implicitHeight + 24) : 36))))))
            implicitWidth: root.settingsOpen ? 760 : (root.wallpaperPickerOpen ? 680 : (root.launcherOpen ? 520 : (root.polkitOpen ? 420 : (root.keybindsOpen ? 560 : (root.powerOpen ? 420 : (root.hoverExpanded ? (root.mediaActive ? 430 : 340) : (root.mediaPlaying ? (root.batteryCharging ? 250 : 236) : (root.batteryCharging ? 156 : 132))))))))

            Behavior on implicitWidth { NumberAnimation { duration: 220; easing.type: Easing.InOutQuad } }
            Behavior on implicitHeight { NumberAnimation { duration: 220; easing.type: Easing.InOutQuad } }
            Behavior on radius { NumberAnimation { duration: 180; easing.type: Easing.InOutQuad } }

            HoverHandler {
                id: hoverHandler
                enabled: !root.panelOpen
                onHoveredChanged: {
                    if (hovered) hoverDelay.restart()
                    else { hoverDelay.stop(); root.hoverExpanded = false }
                }
            }
            Timer {
                id: hoverDelay
                interval: 220
                repeat: false
                onTriggered: if (hoverHandler.hovered && !root.panelOpen) { root.hoverExpanded = true; root.refreshWifi() }
            }

            // Status row
            Item {
                id: statusRow
                anchors.centerIn: parent
                visible: !root.panelOpen
                opacity: statusShown ? 1 : 0
                property bool statusShown: !root.panelOpen
                implicitWidth: statusLayout.implicitWidth
                implicitHeight: statusLayout.implicitHeight
                Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                onVisibleChanged: {
                    if (visible) statusShowTimer.restart()
                    else { statusShown = false; statusShowTimer.stop() }
                }
                Timer { id: statusShowTimer; interval: 150; repeat: false; onTriggered: statusRow.statusShown = true }

                RowLayout {
                    id: statusLayout
                    anchors.centerIn: parent
                    spacing: 8

                    // Compact media indicator (when playing, not hovered)
                    Row {
                        id: compactMediaRow
                        property bool shown: false
                        visible: opacity > 0.01
                        opacity: (shown && root.mediaPlaying && !root.hoverExpanded && !root.panelOpen) ? 1 : 0
                        spacing: 6
                        Layout.alignment: Qt.AlignVCenter
                        Behavior on opacity { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }
                        function updateShown() { if (root.mediaPlaying && !root.hoverExpanded && !root.panelOpen) compactShowTimer.restart(); else { shown = false; compactShowTimer.stop() } }
                        Component.onCompleted: updateShown()
                        Connections { target: root; function onHoverExpandedChanged() { compactMediaRow.updateShown() } function onMediaPlayingChanged() { compactMediaRow.updateShown() } function onPanelOpenChanged() { compactMediaRow.updateShown() } }
                        Timer { id: compactShowTimer; interval: 140; repeat: false; onTriggered: compactMediaRow.shown = true }

                        Item {
                            width: 18
                            height: 14
                            Row {
                                anchors.bottom: parent.bottom
                                anchors.horizontalCenter: parent.horizontalCenter
                                spacing: 2
                                height: 14
                                Repeater {
                                    model: [0, 1, 2, 3]
                                    delegate: Rectangle {
                                        required property int modelData
                                        width: 3
                                        radius: 1.5
                                        color: root.accentColor
                                        anchors.bottom: parent.bottom
                                        height: 4
                                        SequentialAnimation on height {
                                            loops: Animation.Infinite
                                            running: root.mediaPlaying && !root.hoverExpanded && !root.panelOpen
                                            NumberAnimation { to: 14; duration: 260 + modelData * 70; easing.type: Easing.InOutQuad }
                                            NumberAnimation { to: 4; duration: 220 + modelData * 60; easing.type: Easing.InOutQuad }
                                        }
                                    }
                                }
                            }
                        }

                        Item {
                            id: mediaTitleBox
                            width: 90
                            height: mediaTitleText.implicitHeight
                            clip: true
                            property real overflow: Math.max(0, mediaTitleText.implicitWidth - width)
                            Text {
                                id: mediaTitleText
                                text: root.mediaTitle !== "" ? root.mediaTitle : "Playing"
                                color: "#dce7dc"
                                font.pixelSize: 11
                                font.family: "JetBrainsMono Nerd Font"
                                x: 0
                            }
                            SequentialAnimation {
                                running: mediaTitleBox.overflow > 0 && root.mediaPlaying && !root.hoverExpanded && !root.panelOpen
                                loops: Animation.Infinite
                                PropertyAction { target: mediaTitleText; property: "x"; value: 0 }
                                PauseAnimation { duration: 1200 }
                                NumberAnimation { target: mediaTitleText; property: "x"; to: -mediaTitleBox.overflow; duration: Math.max(1200, mediaTitleBox.overflow * 35); easing.type: Easing.Linear }
                                PauseAnimation { duration: 900 }
                                NumberAnimation { target: mediaTitleText; property: "x"; to: 0; duration: 350; easing.type: Easing.OutCubic }
                            }
                        }
                    }

                    // Expanded content (single layout, conditional sections)
                    Column {
                        id: expandedCol
                        spacing: 10
                        Layout.alignment: Qt.AlignVCenter
                        visible: root.hoverExpanded && !root.panelOpen

                        // Status rings row
                        Row {
                            spacing: 16
                            anchors.horizontalCenter: parent.horizontalCenter

                            // Battery
                            Row {
                                id: detailsRow
                                property bool shown: false
                                property int batteryPercent: parseInt(root.batteryText) || 0
                                property string batteryColor: root.batteryCharging ? "#7CFF8A" : (batteryPercent >= 60 ? "#7CFF8A" : (batteryPercent >= 25 ? "#FFD866" : "#FF6B81"))
                                visible: opacity > 0.01
                                opacity: (shown && root.hoverExpanded && !root.panelOpen && root.hasBattery) ? 1 : 0
                                spacing: 6
                                Behavior on opacity { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }
                                function updateShown() { if (root.hoverExpanded && !root.panelOpen && root.hasBattery) batteryShowTimer.restart(); else { shown = false; batteryShowTimer.stop() } }
                                Component.onCompleted: updateShown()
                                Connections { target: root; function onHoverExpandedChanged() { detailsRow.updateShown() } function onPanelOpenChanged() { detailsRow.updateShown() } function onHasBatteryChanged() { detailsRow.updateShown() } }
                                Timer { id: batteryShowTimer; interval: 150; repeat: false; onTriggered: detailsRow.shown = true }

                                Item {
                                    width: 30; height: 30
                                    Canvas {
                                        id: batteryRing
                                        anchors.fill: parent
                                        antialiasing: true
                                        onPaint: {
                                            var ctx = getContext("2d"); ctx.reset();
                                            var cx = width / 2, cy = height / 2, r = 12, lw = 2.5;
                                            ctx.lineWidth = lw; ctx.lineCap = "round";
                                            ctx.strokeStyle = "#33333a"; ctx.beginPath(); ctx.arc(cx, cy, r, 0, Math.PI * 2, false); ctx.stroke();
                                            var pct = Math.max(0, Math.min(100, detailsRow.batteryPercent)) / 100;
                                            var start = -Math.PI / 2; var end = start + (Math.PI * 2 * pct);
                                            ctx.strokeStyle = detailsRow.batteryColor; ctx.beginPath(); ctx.arc(cx, cy, r, start, end, false); ctx.stroke();
                                        }
                                        Component.onCompleted: requestPaint()
                                    }
                                    Connections { target: detailsRow; function onBatteryPercentChanged() { batteryRing.requestPaint() } function onBatteryColorChanged() { batteryRing.requestPaint() } }
                                    Text { anchors.centerIn: parent; text: detailsRow.batteryPercent; color: "#f0f0f2"; font.pixelSize: 8; font.family: "JetBrainsMono Nerd Font"; font.bold: true }
                                }
                                Text { text: "BAT"; color: "#9a9aa2"; font.pixelSize: 10; font.family: "JetBrainsMono Nerd Font"; anchors.verticalCenter: parent.verticalCenter }
                            }

                            // Volume
                            Row {
                                id: volumeRow
                                property bool shown: false
                                property int volumePercent: parseInt(root.volumeText) || 0
                                property string volumeColor: root.volumeMuted ? "#8a8a90" : root.accentColor
                                visible: opacity > 0.01
                                opacity: (shown && root.hoverExpanded && !root.panelOpen) ? 1 : 0
                                spacing: 6
                                Behavior on opacity { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }
                                function updateShown() { if (root.hoverExpanded && !root.panelOpen) volumeShowTimer.restart(); else { shown = false; volumeShowTimer.stop() } }
                                Component.onCompleted: updateShown()
                                Connections { target: root; function onHoverExpandedChanged() { volumeRow.updateShown() } function onPanelOpenChanged() { volumeRow.updateShown() } }
                                Timer { id: volumeShowTimer; interval: 150; repeat: false; onTriggered: volumeRow.shown = true }

                                Item {
                                    width: 30; height: 30
                                    Canvas {
                                        id: volumeRing
                                        anchors.fill: parent
                                        antialiasing: true
                                        onPaint: {
                                            var ctx = getContext("2d"); ctx.reset();
                                            var cx = width / 2, cy = height / 2, r = 12, lw = 2.5;
                                            ctx.lineWidth = lw; ctx.lineCap = "round";
                                            ctx.strokeStyle = "#33333a"; ctx.beginPath(); ctx.arc(cx, cy, r, 0, Math.PI * 2, false); ctx.stroke();
                                            var pct = Math.max(0, Math.min(150, volumeRow.volumePercent)) / 150;
                                            var start = -Math.PI / 2; var end = start + (Math.PI * 2 * pct);
                                            ctx.strokeStyle = volumeRow.volumeColor; ctx.beginPath(); ctx.arc(cx, cy, r, start, end, false); ctx.stroke();
                                        }
                                        Component.onCompleted: requestPaint()
                                    }
                                    Connections { target: volumeRow; function onVolumePercentChanged() { volumeRing.requestPaint() } function onVolumeColorChanged() { volumeRing.requestPaint() } }
                                    Connections { target: root; function onVolumeTextChanged() { volumeRing.requestPaint() } function onVolumeMutedChanged() { volumeRing.requestPaint() } }
                                    Text { anchors.centerIn: parent; text: root.volumeIcon; color: "#f0f0f2"; font.pixelSize: 12; font.family: "JetBrainsMono Nerd Font" }
                                }
                            }

                            // Brightness
                            Row {
                                id: brightnessRow
                                property bool shown: false
                                property string brightnessColor: "#f9e2af"
                                visible: opacity > 0.01
                                opacity: (shown && root.hoverExpanded && !root.panelOpen && root.hasBrightness) ? 1 : 0
                                spacing: 6
                                Behavior on opacity { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }
                                function updateShown() { if (root.hoverExpanded && !root.panelOpen && root.hasBrightness) brightnessShowTimer.restart(); else { shown = false; brightnessShowTimer.stop() } }
                                Component.onCompleted: updateShown()
                                Connections { target: root; function onHoverExpandedChanged() { brightnessRow.updateShown() } function onPanelOpenChanged() { brightnessRow.updateShown() } function onHasBrightnessChanged() { brightnessRow.updateShown() } }
                                Timer { id: brightnessShowTimer; interval: 150; repeat: false; onTriggered: brightnessRow.shown = true }

                                Item {
                                    width: 30; height: 30
                                    Canvas {
                                        id: brightnessRing
                                        anchors.fill: parent
                                        antialiasing: true
                                        onPaint: {
                                            var ctx = getContext("2d"); ctx.reset();
                                            var cx = width / 2, cy = height / 2, r = 12, lw = 2.5;
                                            ctx.lineWidth = lw; ctx.lineCap = "round";
                                            ctx.strokeStyle = "#33333a"; ctx.beginPath(); ctx.arc(cx, cy, r, 0, Math.PI * 2, false); ctx.stroke();
                                            var pct = Math.max(0, Math.min(100, root.brightnessValue)) / 100;
                                            var start = -Math.PI / 2; var end = start + (Math.PI * 2 * pct);
                                            ctx.strokeStyle = brightnessRow.brightnessColor; ctx.beginPath(); ctx.arc(cx, cy, r, start, end, false); ctx.stroke();
                                        }
                                        Component.onCompleted: requestPaint()
                                    }
                                    Connections { target: root; function onBrightnessValueChanged() { brightnessRing.requestPaint() } }
                                    Text { anchors.centerIn: parent; text: "󰃠"; color: "#f0f0f2"; font.pixelSize: 12; font.family: "JetBrainsMono Nerd Font" }
                                }
                            }

                            // Wi-Fi
                            Row {
                                id: wifiRow
                                property bool shown: false
                                property bool connected: root.wifiEnabled && root.wifiSsid !== "Not connected" && root.wifiSsid !== "Wi-Fi off"
                                property string wifiIcon: !root.wifiEnabled ? "󰤭" : (connected ? "󰤨" : "󰤯")
                                property string wifiColor: connected ? "#a6e3a1" : "#8a8a90"
                                visible: opacity > 0.01
                                opacity: (shown && root.hoverExpanded && !root.panelOpen) ? 1 : 0
                                spacing: 6
                                Behavior on opacity { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }
                                function updateShown() { if (root.hoverExpanded && !root.panelOpen) wifiShowTimer.restart(); else { shown = false; wifiShowTimer.stop() } }
                                Component.onCompleted: updateShown()
                                Connections { target: root; function onHoverExpandedChanged() { wifiRow.updateShown() } function onPanelOpenChanged() { wifiRow.updateShown() } function onWifiEnabledChanged() { wifiRow.updateShown() } function onWifiSsidChanged() { wifiRow.updateShown() } }
                                Timer { id: wifiShowTimer; interval: 150; repeat: false; onTriggered: wifiRow.shown = true }

                                Item {
                                    width: 30; height: 30
                                    Canvas {
                                        id: wifiRing
                                        anchors.fill: parent
                                        antialiasing: true
                                        onPaint: {
                                            var ctx = getContext("2d"); ctx.reset();
                                            var cx = width / 2, cy = height / 2, r = 12, lw = 2.5;
                                            ctx.lineWidth = lw; ctx.lineCap = "round";
                                            ctx.strokeStyle = "#33333a"; ctx.beginPath(); ctx.arc(cx, cy, r, 0, Math.PI * 2, false); ctx.stroke();
                                            ctx.strokeStyle = wifiRow.wifiColor; ctx.beginPath(); ctx.arc(cx, cy, r, -Math.PI / 2, Math.PI * 1.5, false); ctx.stroke();
                                        }
                                        Component.onCompleted: requestPaint()
                                    }
                                    Connections { target: wifiRow; function onWifiColorChanged() { wifiRing.requestPaint() } }
                                    Text { anchors.centerIn: parent; text: wifiRow.wifiIcon; color: "#f0f0f2"; font.pixelSize: 12; font.family: "JetBrainsMono Nerd Font" }
                                }
                            }
                        }

                        // Media controls (when active)
                        Row {
                            id: mediaHoverRow
                            property bool shown: false
                            visible: opacity > 0.01
                            opacity: (shown && root.hoverExpanded && !root.panelOpen && root.mediaActive) ? 1 : 0
                            spacing: 10
                            Behavior on opacity { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }
                            function updateShown() { if (root.hoverExpanded && !root.panelOpen && root.mediaActive) mediaShowTimer.restart(); else { shown = false; mediaShowTimer.stop() } }
                            Component.onCompleted: updateShown()
                            Connections { target: root; function onHoverExpandedChanged() { mediaHoverRow.updateShown() } function onMediaActiveChanged() { mediaHoverRow.updateShown() } function onPanelOpenChanged() { mediaHoverRow.updateShown() } }
                            Timer { id: mediaShowTimer; interval: 150; repeat: false; onTriggered: mediaHoverRow.shown = true }

                            Rectangle {
                                width: 30; height: 30; radius: 8; color: "#2a2a30"; clip: true
                                Image {
                                    anchors.fill: parent
                                    source: root.activePlayer && root.activePlayer.trackArtUrl ? root.activePlayer.trackArtUrl : ""
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    visible: source !== ""
                                }
                                Text {
                                    anchors.centerIn: parent
                                    visible: !(root.activePlayer && root.activePlayer.trackArtUrl)
                                    text: "󰎈"; color: root.accentColor; font.pixelSize: 14; font.family: "JetBrainsMono Nerd Font"
                                }
                            }

                            Column {
                                width: 160
                                spacing: 2

                                Item {
                                    id: hoverTitleBox
                                    width: parent.width
                                    height: hoverTitleText.implicitHeight
                                    clip: true
                                    property real overflow: Math.max(0, hoverTitleText.implicitWidth - width)
                                    Text {
                                        id: hoverTitleText
                                        text: root.mediaTitle !== "" ? root.mediaTitle : "Playing"
                                        color: "#f5f5f7"
                                        font.pixelSize: 11
                                        font.family: "JetBrainsMono Nerd Font"
                                        x: 0
                                    }
                                    SequentialAnimation {
                                        running: hoverTitleBox.overflow > 0 && root.mediaActive && root.hoverExpanded && !root.panelOpen
                                        loops: Animation.Infinite
                                        PropertyAction { target: hoverTitleText; property: "x"; value: 0 }
                                        PauseAnimation { duration: 1200 }
                                        NumberAnimation { target: hoverTitleText; property: "x"; to: -hoverTitleBox.overflow; duration: Math.max(1200, hoverTitleBox.overflow * 35); easing.type: Easing.Linear }
                                        PauseAnimation { duration: 900 }
                                        NumberAnimation { target: hoverTitleText; property: "x"; to: 0; duration: 350; easing.type: Easing.OutCubic }
                                    }
                                }

                                Item {
                                    id: hoverArtistBox
                                    width: parent.width
                                    height: hoverArtistText.implicitHeight
                                    clip: true
                                    property real overflow: Math.max(0, hoverArtistText.implicitWidth - width)
                                    Text {
                                        id: hoverArtistText
                                        text: root.mediaArtist !== "" ? root.mediaArtist : "Unknown artist"
                                        color: "#9a9aa2"
                                        font.pixelSize: 10
                                        font.family: "JetBrainsMono Nerd Font"
                                        x: 0
                                    }
                                    SequentialAnimation {
                                        running: hoverArtistBox.overflow > 0 && root.mediaActive && root.hoverExpanded && !root.panelOpen
                                        loops: Animation.Infinite
                                        PropertyAction { target: hoverArtistText; property: "x"; value: 0 }
                                        PauseAnimation { duration: 1200 }
                                        NumberAnimation { target: hoverArtistText; property: "x"; to: -hoverArtistBox.overflow; duration: Math.max(1200, hoverArtistBox.overflow * 35); easing.type: Easing.Linear }
                                        PauseAnimation { duration: 900 }
                                        NumberAnimation { target: hoverArtistText; property: "x"; to: 0; duration: 350; easing.type: Easing.OutCubic }
                                    }
                                }
                            }

                            Row {
                                spacing: 10
                                anchors.verticalCenter: parent.verticalCenter
                                Text { text: "󰒮"; color: prevMa.containsMouse ? "#ffffff" : "#d6d6db"; font.pixelSize: 14; font.family: "JetBrainsMono Nerd Font"; MouseArea { id: prevMa; anchors.fill: parent; hoverEnabled: true; onClicked: if (root.activePlayer && root.activePlayer.canGoPrevious) root.activePlayer.previous() } }
                                Text { text: root.mediaPlaying ? "󰏤" : "󰐊"; color: playMa.containsMouse ? "#ffffff" : "#d6d6db"; font.pixelSize: 15; font.family: "JetBrainsMono Nerd Font"; MouseArea { id: playMa; anchors.fill: parent; hoverEnabled: true; onClicked: if (root.activePlayer && root.activePlayer.canTogglePlaying) root.activePlayer.togglePlaying() } }
                                Text { text: "󰒭"; color: nextMa.containsMouse ? "#ffffff" : "#d6d6db"; font.pixelSize: 14; font.family: "JetBrainsMono Nerd Font"; MouseArea { id: nextMa; anchors.fill: parent; hoverEnabled: true; onClicked: if (root.activePlayer && root.activePlayer.canGoNext) root.activePlayer.next() } }
                            }
                        }
                    }

                    Text {
                        id: chargingBolt
                        property bool shown: false
                        visible: opacity > 0.01
                        opacity: (shown && !root.hoverExpanded && root.hasBattery && root.batteryCharging) ? 1 : 0
                        text: ""
                        color: "#7CFF8A"
                        font.pixelSize: 13
                        font.family: "JetBrainsMono Nerd Font"
                        Layout.alignment: Qt.AlignVCenter
                        Behavior on opacity { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }
                        function updateShown() { if (!root.hoverExpanded && root.hasBattery && root.batteryCharging) boltShowTimer.restart(); else { shown = false; boltShowTimer.stop() } }
                        Component.onCompleted: updateShown()
                        Connections { target: root; function onHoverExpandedChanged() { chargingBolt.updateShown() } function onBatteryChargingChanged() { chargingBolt.updateShown() } function onHasBatteryChanged() { chargingBolt.updateShown() } }
                        Timer { id: boltShowTimer; interval: 140; repeat: false; onTriggered: chargingBolt.shown = true }
                    }

                    Text {
                        id: clockLabel
                        property bool shown: true
                        visible: opacity > 0.01
                        opacity: (!root.hoverExpanded && shown) ? 1 : 0
                        text: root.clockText
                        color: "#f5f5f7"
                        font.pixelSize: 13
                        font.family: "JetBrainsMono Nerd Font"
                        font.bold: true
                        Layout.alignment: Qt.AlignVCenter
                        Behavior on opacity { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }
                        function updateShown() { if (!root.hoverExpanded) clockShowTimer.restart(); else { shown = false; clockShowTimer.stop() } }
                        Component.onCompleted: updateShown()
                        Connections { target: root; function onHoverExpandedChanged() { clockLabel.updateShown() } }
                        Timer { id: clockShowTimer; interval: 140; repeat: false; onTriggered: clockLabel.shown = true }
                    }
                }
            }
            // Launcher
            ColumnLayout {
                id: launcherCol
                anchors.fill: parent
                anchors.margins: 14
                spacing: 10
                visible: root.launcherOpen
                opacity: launcherShown ? 1 : 0
                property bool launcherShown: false
                Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                onVisibleChanged: {
                    if (visible) launcherShowTimer.restart()
                    else { launcherShown = false; launcherShowTimer.stop() }
                }
                Timer { id: launcherShowTimer; interval: 150; repeat: false; onTriggered: launcherCol.launcherShown = true }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    Text { text: "󰍉"; color: "#a0a0a8"; font.pixelSize: 16; font.family: "JetBrainsMono Nerd Font" }

                    TextInput {
                        id: searchInput
                        Layout.fillWidth: true
                        text: root.searchText
                        color: "#f5f5f7"
                        selectionColor: "#558ab4f8"
                        selectedTextColor: "#ffffff"
                        font.pixelSize: 15
                        font.family: "JetBrainsMono Nerd Font"
                        focus: root.launcherOpen
                        onTextChanged: {
                            if (root.searchText !== text) {
                                root.searchText = text
                                root.selectedIndex = 0
                                root.refreshApps()
                            }
                        }
                        onVisibleChanged: {
                            if (visible) {
                                text = ""
                                forceActiveFocus()
                            }
                        }
                        Keys.onDownPressed: { if (root.appResults.length > 0) root.selectedIndex = Math.min(root.selectedIndex + 1, root.appResults.length - 1) }
                        Keys.onUpPressed: { if (root.selectedIndex > 0) root.selectedIndex = root.selectedIndex - 1 }
                        Keys.onReturnPressed: root.launchSelected()
                        Keys.onEnterPressed: root.launchSelected()
                        Keys.onEscapePressed: root.closeLauncher()
                    }

                    Text { text: root.clockText; color: "#8a8a90"; font.pixelSize: 12; font.family: "JetBrainsMono Nerd Font" }
                }

                Rectangle { Layout.fillWidth: true; height: 1; color: "#33333a" }

                Repeater {
                    model: root.appResults

                    Rectangle {
                        required property var modelData
                        required property int index
                        Layout.fillWidth: true
                        implicitHeight: 34
                        radius: 10
                        color: index === root.selectedIndex ? "#3a3a42" : "transparent"

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 10

                            Item {
                                Layout.preferredWidth: 18
                                Layout.preferredHeight: 18
                                Image {
                                    id: appIcon
                                    anchors.fill: parent
                                    source: {
                                        var icon = modelData.icon || ""
                                        if (icon === "") return ""
                                        if (icon.indexOf("/") === 0) return "file://" + icon
                                        return Quickshell.iconPath(icon, "")
                                    }
                                    sourceSize.width: 18
                                    sourceSize.height: 18
                                    fillMode: Image.PreserveAspectFit
                                    asynchronous: true
                                    visible: status === Image.Ready
                                }
                                Text {
                                    anchors.centerIn: parent
                                    visible: !appIcon.visible
                                    text: "󰣆"
                                    color: "#d6d6db"
                                    font.pixelSize: 14
                                    font.family: "JetBrainsMono Nerd Font"
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: modelData.name || ""
                                color: index === root.selectedIndex ? "#ffffff" : "#d6d6db"
                                font.pixelSize: 13
                                font.family: "JetBrainsMono Nerd Font"
                                elide: Text.ElideRight
                            }
                            Text {
                                text: modelData.genericName || ""
                                color: "#7a7a82"
                                font.pixelSize: 11
                                font.family: "JetBrainsMono Nerd Font"
                                elide: Text.ElideRight
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            onEntered: root.selectedIndex = index
                            onClicked: { root.selectedIndex = index; root.launchSelected() }
                        }
                    }
                }

                Text {
                    visible: root.launcherOpen && root.appResults.length === 0
                    text: "No apps found"
                    color: "#7a7a82"
                    font.pixelSize: 12
                    font.family: "JetBrainsMono Nerd Font"
                    Layout.alignment: Qt.AlignHCenter
                }
            }

            // Wallpaper picker
            ColumnLayout {
                id: pickerCol
                anchors.fill: parent
                anchors.margins: 14
                spacing: 10
                visible: root.wallpaperPickerOpen
                opacity: pickerShown ? 1 : 0
                property bool pickerShown: false
                focus: root.wallpaperPickerOpen
                Keys.onEscapePressed: root.closeWallpaperPicker()
                Keys.onLeftPressed: root.wallpaperIndex = Math.max(0, root.wallpaperIndex - 1)
                Keys.onRightPressed: root.wallpaperIndex = Math.min(root.wallpaperFiles.length - 1, root.wallpaperIndex + 1)
                Keys.onUpPressed: root.wallpaperIndex = Math.max(0, root.wallpaperIndex - 3)
                Keys.onDownPressed: root.wallpaperIndex = Math.min(root.wallpaperFiles.length - 1, root.wallpaperIndex + 3)
                Keys.onReturnPressed: { if (root.wallpaperFiles.length > 0) root.setWallpaper(root.wallpaperFiles[Math.max(0, Math.min(root.wallpaperIndex, root.wallpaperFiles.length - 1))]) }
                onVisibleChanged: {
                    if (visible) { forceActiveFocus(); pickerShowTimer.restart(); root.wallpaperIndex = Math.max(0, root.wallpaperFiles.indexOf(root.wallpaperPath)) }
                    else { pickerShown = false; pickerShowTimer.stop() }
                }
                Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                Timer { id: pickerShowTimer; interval: 150; repeat: false; onTriggered: pickerCol.pickerShown = true }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    Text { text: "󰸉"; color: "#a0a0a8"; font.pixelSize: 16; font.family: "JetBrainsMono Nerd Font" }
                    Text { Layout.fillWidth: true; text: "Wallpapers"; color: "#f5f5f7"; font.pixelSize: 14; font.family: "JetBrainsMono Nerd Font"; font.bold: true }
                    Text { text: root.wallpaperFiles.length + " images"; color: "#7a7a82"; font.pixelSize: 11; font.family: "JetBrainsMono Nerd Font" }
                    Text { text: root.clockText; color: "#8a8a90"; font.pixelSize: 12; font.family: "JetBrainsMono Nerd Font" }
                }

                Rectangle { Layout.fillWidth: true; height: 1; color: "#33333a" }

                GridView {
                    id: wallGrid
                    Layout.fillWidth: true
                    implicitHeight: Math.min(contentHeight, 320)
                    cellWidth: Math.floor(width / 3)
                    cellHeight: 150
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: root.wallpaperFiles
                    interactive: contentHeight > height
                    currentIndex: root.wallpaperIndex
                    highlightFollowsCurrentItem: true
                    onCurrentIndexChanged: positionViewAtIndex(currentIndex, GridView.Contain)

                    delegate: Item {
                        required property var modelData
                        required property int index
                        width: wallGrid.cellWidth
                        height: wallGrid.cellHeight

                        Rectangle {
                            id: wallCard
                            anchors.fill: parent
                            anchors.margins: 5
                            radius: 12
                            color: "#16161b"
                            border.color: (root.wallpaperIndex === index) ? root.accentColor : (root.wallpaperPath === modelData ? "#7fd88a" : (wallHover.containsMouse ? "#5a5a62" : "#33333a"))
                            border.width: (root.wallpaperIndex === index) ? 3 : (root.wallpaperPath === modelData ? 2 : 1)
                            clip: true

                            Image {
                                anchors.fill: parent
                                anchors.margins: 2
                                source: "file://" + modelData
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                cache: true
                                sourceSize.width: 320
                                sourceSize.height: 180
                            }

                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: 2
                                color: (root.wallpaperIndex === index) ? "#22a6e3a1" : "transparent"
                                border.width: 0
                            }

                            Rectangle {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                height: 28
                                color: "#A0101014"
                            }

                            Text {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                anchors.margins: 8
                                anchors.rightMargin: 28
                                text: (modelData + "").split("/").pop()
                                color: "#f0f0f2"
                                font.pixelSize: 10
                                font.family: "JetBrainsMono Nerd Font"
                                elide: Text.ElideMiddle
                            }

                            Rectangle {
                                visible: root.wallpaperPath === modelData
                                width: 18; height: 18; radius: 9
                                color: root.accentColor
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                anchors.margins: 8
                                Text { anchors.centerIn: parent; text: "󰄬"; color: "#111116"; font.pixelSize: 10; font.family: "JetBrainsMono Nerd Font"; font.bold: true }
                            }

                            MouseArea {
                                id: wallHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: root.wallpaperIndex = index
                                onClicked: root.setWallpaper(modelData)
                            }
                        }
                    }
                }

                Text {
                    visible: root.wallpaperPickerOpen && root.wallpaperFiles.length === 0
                    text: "No wallpapers yet — drop images into ~/Pictures/Wallpapers"
                    color: "#7a7a82"
                    font.pixelSize: 12
                    font.family: "JetBrainsMono Nerd Font"
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                }

                Text {
                    visible: root.wallpaperPickerOpen
                    text: "Esc to close"
                    color: "#66666e"
                    font.pixelSize: 10
                    font.family: "JetBrainsMono Nerd Font"
                    Layout.alignment: Qt.AlignHCenter
                }
            }

            // Power menu
            Column {
                id: powerCol
                anchors.fill: parent
                anchors.margins: 16
                spacing: 12
                visible: root.powerOpen
                opacity: powerShown ? 1 : 0
                property bool powerShown: false
                property int powerIndex: 0
                property var actions: [
                    { label: "Suspend", icon: "󰤄", cmd: "systemctl suspend" },
                    { label: "Reboot", icon: "󰜉", cmd: "systemctl reboot" },
                    { label: "Shutdown", icon: "⏻", cmd: "systemctl poweroff" },
                    { label: "Logout", icon: "󰍃", cmd: "hyprctl dispatch exit" }
                ]
                focus: root.powerOpen
                Keys.onEscapePressed: root.closePowerMenu()
                Keys.onLeftPressed: powerIndex = Math.max(0, powerIndex - 1)
                Keys.onRightPressed: powerIndex = Math.min(actions.length - 1, powerIndex + 1)
                Keys.onReturnPressed: { root.runCmd(actions[powerIndex].cmd); root.closePowerMenu() }
                onVisibleChanged: {
                    if (visible) { forceActiveFocus(); powerShowTimer.restart(); powerIndex = 0 }
                    else { powerShown = false; powerShowTimer.stop() }
                }
                Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                Timer { id: powerShowTimer; interval: 150; repeat: false; onTriggered: powerCol.powerShown = true }

                RowLayout {
                    width: parent.width
                    spacing: 8
                    Text { text: "⏻"; color: root.accentColor; font.pixelSize: 16; font.family: "JetBrainsMono Nerd Font" }
                    Text { text: "Power"; color: "#f5f5f7"; font.pixelSize: 16; font.family: "JetBrainsMono Nerd Font"; font.bold: true }
                    Item { Layout.fillWidth: true }
                    Text { text: "Esc to close"; color: "#66666e"; font.pixelSize: 10; font.family: "JetBrainsMono Nerd Font" }
                }

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 12
                    Repeater {
                        model: powerCol.actions
                        delegate: Rectangle {
                            required property var modelData
                            required property int index
                            width: 86
                            height: 62
                            radius: 14
                            color: powerCol.powerIndex === index ? "#2a2f2b" : (powerMa.containsMouse ? "#232327" : "#1a1a1f")
                            border.width: 1
                            border.color: powerCol.powerIndex === index ? root.accentColor : "#2f2f36"
                            Column {
                                anchors.centerIn: parent
                                spacing: 6
                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.icon; color: powerCol.powerIndex === index ? root.accentColor : "#e6e6ea"; font.pixelSize: 18; font.family: "JetBrainsMono Nerd Font" }
                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.label; color: "#d6d6db"; font.pixelSize: 11; font.family: "JetBrainsMono Nerd Font" }
                            }
                            MouseArea {
                                id: powerMa
                                anchors.fill: parent
                                hoverEnabled: true
                                onEntered: powerCol.powerIndex = index
                                onClicked: { root.runCmd(modelData.cmd); root.closePowerMenu() }
                            }
                        }
                    }
                }
            }

            // Keybinds
            ColumnLayout {
                id: keybindsCol
                anchors.fill: parent
                anchors.margins: 16
                spacing: 10
                visible: root.keybindsOpen
                opacity: keybindsShown ? 1 : 0
                property bool keybindsShown: false
                focus: root.keybindsOpen
                Keys.onEscapePressed: root.closeKeybinds()
                onVisibleChanged: {
                    if (visible) { forceActiveFocus(); keybindsShowTimer.restart() }
                    else { keybindsShown = false; keybindsShowTimer.stop() }
                }
                Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                Timer { id: keybindsShowTimer; interval: 150; repeat: false; onTriggered: keybindsCol.keybindsShown = true }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Text { text: "󰌌"; color: root.accentColor; font.pixelSize: 16; font.family: "JetBrainsMono Nerd Font" }
                    Text { text: "Keybinds"; color: "#f5f5f7"; font.pixelSize: 18; font.family: "JetBrainsMono Nerd Font"; font.bold: true }
                    Item { Layout.fillWidth: true }
                    Text { text: "Esc to close"; color: "#66666e"; font.pixelSize: 10; font.family: "JetBrainsMono Nerd Font" }
                }

                Rectangle { Layout.fillWidth: true; height: 1; color: "#33333a" }

                Flickable {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    contentHeight: kbList.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    Column {
                        id: kbList
                        width: parent.width
                        spacing: 6

                        Repeater {
                            model: [
                                { keys: "Super + Enter", desc: "Terminal (kitty)" },
                                { keys: "Super + Shift + Enter", desc: "Browser (default)" },
                                { keys: "Super + E", desc: "File manager" },
                                { keys: "Super (double tap)", desc: "Toggle launcher" },
                                { keys: "Super + Shift + W", desc: "Toggle wallpaper picker" },
                                { keys: "Super + Shift + S", desc: "Toggle settings" },
                                { keys: "Super + H", desc: "Toggle keybinds" },
                                { keys: "Super + W", desc: "Close window" },
                                { keys: "Super + F", desc: "Fullscreen" },
                                { keys: "Super + V", desc: "Toggle floating" },
                                { keys: "Super + J", desc: "Toggle split" },
                                { keys: "Super + Arrow Keys", desc: "Focus window" },
                                { keys: "Super + 1..0", desc: "Switch workspace" },
                                { keys: "Super + Shift + 1..0", desc: "Move window to workspace" },
                                { keys: "Super + Mouse Wheel", desc: "Workspace scroll" },
                                { keys: "Super + M", desc: "Exit / shutdown menu" },
                                { keys: "Power Button", desc: "Toggle power menu" }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                width: kbList.width
                                height: 30
                                radius: 8
                                color: "transparent"

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 6
                                    anchors.rightMargin: 6
                                    spacing: 10

                                    Rectangle {
                                        Layout.preferredWidth: 220
                                        Layout.preferredHeight: 24
                                        radius: 6
                                        color: "#202024"
                                        border.width: 1
                                        border.color: "#33333a"
                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.keys
                                            color: "#e8e8ec"
                                            font.pixelSize: 10
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.bold: true
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.desc
                                        color: "#b8b8bf"
                                        font.pixelSize: 11
                                        font.family: "JetBrainsMono Nerd Font"
                                        elide: Text.ElideRight
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Polkit auth prompt
            Column {
                id: polkitCol
                anchors.fill: parent
                anchors.margins: 16
                spacing: 10
                visible: root.polkitOpen
                opacity: polkitShown ? 1 : 0
                property bool polkitShown: false
                focus: root.polkitOpen
                Keys.onEscapePressed: root.closePolkit(true)
                onVisibleChanged: {
                    if (visible) { forceActiveFocus(); polkitShowTimer.restart(); polkitPassInput.forceActiveFocus() }
                    else { polkitShown = false; polkitShowTimer.stop() }
                }
                Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                Timer { id: polkitShowTimer; interval: 160; repeat: false; onTriggered: polkitCol.polkitShown = true }

                Row {
                    spacing: 8
                    Text { text: "󰌾"; color: "#f9e2af"; font.pixelSize: 16; font.family: "JetBrainsMono Nerd Font" }
                    Text { text: "Authentication required"; color: "#f5f5f7"; font.pixelSize: 13; font.family: "JetBrainsMono Nerd Font"; font.bold: true }
                }

                Text {
                    width: parent.width
                    text: root.polkitMessage
                    color: "#b8b8bf"
                    font.pixelSize: 11
                    font.family: "JetBrainsMono Nerd Font"
                    wrapMode: Text.WordWrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                }

                Rectangle {
                    width: parent.width
                    height: 38
                    radius: 10
                    color: "#1b1b20"
                    border.width: 1
                    border.color: polkitPassInput.activeFocus ? root.accentColor : "#2a2a31"

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 8

                        Text { text: "󰟵"; color: "#888892"; font.pixelSize: 13; font.family: "JetBrainsMono Nerd Font"; anchors.verticalCenter: parent.verticalCenter }

                        Item {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 30
                            height: polkitPassInput.implicitHeight

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.polkitPrompt
                                color: "#66666e"
                                font.pixelSize: 12
                                font.family: "JetBrainsMono Nerd Font"
                                visible: !polkitPassInput.text && !polkitPassInput.activeFocus
                            }

                            TextInput {
                                id: polkitPassInput
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width
                                color: "#f0f0f2"
                                selectionColor: "#44444c"
                                selectedTextColor: "#ffffff"
                                font.pixelSize: 12
                                font.family: "JetBrainsMono Nerd Font"
                                clip: true
                                echoMode: root.polkitResponseVisible ? TextInput.Normal : TextInput.Password
                                passwordCharacter: "•"
                                text: root.polkitPassword
                                onTextChanged: root.polkitPassword = text
                                onAccepted: root.submitPolkit()
                                Keys.onEscapePressed: root.closePolkit(true)
                            }
                        }
                    }
                }

                Text {
                    visible: root.polkitSupp !== ""
                    width: parent.width
                    text: root.polkitSupp
                    color: root.polkitSuppError ? "#f38ba8" : "#a6adc8"
                    font.pixelSize: 10
                    font.family: "JetBrainsMono Nerd Font"
                    wrapMode: Text.WordWrap
                }

                Row {
                    spacing: 8
                    anchors.right: parent.right

                    Rectangle {
                        width: cancelPolkitText.implicitWidth + 20
                        height: 30
                        radius: 8
                        color: cancelPolkitMa.containsMouse ? "#2a2a31" : "#1f1f24"
                        border.width: 1
                        border.color: "#33333a"
                        Text { id: cancelPolkitText; anchors.centerIn: parent; text: "Cancel"; color: "#d6d6db"; font.pixelSize: 11; font.family: "JetBrainsMono Nerd Font" }
                        MouseArea { id: cancelPolkitMa; anchors.fill: parent; hoverEnabled: true; onClicked: root.closePolkit(true) }
                    }

                    Rectangle {
                        width: authPolkitText.implicitWidth + 20
                        height: 30
                        radius: 8
                        color: authPolkitMa.containsMouse ? "#b7f5b0" : root.accentColor
                        Text { id: authPolkitText; anchors.centerIn: parent; text: "Authenticate"; color: "#111116"; font.pixelSize: 11; font.family: "JetBrainsMono Nerd Font"; font.bold: true }
                        MouseArea { id: authPolkitMa; anchors.fill: parent; hoverEnabled: true; onClicked: root.submitPolkit() }
                    }
                }
            }

            // Full settings
            RowLayout {
                id: settingsCol
                anchors.fill: parent
                anchors.margins: 16
                spacing: 14
                visible: root.settingsOpen
                opacity: settingsShown ? 1 : 0
                property bool settingsShown: false
                focus: root.settingsOpen && root.wifiPasswordSsid === ""
                Keys.onEscapePressed: {
                    if (root.settingsFocus === "content") root.settingsFocus = "sidebar"
                    else root.closeSettings()
                }
                Keys.onLeftPressed: {
                    if (root.settingsFocus === "sidebar") return
                    if (root.settingsSection === "defaults") { root.cycleDefault(-1); return }
                    root.settingsFocus = "sidebar"
                }
                Keys.onRightPressed: {
                    if (root.settingsFocus === "sidebar") { root.settingsFocus = "content"; return }
                    if (root.settingsSection === "defaults") { root.cycleDefault(1); return }
                }
                Keys.onTabPressed: {
                    if (root.settingsFocus === "sidebar") { root.settingsFocus = "content" }
                    else { root.settingsFocus = "sidebar" }
                }
                Keys.onUpPressed: {
                    if (root.settingsFocus === "sidebar") {
                        root.settingsSideIndex = Math.max(0, root.settingsSideIndex - 1)
                        root.settingsSection = root.settingsSections[root.settingsSideIndex]
                        root.refreshQuickSettings()
                        return
                    }
                    if (root.settingsSection === "network") root.settingsNetIndex = Math.max(0, root.settingsNetIndex - 1)
                    else if (root.settingsSection === "bluetooth") root.settingsBtIndex = Math.max(0, root.settingsBtIndex - 1)
                    else if (root.settingsSection === "defaults") root.defaultsIndex = Math.max(0, root.defaultsIndex - 1)
                }
                Keys.onDownPressed: {
                    if (root.settingsFocus === "sidebar") {
                        root.settingsSideIndex = Math.min(root.settingsSections.length - 1, root.settingsSideIndex + 1)
                        root.settingsSection = root.settingsSections[root.settingsSideIndex]
                        root.refreshQuickSettings()
                        return
                    }
                    if (root.settingsSection === "network") root.settingsNetIndex = Math.min(Math.max(0, root.wifiNetworks.length - 1), root.settingsNetIndex + 1)
                    else if (root.settingsSection === "bluetooth") root.settingsBtIndex = Math.min(Math.max(0, root.btDevices.length - 1), root.settingsBtIndex + 1)
                    else if (root.settingsSection === "defaults") root.defaultsIndex = Math.min(1, root.defaultsIndex + 1)
                }
                Keys.onReturnPressed: {
                    if (root.settingsFocus === "sidebar") { root.settingsFocus = "content"; return }
                    if (root.settingsSection === "network") {
                        if (root.wifiNetworks.length > 0) {
                            var n = root.wifiNetworks[Math.max(0, Math.min(root.settingsNetIndex, root.wifiNetworks.length - 1))]
                            if (n) {
                                if (n.active) { root.wifiPasswordSsid = ""; root.wifiPassword = "" }
                                else if (n.security === "" || n.security === "--") { root.runCmd("nmcli dev wifi connect '" + n.ssid.replace(/'/g, "") + "'"); wifiRefreshTimer.restart(); wifiRefreshTimer2.restart() }
                                else { root.runCmd("nmcli connection up id '" + n.ssid.replace(/'/g, "") + "' || nmcli dev wifi connect '" + n.ssid.replace(/'/g, "") + "'"); root.wifiPasswordSsid = n.ssid; root.wifiPassword = ""; wifiRefreshTimer.restart(); wifiRefreshTimer2.restart() }
                            }
                        }
                    } else if (root.settingsSection === "bluetooth") {
                        if (root.btDevices.length > 0) {
                            var d = root.btDevices[Math.max(0, Math.min(root.settingsBtIndex, root.btDevices.length - 1))]
                            if (d) root.runCmd("bluetoothctl connect " + d.mac)
                        }
                    } else if (root.settingsSection === "appearance") {
                        root.openWallpaperPicker()
                    } else if (root.settingsSection === "defaults") {
                        root.applyDefault()
                    }
                }
                Keys.onSpacePressed: {
                    if (root.settingsFocus === "sidebar") { root.settingsFocus = "content"; return }
                    if (root.settingsSection === "network") { root.wifiEnabled = !root.wifiEnabled; root.runCmd("nmcli radio wifi " + (root.wifiEnabled ? "on" : "off")); wifiRefreshTimer.restart() }
                    else if (root.settingsSection === "bluetooth") { root.btEnabled = !root.btEnabled; root.runCmd("bluetoothctl power " + (root.btEnabled ? "on" : "off")); btRefreshTimer.restart() }
                    else if (root.settingsSection === "defaults") { root.applyDefault() }
                }
                onVisibleChanged: {
                    if (visible) { forceActiveFocus(); settingsShowTimer.restart() }
                    else { settingsShown = false; settingsShowTimer.stop() }
                }
                Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                Timer { id: settingsShowTimer; interval: 160; repeat: false; onTriggered: settingsCol.settingsShown = true }

                // Sidebar
                ColumnLayout {
                    Layout.preferredWidth: 170
                    Layout.fillHeight: true
                    spacing: 8

                    Text { text: "Settings"; color: "#f5f5f7"; font.pixelSize: 20; font.family: "JetBrainsMono Nerd Font"; font.bold: true; Layout.leftMargin: 6; Layout.bottomMargin: 2 }
                    Text { text: "System & appearance"; color: "#8a8a92"; font.pixelSize: 10; font.family: "JetBrainsMono Nerd Font"; Layout.leftMargin: 6; Layout.bottomMargin: 10 }

                    Repeater {
                        model: [
                            { id: "network", icon: "󰤨", label: "Network" },
                            { id: "bluetooth", icon: "󰂯", label: "Bluetooth" },
                            { id: "appearance", icon: "󰏘", label: "Appearance" },
                            { id: "defaults", icon: "󰅴", label: "Default Apps" }
                        ]
                        Rectangle {
                            required property var modelData
                            required property int index
                            Layout.fillWidth: true
                            implicitHeight: 38
                            radius: 10
                            color: root.settingsSection === modelData.id ? (root.settingsFocus === "sidebar" ? "#2a3430" : "#24282a") : (sideArea.containsMouse ? "#202024" : "transparent")
                            border.width: root.settingsSection === modelData.id ? 1 : 0
                            border.color: (root.settingsSection === modelData.id && root.settingsFocus === "sidebar") ? root.accentColor : "#2f3a35"
                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; spacing: 10
                                Rectangle { width: 3; height: 16; radius: 2; color: root.settingsSection === modelData.id ? root.accentColor : "transparent" }
                                Text { text: modelData.icon; color: root.settingsSection === modelData.id ? root.accentColor : "#d6d6db"; font.pixelSize: 14; font.family: "JetBrainsMono Nerd Font" }
                                Text { text: modelData.label; color: root.settingsSection === modelData.id ? "#ffffff" : "#d6d6db"; font.pixelSize: 13; font.family: "JetBrainsMono Nerd Font" }
                            }
                            MouseArea { id: sideArea; anchors.fill: parent; hoverEnabled: true; onClicked: { root.settingsSection = modelData.id; root.settingsSideIndex = index; root.settingsFocus = "content"; root.refreshQuickSettings() } }
                        }
                    }

                    Item { Layout.fillHeight: true }
                    Text { text: root.settingsFocus === "content" ? "Esc back · Tab switch" : "Enter select · Esc close"; color: "#66666e"; font.pixelSize: 10; font.family: "JetBrainsMono Nerd Font"; Layout.leftMargin: 6 }
                }

                Rectangle { Layout.fillHeight: true; width: 1; color: "#33333a" }

                // Content
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 520
                    Layout.alignment: Qt.AlignTop
                    spacing: 14

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        Text { text: root.settingsSection.charAt(0).toUpperCase() + root.settingsSection.slice(1); color: "#f5f5f7"; font.pixelSize: 22; font.family: "JetBrainsMono Nerd Font"; font.bold: true }
                        Text {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 16
                            text: root.settingsSection === "network" ? "Manage Wi-Fi and connections"
                                  : root.settingsSection === "bluetooth" ? "Pair and manage devices"

                                  : root.settingsSection === "defaults" ? "Choose default applications"
                                  : "Wallpaper and theme"
                            color: "#8a8a92"
                            font.pixelSize: 11
                            font.family: "JetBrainsMono Nerd Font"
                            elide: Text.ElideRight
                        }
                    }

                    // Network
                    ColumnLayout {
                        visible: root.settingsSection === "network"
                        Layout.fillWidth: true
                        Layout.preferredHeight: visible ? implicitHeight : 0
                        spacing: 8
                        Rectangle {
                            Layout.fillWidth: true; implicitHeight: 42; radius: 10; color: netToggle.containsMouse ? "#26262c" : "transparent"
                            RowLayout { anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
                                Text { Layout.fillWidth: true; text: "Wi-Fi"; color: "#e6e6ea"; font.pixelSize: 13; font.family: "JetBrainsMono Nerd Font" }
                                Rectangle {
                                    width: 40; height: 22; radius: 11
                                    color: root.wifiEnabled ? root.accentColor : "#3a3a42"
                                    Rectangle { width: 16; height: 16; radius: 8; color: root.wifiEnabled ? "#111116" : "#d6d6db"; anchors.verticalCenter: parent.verticalCenter; x: root.wifiEnabled ? parent.width - width - 3 : 3; Behavior on x { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } } }
                                }
                            }
                            MouseArea { id: netToggle; anchors.fill: parent; hoverEnabled: true; onClicked: { root.wifiEnabled = !root.wifiEnabled; root.runCmd("nmcli radio wifi " + (root.wifiEnabled ? "on" : "off")); wifiRefreshTimer.restart() } }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            Text { Layout.fillWidth: true; text: "Current: " + root.wifiSsid; color: "#8a8a90"; font.pixelSize: 11; font.family: "JetBrainsMono Nerd Font"; elide: Text.ElideRight }
                            Rectangle {
                                visible: root.wifiSsid !== "Not connected" && root.wifiSsid !== "Wi-Fi off"
                                radius: 8; color: discArea.containsMouse ? "#4a4a52" : "#33333a"
                                implicitWidth: discTxt.implicitWidth + 14; implicitHeight: 24
                                Text { id: discTxt; anchors.centerIn: parent; text: "Disconnect"; color: "#d6d6db"; font.pixelSize: 10; font.family: "JetBrainsMono Nerd Font" }
                                MouseArea {
                                    id: discArea; anchors.fill: parent; hoverEnabled: true
                                    onClicked: {
                                        root.runCmd("nmcli -t -f DEVICE,TYPE dev status | awk -F: '$2==\"wifi\"{print $1; exit}' | xargs -r nmcli device disconnect")
                                        root.wifiSsid = "Not connected"
                                        root.wifiPasswordSsid = ""
                                        root.wifiPassword = ""
                                        wifiRefreshTimer.restart()
                                        wifiRefreshTimer2.restart()
                                    }
                                }
                            }
                        }

                        Rectangle {
                            visible: root.wifiPasswordSsid !== ""
                            Layout.fillWidth: true
                            implicitHeight: 38
                            radius: 10
                            color: "#232328"
                            border.color: "#4a4a52"
                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; spacing: 8
                                Text { text: root.wifiPasswordSsid; color: "#d6d6db"; font.pixelSize: 11; font.family: "JetBrainsMono Nerd Font"; elide: Text.ElideRight; Layout.preferredWidth: 120 }
                                TextInput {
                                    id: wifiPassInput
                                    Layout.fillWidth: true
                                    text: root.wifiPassword
                                    color: "#f5f5f7"
                                    font.pixelSize: 12
                                    font.family: "JetBrainsMono Nerd Font"
                                    echoMode: TextInput.Password
                                    focus: root.wifiPasswordSsid !== ""
                                    onTextChanged: root.wifiPassword = text
                                    Keys.onReturnPressed: {
                                        root.runCmd("nmcli dev wifi connect '" + root.wifiPasswordSsid.replace(/'/g, "") + "' password '" + root.wifiPassword.replace(/'/g, "") + "'")
                                        root.wifiPassword = ""; root.wifiPasswordSsid = ""; wifiRefreshTimer.restart(); wifiRefreshTimer2.restart()
                                    }
                                    Keys.onEscapePressed: { root.wifiPassword = ""; root.wifiPasswordSsid = ""; settingsCol.forceActiveFocus() }
                                }
                                Rectangle {
                                    radius: 8; color: "#3a3a42"; implicitWidth: 62; implicitHeight: 24
                                    Text { anchors.centerIn: parent; text: "Connect"; color: "#f5f5f7"; font.pixelSize: 10; font.family: "JetBrainsMono Nerd Font" }
                                    MouseArea { anchors.fill: parent; onClicked: { root.runCmd("nmcli dev wifi connect '" + root.wifiPasswordSsid.replace(/'/g, "") + "' password '" + root.wifiPassword.replace(/'/g, "") + "'"); root.wifiPassword = ""; root.wifiPasswordSsid = ""; wifiRefreshTimer.restart(); wifiRefreshTimer2.restart() } }
                                }
                            }
                        }

                        Rectangle { Layout.fillWidth: true; height: 1; color: "#33333a" }
                        ListView {
                            id: wifiList
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.preferredHeight: 180
                            clip: true
                            spacing: 4
                            boundsBehavior: Flickable.StopAtBounds
                            model: root.wifiNetworks
                            currentIndex: root.settingsNetIndex
                            highlightFollowsCurrentItem: true
                            onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)

                            delegate: Rectangle {
                                required property var modelData
                                required property int index
                                width: wifiList.width
                                implicitHeight: 36
                                radius: 8
                                color: modelData.active ? "#232a27" : (root.settingsNetIndex === index ? "#2a2a30" : (wnArea.containsMouse ? "#202024" : "transparent"))
                                border.width: (modelData.active || root.settingsNetIndex === index) ? 1 : 0
                                border.color: modelData.active ? "#2f3a35" : "#3a3a42"
                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; spacing: 8
                                    Rectangle { width: 3; height: 14; radius: 2; color: modelData.active ? root.accentColor : "transparent" }
                                    Text { Layout.fillWidth: true; text: modelData.ssid; color: modelData.active ? "#f0f0f2" : "#d6d6db"; font.pixelSize: 12; font.family: "JetBrainsMono Nerd Font"; elide: Text.ElideRight }
                                    Text { text: modelData.active ? "Connected" : (modelData.security !== "" && modelData.security !== "--" ? " " : "") + modelData.signal + "%"; color: modelData.active ? root.accentColor : "#8a8a90"; font.pixelSize: 11; font.family: "JetBrainsMono Nerd Font" }
                                }
                                MouseArea {
                                    id: wnArea; anchors.fill: parent; hoverEnabled: true
                                    onEntered: root.settingsNetIndex = index
                                    onClicked: {
                                        if (modelData.active) {
                                            root.wifiPasswordSsid = ""
                                            root.wifiPassword = ""
                                            return
                                        }
                                        if (modelData.security === "" || modelData.security === "--") {
                                            root.runCmd("nmcli dev wifi connect '" + modelData.ssid.replace(/'/g, "") + "'")
                                            root.wifiPasswordSsid = ""
                                            root.wifiPassword = ""
                                        } else {
                                            // try saved connection first; show password box for manual entry if needed
                                            root.runCmd("nmcli connection up id '" + modelData.ssid.replace(/'/g, "") + "' || nmcli dev wifi connect '" + modelData.ssid.replace(/'/g, "") + "'")
                                            root.wifiPasswordSsid = modelData.ssid
                                            root.wifiPassword = ""
                                        }
                                        wifiRefreshTimer.restart()
                                        wifiRefreshTimer2.restart()
                                    }
                                }
                            }
                        }
                        Text { visible: root.wifiNetworks.length === 0; text: root.wifiEnabled ? "No networks found" : "Wi-Fi is off"; color: "#7a7a82"; font.pixelSize: 12; font.family: "JetBrainsMono Nerd Font" }
                    }

                    // Bluetooth
                    ColumnLayout {
                        visible: root.settingsSection === "bluetooth"
                        Layout.fillWidth: true
                        Layout.preferredHeight: visible ? implicitHeight : 0
                        spacing: 8
                        Rectangle {
                            Layout.fillWidth: true; implicitHeight: 42; radius: 10; color: btToggle.containsMouse ? "#26262c" : "transparent"
                            RowLayout { anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
                                Text { Layout.fillWidth: true; text: "Bluetooth"; color: "#e6e6ea"; font.pixelSize: 13; font.family: "JetBrainsMono Nerd Font" }
                                Rectangle {
                                    width: 40; height: 22; radius: 11
                                    color: root.btEnabled ? root.accentColor : "#3a3a42"
                                    Rectangle { width: 16; height: 16; radius: 8; color: root.btEnabled ? "#111116" : "#d6d6db"; anchors.verticalCenter: parent.verticalCenter; x: root.btEnabled ? parent.width - width - 3 : 3; Behavior on x { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } } }
                                }
                            }
                            MouseArea { id: btToggle; anchors.fill: parent; hoverEnabled: true; onClicked: { root.btEnabled = !root.btEnabled; root.runCmd("bluetoothctl power " + (root.btEnabled ? "on" : "off")); btRefreshTimer.restart() } }
                        }
                        Rectangle { Layout.fillWidth: true; height: 1; color: "#33333a" }
                        ListView {
                            id: btList
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.preferredHeight: 180
                            clip: true
                            spacing: 4
                            boundsBehavior: Flickable.StopAtBounds
                            model: root.btDevices
                            currentIndex: root.settingsBtIndex
                            highlightFollowsCurrentItem: true
                            onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)

                            delegate: Rectangle {
                                required property var modelData
                                required property int index
                                width: btList.width
                                implicitHeight: 34
                                radius: 8
                                color: root.settingsBtIndex === index ? "#2a2a30" : (btDevArea.containsMouse ? "#2a2a32" : "transparent")
                                border.width: root.settingsBtIndex === index ? 1 : 0
                                border.color: "#3a3a42"
                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
                                    Text { Layout.fillWidth: true; text: modelData.name; color: "#d6d6db"; font.pixelSize: 12; font.family: "JetBrainsMono Nerd Font"; elide: Text.ElideRight }
                                    Text { text: "connect"; color: "#8a8a90"; font.pixelSize: 10; font.family: "JetBrainsMono Nerd Font" }
                                }
                                MouseArea {
                                    id: btDevArea; anchors.fill: parent; hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                    onEntered: root.settingsBtIndex = index
                                    onClicked: (mouse) => {
                                        if (mouse.button === Qt.RightButton) root.runCmd("bluetoothctl disconnect " + modelData.mac)
                                        else root.runCmd("bluetoothctl connect " + modelData.mac)
                                    }
                                }
                            }
                        }
                        Text { visible: root.btDevices.length > 0; text: "Left click connect · Right click disconnect"; color: "#66666e"; font.pixelSize: 10; font.family: "JetBrainsMono Nerd Font" }
                        Text { visible: root.btDevices.length === 0; text: root.btEnabled ? "No known devices" : "Bluetooth is off"; color: "#7a7a82"; font.pixelSize: 12; font.family: "JetBrainsMono Nerd Font" }
                    }

                    // Appearance
                    ColumnLayout {
                        visible: root.settingsSection === "appearance"
                        Layout.fillWidth: true
                        Layout.preferredHeight: visible ? implicitHeight : 0
                        spacing: 8
                        Rectangle {
                            Layout.fillWidth: true; implicitHeight: 38; radius: 10; color: appWall.containsMouse ? "#33333a" : "transparent"
                            RowLayout { anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
                                Text { Layout.fillWidth: true; text: "Wallpaper"; color: "#d6d6db"; font.pixelSize: 13; font.family: "JetBrainsMono Nerd Font" }
                                Text { text: root.wallpaperEnabled ? "On" : "Off"; color: root.wallpaperEnabled ? "#f5f5f7" : "#8a8a90"; font.pixelSize: 12; font.family: "JetBrainsMono Nerd Font" }
                            }
                            MouseArea { id: appWall; anchors.fill: parent; hoverEnabled: true; onClicked: root.wallpaperEnabled = !root.wallpaperEnabled }
                        }
                        Rectangle {
                            Layout.fillWidth: true; implicitHeight: 38; radius: 10; color: appPicker.containsMouse ? "#33333a" : "transparent"
                            RowLayout { anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
                                Text { Layout.fillWidth: true; text: "Open wallpaper picker"; color: "#d6d6db"; font.pixelSize: 13; font.family: "JetBrainsMono Nerd Font" }
                                Text { text: "Super+Shift+W"; color: "#7a7a82"; font.pixelSize: 11; font.family: "JetBrainsMono Nerd Font" }
                            }
                            MouseArea { id: appPicker; anchors.fill: parent; hoverEnabled: true; onClicked: { root.closeSettings(); root.openWallpaperPicker() } }
                        }
                        Rectangle {
                            Layout.fillWidth: true; implicitHeight: 38; radius: 10; color: "#00000000"
                            RowLayout { anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
                                Text { Layout.fillWidth: true; text: "Gaps / Blur / Animations"; color: "#d6d6db"; font.pixelSize: 13; font.family: "JetBrainsMono Nerd Font" }
                                Text { text: "Use Hyprland config"; color: "#7a7a82"; font.pixelSize: 11; font.family: "JetBrainsMono Nerd Font" }
                            }
                        }
                        Text { text: "Theme/colors can be expanded next (accent, dark/glass variants)."; color: "#7a7a82"; font.pixelSize: 11; font.family: "JetBrainsMono Nerd Font"; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                    }

                    // Default Apps
                    ColumnLayout {
                        visible: root.settingsSection === "defaults"
                        Layout.fillWidth: true
                        Layout.preferredHeight: visible ? implicitHeight : 0
                        spacing: 10

                        Repeater {
                            model: [
                                { label: "Browser", icon: "󰈹", value: root.selectedBrowser || root.defaultBrowser, applied: root.defaultBrowser },
                                { label: "File Manager", icon: "", value: root.selectedFileManager || root.defaultFileManager, applied: root.defaultFileManager }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                required property int index
                                Layout.fillWidth: true
                                implicitHeight: 52
                                radius: 10
                                color: (root.settingsFocus === "content" && root.defaultsIndex === index) ? "#232a27" : "#1a1a1f"
                                border.width: 1
                                border.color: (root.settingsFocus === "content" && root.defaultsIndex === index) ? root.accentColor : "#2f2f36"
                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; spacing: 10
                                    Text { text: modelData.icon; color: root.accentColor; font.pixelSize: 14; font.family: "JetBrainsMono Nerd Font" }
                                    Column {
                                        Layout.fillWidth: true
                                        spacing: 2
                                        Text { text: modelData.label; color: "#e6e6ea"; font.pixelSize: 13; font.family: "JetBrainsMono Nerd Font" }
                                        Text { text: "Applied: " + modelData.applied; color: "#7a7a82"; font.pixelSize: 9; font.family: "JetBrainsMono Nerd Font"; elide: Text.ElideRight; width: parent.width }
                                    }
                                    Text { text: "‹"; color: "#8a8a92"; font.pixelSize: 14; font.family: "JetBrainsMono Nerd Font" }
                                    Text { text: modelData.value; color: "#d6d6db"; font.pixelSize: 11; font.family: "JetBrainsMono Nerd Font"; elide: Text.ElideRight; Layout.preferredWidth: 180; horizontalAlignment: Text.AlignHCenter }
                                    Text { text: "›"; color: "#8a8a92"; font.pixelSize: 14; font.family: "JetBrainsMono Nerd Font" }
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onEntered: root.defaultsIndex = index
                                    onClicked: { root.defaultsIndex = index; root.settingsFocus = "content"; root.applyDefault() }
                                }
                            }
                        }

                        Text { text: "←/→ to choose · Enter/click to apply. Browser and File Manager use xdg defaults."; color: "#7a7a82"; font.pixelSize: 11; font.family: "JetBrainsMono Nerd Font"; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                    }

                    Item { Layout.fillHeight: true }
                }
            }
        }
    }



    PanelWindow {
        id: osdWin
        anchors { bottom: true; left: true; right: true }
        margins.bottom: 60
        exclusiveZone: 0
        color: "transparent"
        implicitHeight: 64
        visible: root.osdVisible
        mask: Region { item: osdPill }

        Rectangle {
            id: osdPill
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            width: 280
            height: 44
            radius: 22
            color: "#18181d"
            border.color: "#3a3a42"
            border.width: 1

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                spacing: 10

                Text { text: root.osdIcon; color: "#f0f0f2"; font.pixelSize: 16; font.family: "JetBrainsMono Nerd Font" }
                Text { text: root.osdLabel; color: "#d6d6db"; font.pixelSize: 12; font.family: "JetBrainsMono Nerd Font"; Layout.preferredWidth: 70 }
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 6
                    radius: 3
                    color: "#2a2a30"
                    Rectangle {
                        width: parent.width * Math.max(0, Math.min(1, root.osdValue / (root.osdLabel.indexOf("Volume") !== -1 ? 150 : 100)))
                        height: parent.height
                        radius: 3
                        color: root.accentColor
                        Behavior on width { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                    }
                }
                Text { text: root.osdValue + "%"; color: "#8a8a90"; font.pixelSize: 11; font.family: "JetBrainsMono Nerd Font"; Layout.preferredWidth: 34 }
            }
        }
    }


    // Wallpaper background (merged for RAM test)
    PanelWindow {
        id: wallpaperWin
        anchors { top: true; bottom: true; left: true; right: true }
        color: "#111116"
        WlrLayershell.layer: WlrLayer.Background
        WlrLayershell.exclusionMode: ExclusionMode.Ignore
        exclusiveZone: -1

        property bool showA: true
        property string wallA: root.wallpaperPath
        property string wallB: ""

        Connections {
            target: root
            function onWallpaperPathChanged() {
                if (root.wallpaperPath === "") return
                if (wallpaperWin.showA) { wallpaperWin.wallB = root.wallpaperPath; wallpaperWin.showA = false }
                else { wallpaperWin.wallA = root.wallpaperPath; wallpaperWin.showA = true }
            }
        }

        Image {
            anchors.fill: parent
            source: wallpaperWin.wallA !== "" ? "file://" + wallpaperWin.wallA : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
            sourceSize.width: 1920
            opacity: wallpaperWin.showA ? 1 : 0
            visible: opacity > 0.01
            Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        }

        Image {
            anchors.fill: parent
            source: wallpaperWin.wallB !== "" ? "file://" + wallpaperWin.wallB : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
            sourceSize.width: 1920
            opacity: wallpaperWin.showA ? 0 : 1
            visible: opacity > 0.01
            Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        }
    }

    // Notification popups (v1)
    PanelWindow {
        id: notifWin
        anchors { top: true; right: true }
        margins.top: 16
        margins.right: 16
        exclusiveZone: 0
        color: "transparent"
        implicitWidth: 340
        implicitHeight: Math.max(1, notifCol.implicitHeight)
        visible: root.notifications.length > 0
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.exclusionMode: ExclusionMode.Ignore
        mask: Region { item: notifCol }

        Column {
            id: notifCol
            width: 340
            spacing: 8

            Repeater {
                model: root.notifications
                delegate: Rectangle {
                    required property var modelData
                    width: 340
                    radius: 14
                    color: "#18181d"
                    border.color: "#2f2f36"
                    border.width: 1
                    implicitHeight: contentCol.implicitHeight + 22
                    clip: true

                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: 4
                        radius: 2
                        color: root.accentColor
                    }

                    Column {
                        id: contentCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.leftMargin: 16
                        anchors.rightMargin: 12
                        anchors.topMargin: 11
                        spacing: 5

                        Row {
                            width: parent.width
                            spacing: 6
                            Text { text: "󰂚"; color: root.accentColor; font.pixelSize: 11; font.family: "JetBrainsMono Nerd Font"; anchors.verticalCenter: parent.verticalCenter }
                            Text {
                                text: modelData.appName || "Notification"
                                color: "#9a9aa2"
                                font.pixelSize: 10
                                font.family: "JetBrainsMono Nerd Font"
                                elide: Text.ElideRight
                                width: parent.width - 20
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                        Text {
                            text: modelData.summary || ""
                            color: "#f5f5f7"
                            font.pixelSize: 12
                            font.family: "JetBrainsMono Nerd Font"
                            font.bold: true
                            wrapMode: Text.WordWrap
                            width: parent.width
                            visible: text !== ""
                        }
                        Text {
                            text: modelData.body || ""
                            color: "#cfcfd5"
                            font.pixelSize: 11
                            font.family: "JetBrainsMono Nerd Font"
                            wrapMode: Text.WordWrap
                            width: parent.width
                            visible: text !== ""
                        }
                    }
                }
            }
        }
    }
}
