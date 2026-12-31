import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Services.Notifications
import Quickshell.Services.Mpris
import Quickshell.Services.Polkit
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import Quickshell.Services.Pam
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects

ShellRoot {
    id: root

    readonly property string homeDir: String(Quickshell.env("HOME") || "")
    readonly property string configHome: String(Quickshell.env("XDG_CONFIG_HOME") || (homeDir + "/.config"))
    readonly property string cacheHome: homeDir + "/.cache"
    readonly property string sddmSyncScript: configHome + "/quickshell/update-background.sh"
    readonly property string toggleSudoScript: configHome + "/quickshell/toggle-sudo.sh"
    readonly property string themeSyncScript: configHome + "/quickshell/theme-sync.sh"
    readonly property string powerScript: configHome + "/quickshell/power-autoswitch.py"
    readonly property string batteryCareScript: configHome + "/quickshell/battery-care.py"
    readonly property string touchpadScript: configHome + "/quickshell/touchpad.py"
    readonly property string nightLightScript: configHome + "/quickshell/night-light.py"
    readonly property string runtimeDir: String(Quickshell.env("XDG_RUNTIME_DIR") || "/tmp")
    readonly property string caffeineStatePath: configHome + "/quickshell/caffeine.txt"

    ListModel {
        id: notifModel
        dynamicRoles: true
    }
    readonly property alias notificationModel: notifModel
    readonly property int notificationCount: notifModel.count

    function pushNotification(notification) {
        var now = Date.now()
        notifModel.insert(0, {
            appName: notification.appName || "Notification",
            summary: notification.summary || "",
            body: notification.body || "",
            ts: now,
            leaving: false
        })
        var active = 0
        for (var i = 0; i < notifModel.count; i++) {
            if (!notifModel.get(i).leaving) active++
        }
        var trimmed = false
        for (var j = notifModel.count - 1; j >= 0 && active > 3; j--) {
            if (!notifModel.get(j).leaving) {
                notifModel.setProperty(j, "leaving", true)
                active--
                trimmed = true
            }
        }
        if (trimmed) notifRemoveTimer.restart()
        root.scheduleNotifPrune()
    }

    NotificationServer {
        id: notifServer
        onNotification: function(notification) {
            notification.tracked = true
            root.pushNotification(notification)
        }
    }

    function scheduleNotifPrune() {
        var now = Date.now()
        var next = -1
        for (var i = 0; i < notifModel.count; i++) {
            var it = notifModel.get(i)
            if (it.leaving) continue
            var left = 5000 - (now - it.ts)
            if (left <= 0) { next = 0; break }
            if (next < 0 || left < next) next = left
        }
        if (next < 0) {
            notifPruneTimer.stop()
            return
        }
        notifPruneTimer.interval = Math.max(20, Math.ceil(next))
        notifPruneTimer.restart()
    }

    function pruneNotifications() {
        var now = Date.now()
        var hasLeaving = false
        for (var i = 0; i < notifModel.count; i++) {
            var it = notifModel.get(i)
            if (!it.leaving && (now - it.ts) >= 5000) {
                notifModel.setProperty(i, "leaving", true)
                hasLeaving = true
            }
        }
        if (hasLeaving) notifRemoveTimer.restart()
        root.scheduleNotifPrune()
    }

    function removeLeavingNotifications() {
        for (var i = notifModel.count - 1; i >= 0; i--) {
            if (notifModel.get(i).leaving) notifModel.remove(i)
        }
        root.scheduleNotifPrune()
    }

    Timer { id: notifPruneTimer; repeat: false; onTriggered: root.pruneNotifications() }
    Timer { id: notifRemoveTimer; interval: 230; repeat: false; onTriggered: root.removeLeavingNotifications() }

    Timer {
        id: fxTicker
        interval: 33
        repeat: true
        running: root.fxActive
        triggeredOnStart: true
        onRunningChanged: if (running) root.fxLastTime = -1
        onTriggered: root.tickFx()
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
    property bool islandHidden: false
    property bool deckOpen: false
    property bool deckMounted: false
    property bool panelOpen: launcherOpen || wallpaperPickerOpen || settingsOpen || polkitOpen || keybindsOpen || powerOpen
    property bool panelWindowMode: false
    property bool hoverExpanded: false
    property bool expanded: panelOpen
    onPanelOpenChanged: {
        if (panelOpen) {
            panelWindowCloseTimer.stop()
            panelWindowMode = true
            osdVisible = false
            osdHideTimer.stop()
        } else {
            panelWindowCloseTimer.restart()
        }
    }

    property string clockText: Qt.formatDateTime(new Date(), "HH:mm")
    property string volumeText: "--%"
    property string volumeIcon: "󰕾"
    property bool volumeMuted: false
    property string batteryText: ""
    property string batteryIcon: "󰁹"
    property bool hasBattery: false
    property bool batteryCharging: false
    property bool lowBatteryWarned: false
    property bool criticalBatteryWarned: false
    property bool batteryTransitionGuard: false
    property bool batteryDischarging: false

    property string searchText: ""
    property int selectedIndex: 0

    // Reactive to DesktopEntries.applications.values (ObjectModel updates as entries load),
    // so opening the launcher never snapshots an empty/unpopulated model.
    readonly property var allApps: {
        var list = DesktopEntries.applications ? DesktopEntries.applications.values : []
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
        return apps
    }
    readonly property var appResults: {
        var q = searchText.toLowerCase().trim()
        if (q === "") return allApps
        var out = []
        for (var i = 0; i < allApps.length; i++) {
            var a = allApps[i]
            if (a.nameLower.indexOf(q) !== -1 || a.genericLower.indexOf(q) !== -1) out.push(a)
        }
        return out
    }
    onAppResultsChanged: if (selectedIndex >= appResults.length) selectedIndex = Math.max(0, appResults.length - 1)

    property string wallpaperDir: homeDir + "/Pictures/Wallpapers"
    property string wallpaperPath: ""
    property var wallpaperFiles: []
    property int wallpaperIndex: 0
    property bool wallpaperDownloadMode: false
    property bool passwordlessSudo: false
    property string wallhavenQuery: ""
    property var wallhavenResults: []
    property int wallhavenIndex: 0
    property bool wallhavenLoading: false
    property string wallhavenStatus: ""
    property bool wallhavenApplyAfter: false
    property string settingsSection: "network" // network, bluetooth, appearance, defaults, system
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
    property int accentIndex: 0
    property var accentOptions: [
        { label: "Green", value: "#a6e3a1" },
        { label: "Mauve", value: "#cba6f7" },
        { label: "Pink", value: "#f5c2e7" },
        { label: "Blue", value: "#89b4fa" },
        { label: "Red", value: "#f38ba8" },
        { label: "Yellow", value: "#f9e2af" },
        { label: "Orange", value: "#fab387" },
        { label: "Teal", value: "#94e0e4" },
        { label: "Lavender", value: "#b4befe" }
    ]
    property string customAccent: accentOptions[0].value
    property var settingsSections: ["network", "bluetooth", "appearance", "defaults", "system"]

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
    property bool nightLightScheduled: false
    property bool nightLightActive: false
    property string nightLightStart: "21:00"
    property string nightLightEnd: "07:00"

    // Power / battery / touchpad / thermal / lock state (polled from helper JSON).
    property string powerProfile: "balanced"
    property bool powerOverride: false
    property bool powerAc: true
    property real powerWatts: 0
    property int powerCapacity: 0
    property bool powerCharging: false
    readonly property string powerProfileLabel: powerProfile === "power-saver" ? "Power Saver" : (powerProfile === "performance" ? "Performance" : "Balanced")
    readonly property string powerProfileLetter: powerProfile === "power-saver" ? "S" : (powerProfile === "performance" ? "P" : "B")
    property int batteryLimit: 100
    property int batteryApplied: 0
    property real batteryHealth: 0
    property int batteryCycles: 0
    property int batteryDesignCapacity: 0
    property bool touchpadEnabled: true
    property bool touchpadTap: true
    property bool touchpadNatural: true
    property bool touchpadAutoDisable: false
    property bool touchpadEffective: true
    property bool touchpadMousePresent: false
    property string touchpadDevice: ""
    property real cpuTempC: 0
    property int fanRpm: 0
    property string cpuTempPath: ""
    property string fanPath: ""
    property int thermalHighTicks: 0
    property bool thermalWarned: false

    // Idle / lid / session lock.
    property bool idleDimmed: false
    property bool idleDpmsOff: false
    property bool sessionLocked: false
    property bool lockPamActive: false
    property string lockPassword: ""
    property string lockError: ""
    property bool lidClosed: false
    property bool lidInitialized: false
    property bool caffeineActive: false
    property bool caffeineRestoring: true
    readonly property string caffeineIcon: "󰅶"
    readonly property string sudoIcon: "󰒘"
    readonly property int compactBadgeGap: 5
    readonly property int idleDimTimeout: powerAc ? 150 : 60
    readonly property int idleDpmsTimeout: powerAc ? 300 : 120
    readonly property int idleLockTimeout: powerAc ? 600 : 180
    readonly property int idleSuspendTimeout: powerAc ? 1800 : 300

    property int settingsSystemIndex: 0
    readonly property var batteryLimitOptions: [60, 80, 100]
    readonly property var systemCardCount: 9

    property int volumeValue: 50
    property bool volumeMutedState: false

    property bool wallpaperEnabled: true

    property bool osdVisible: false
    property string osdLabel: ""
    property string osdIcon: ""
    property int osdValue: 0
    property bool osdToastMode: false
    readonly property bool osdMode: osdVisible && !panelOpen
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
    readonly property real mediaLength: activePlayer && activePlayer.length > 0 ? activePlayer.length : 0
    readonly property real mediaPosition: activePlayer && activePlayer.position > 0 ? Math.min(activePlayer.position, mediaLength > 0 ? mediaLength : activePlayer.position) : 0
    readonly property real mediaProgress: mediaLength > 0 ? Math.max(0, Math.min(1, mediaPosition / mediaLength)) : 0
    function mediaTime(sec) {
        var total = Math.max(0, Math.floor(Number(sec) || 0))
        var m = Math.floor(total / 60)
        var s = total % 60
        return m + ":" + (s < 10 ? "0" : "") + s
    }
    function seekMediaTo(fraction) {
        if (!activePlayer || mediaLength <= 0 || !activePlayer.canSeek) return
        var f = Math.max(0, Math.min(1, fraction))
        activePlayer.position = f * mediaLength
    }
    onFxActiveChanged: {
        if (fxActive) marqueeEpoch = fxTime
        else fxLastTime = -1
    }
    onMediaTitleChanged: {
        titlePulse++
        marqueeEpoch = fxTime
    }
    onMediaArtistChanged: artistPulse++
    function tickFx() {
        var now = Date.now()
        if (root.fxLastTime < 0) root.fxLastTime = now
        var dt = Math.max(0, Math.min(100, now - root.fxLastTime))
        root.fxLastTime = now
        root.fxTime += dt
        if (root.hoverExpanded && root.mediaPlaying && !root.panelOpen) {
            root.vinylAngle = (root.vinylAngle + dt * 0.018) % 360
        }
    }
    function ringProgress(index) {
        var span = index >= 4 ? 0.52 : 0.55
        return Math.max(0, Math.min(1, (root.expandReveal - index * 0.12) / span))
    }
    function eqHeight(index) {
        var base = root.eqBases[index] || 4
        if (!root.mediaPlaying) return base
        var peak = root.eqPeaks[index] || base
        var period = root.eqPeriods[index] || 1000
        var phase = ((root.fxTime / period) + index * 0.19) % 1
        var wave = 0.5 - 0.5 * Math.cos(phase * Math.PI * 2)
        return base + (peak - base) * wave
    }
    function marqueeX(overflow) {
        if (overflow <= 0) return 0
        var scroll = Math.max(1200, overflow * 35)
        var cycle = 1200 + scroll + 900 + 350
        var t = Math.max(0, root.fxTime - root.marqueeEpoch) % cycle
        if (t < 1200) return 0
        t -= 1200
        if (t < scroll) return -overflow * (t / scroll)
        t -= scroll
        if (t < 900) return -overflow
        t -= 900
        var p = Math.min(1, t / 350)
        return -overflow * Math.pow(1 - p, 3)
    }

    readonly property int accentCustomIndex: accentOptions.length
    readonly property bool customAccentActive: accentIndex === accentCustomIndex
    readonly property string accentColor: customAccentActive ? customAccent : accentValue(accentIndex)

    // Shared surface tokens (ported from the Orbit SDDM theme). Every island
    // panel reads these so an accent change repaints the whole shell.
    readonly property string cBorderHex: "#2e2e39"
    readonly property string cTextInactiveHex: "#8a8a90"
    readonly property color cAccent: accentColor
    readonly property color cSurface: "#e614141a"
    readonly property color cSurfaceRaised: "#f51c1c25"
    readonly property color cSurfaceInset: "#d90e0e13"
    readonly property color cHover: "#2a2a34"
    readonly property color cBorder: cBorderHex
    readonly property color cBorderStrong: "#444450"
    readonly property color cText: "#f2f2f6"
    readonly property color cTextDim: "#b9b9c5"
    readonly property color cTextMuted: "#8d8d99"
    readonly property color cTextFaint: "#666672"
    readonly property color cTextInactive: cTextInactiveHex
    readonly property color cOnAccent: "#16161c"
    readonly property color cOnAccentLabel: "#15151b"
    readonly property color cInk: "#14141a"
    readonly property color cWell: "#050508"
    readonly property color cToggleKnob: "#111116"
    readonly property color cToggleKnobSystem: "#111114"
    readonly property color cWallpaperBase: "#111116"
    readonly property color cDanger: "#f38ba8"
    readonly property color cWarn: "#f9e2af"
    readonly property color cSuccess: "#a6e3a1"
    readonly property color cDangerSoft: Qt.rgba(cDanger.r, cDanger.g, cDanger.b, 0.15)
    readonly property color cDangerFaint: Qt.rgba(cDanger.r, cDanger.g, cDanger.b, 0.10)
    readonly property color cDangerHover: Qt.rgba(cDanger.r, cDanger.g, cDanger.b, 0.20)
    readonly property color cDangerLine: Qt.rgba(cDanger.r, cDanger.g, cDanger.b, 0.40)
    readonly property color cDangerBright: Qt.rgba(cDanger.r, cDanger.g, cDanger.b, 0.95)
    readonly property color cDangerInk: "#241016"
    readonly property color cDangerInkHover: "#2a1018"
    readonly property color cScrimClear: "#0008080c"
    readonly property color cScrimFade: "#d908080c"
    readonly property color cScrimOverlay: "#b808080c"
    readonly property color cScrimStrong: "#d9101016"
    readonly property color cAccentSoft: Qt.rgba(cAccent.r, cAccent.g, cAccent.b, 0.15)
    readonly property color cAccentLine: Qt.rgba(cAccent.r, cAccent.g, cAccent.b, 0.42)
    readonly property color cAccentGlow: Qt.rgba(cAccent.r, cAccent.g, cAccent.b, 0.24)

    // Shared geometry tokens: pill, mask and panels derive from these.
    readonly property int panelMargin: 14
    readonly property int panelMarginWide: 16
    readonly property int pillRadiusExpanded: 24
    readonly property int pillOsdWidth: 300
    readonly property int pillOsdHeight: 40
    readonly property int pillCompactIdleWidth: 116
    readonly property int pillCompactIdleChargingWidth: 140
    readonly property int pillCompactPlayingWidth: 272
    readonly property int pillCompactPlayingChargingWidth: 288
    readonly property int pillCompactIdleHeight: 26
    readonly property int pillCompactPlayingHeight: 26
    // Shared notch geometry: flush to the top edge, reserve the tallest compact
    // height in Hyprland so the work area never shifts with island state.
    readonly property int notchGap: 0
    readonly property int notchReservedHeight: pillCompactPlayingHeight
    readonly property int pillExpandedIdleWidth: 340
    readonly property int pillExpandedMediaWidth: 520
    readonly property int pillExpandedMinHeight: 52
    readonly property int pillExpandedVerticalPadding: 24
    readonly property int pillLauncherWidth: 520
    readonly property int pillWallpaperWidth: 680
    readonly property int pillSettingsWidth: 760
    readonly property int settingsListRowHeight: 38
    readonly property int settingsListRowSpacing: 4
    readonly property int settingsListMaxRows: 5
    readonly property int pillPolkitWidth: 420
    readonly property int pillKeybindsWidth: 560
    readonly property int launcherVisibleRows: 7
    readonly property int launcherRowHeight: 40
    readonly property int launcherRowSpacing: 3
    readonly property int launcherListMaxHeight: launcherVisibleRows * launcherRowHeight + (launcherVisibleRows - 1) * launcherRowSpacing
    readonly property int wallpaperGridColumns: 3
    readonly property int wallpaperGridRows: 2
    readonly property int wallpaperGridCellHeight: 150
    readonly property int wallpaperGridMaxHeight: wallpaperGridRows * wallpaperGridCellHeight
    readonly property int keybindsVisibleRows: 9
    readonly property int keybindsRowHeight: 32
    readonly property int keybindsRowSpacing: 5
    readonly property int keybindsHeaderHeight: 28
    readonly property int keybindsPanelSpacing: 10
    readonly property int keybindsListHeight: keybindsVisibleRows * keybindsRowHeight + (keybindsVisibleRows - 1) * keybindsRowSpacing
    readonly property int pillKeybindsHeight: 2 * panelMarginWide + keybindsHeaderHeight + 2 * keybindsPanelSpacing + 1 + keybindsListHeight
    readonly property int powerActionCount: 4
    readonly property int powerActionWidth: 90
    readonly property int powerActionHeight: 70
    readonly property int powerActionSpacing: 12
    readonly property int powerPanelSpacing: 12
    readonly property int pillPowerWidth: 2 * panelMarginWide + powerActionCount * powerActionWidth + (powerActionCount - 1) * powerActionSpacing

    // Morph + animation tokens. Expanded height is laid out from these, never
    // from the animated pill height, so content geometry stays stable mid-morph.
    readonly property int morphDuration: 300
    readonly property int morphEase: Easing.OutQuint
    readonly property int morphFadeDuration: 180
    readonly property int expandedContentTop: (pillExpandedVerticalPadding / 2) - 5
    readonly property int compactStatusTop: 1
    readonly property int compactStatusHeight: 18
    readonly property int ringSize: 30
    readonly property int mediaGap: 10
    readonly property int mediaCardWidth: 480
    readonly property int mediaCardHeight: 144
    readonly property int pillExpandedIdleHeight: ringSize + pillExpandedVerticalPadding
    readonly property int pillExpandedMediaHeight: ringSize + mediaGap + mediaCardHeight + pillExpandedVerticalPadding
    property real expandReveal: (hoverExpanded && !panelOpen && !osdMode) ? 1 : 0
    Behavior on expandReveal { NumberAnimation { duration: root.morphDuration; easing.type: root.morphEase } }

    property real fxTime: 0
    property real fxLastTime: -1
    property bool fxActive: mediaPlaying && !panelOpen && !osdMode && !islandHidden && !deckOpen
    property real vinylAngle: 0
    property real marqueeEpoch: 0
    property int osdPulse: 0
    property int titlePulse: 0
    property int artistPulse: 0
    readonly property var eqBases: [4, 5, 4, 5, 4]
    readonly property var eqPeaks: [10, 7, 16, 13, 10]
    readonly property var eqPeriods: [760, 880, 1000, 1120, 1240]

    onAccentIndexChanged: applyAccent()
    onCustomAccentChanged: if (accentIndex === accentCustomIndex) applyAccent()

    PolkitAgent {
        id: polkitAgent
        onIsActiveChanged: {
            if (isActive) root.openPolkit()
            else root.closePolkit(false)
        }
        onFlowChanged: root.syncPolkitFlow()
    }

    Connections {
        target: polkitAgent.flow
        ignoreUnknownSignals: true
        function onIsResponseRequiredChanged() { root.syncPolkitFlow() }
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
        deckOpen = false
        searchText = ""
        selectedIndex = 0
        root.polkitOpen = true
        root.polkitPassword = ""
        root.polkitSupp = ""
        root.polkitSuppError = false
        syncPolkitFlow()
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

    function closePanels() {
        launcherOpen = false
        wallpaperPickerOpen = false
        settingsOpen = false
        keybindsOpen = false
        powerOpen = false
        deckOpen = false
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
        deckOpen = false
        searchText = ""
        selectedIndex = 0
        launcherOpen = true
        Qt.callLater(function() { if (launcherLoader.item) launcherLoader.item.focusPanel() })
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

    function toggleIsland() {
        islandHidden = !islandHidden
        if (islandHidden) {
            hoverExpanded = false
            closePanels()
        }
    }

    function openDeck() {
        closePanels()
        hoverExpanded = false
        osdVisible = false
        osdHideTimer.stop()
        deckMounted = true
        deckOpen = true
        refreshStatusNow()
    }
    function closeDeck() { deckOpen = false }
    function toggleDeck() {
        if (deckOpen) closeDeck()
        else openDeck()
    }
    function finishDeckClose() {
        if (!deckOpen) deckMounted = false
    }

    function openWallpaperPicker() {
        launcherOpen = false
        settingsOpen = false
        keybindsOpen = false
        powerOpen = false
        deckOpen = false
        searchText = ""
        wallpaperPickerOpen = true
        wallpaperIndex = Math.max(0, wallpaperFiles.indexOf(wallpaperPath))
        loadSavedWallpaper.running = true
        refreshWallpapers()
    }
    function closeWallpaperPicker() { wallpaperPickerOpen = false; wallpaperDownloadMode = false; wallhavenQuery = ""; wallhavenResults = []; wallhavenStatus = ""; wallhavenApplyAfter = false }
    function refreshWallpapers() {
        loadWallpapers.running = false
        loadWallpapers.running = true
    }
    function toggleWallpaperPicker() {
        if (wallpaperPickerOpen) closeWallpaperPicker()
        else openWallpaperPicker()
    }
    function openWallpaperDownload() {
        wallpaperDownloadMode = true
        wallhavenQuery = ""
        wallhavenResults = []
        wallhavenIndex = 0
        wallhavenStatus = "Type and press Enter to search Wallhaven"
    }
    function closeWallpaperDownload() {
        wallpaperDownloadMode = false
        wallhavenStatus = ""
    }
    function searchWallhaven() {
        var q = (wallhavenQuery || "").trim()
        if (q === "") { wallhavenStatus = "Enter a search term"; return }
        wallhavenLoading = true
        wallhavenStatus = "Searching..."
        wallhavenResults = []
        wallhavenIndex = 0
        wallhavenSearchCmd.running = false
        wallhavenSearchCmd.command = ["sh", "-c", "curl -fsSL --get 'https://wallhaven.cc/api/v1/search' --data-urlencode " + shellQuote("q=" + q) + " --data-urlencode 'purity=110' --data-urlencode 'sorting=relevance' --data-urlencode 'atleast=1920x1080' --data-urlencode 'ratios=16x9' --data-urlencode 'page=1' | python3 -c \"import sys,json; d=json.load(sys.stdin); [print((x.get('thumbs',{}).get('small','') or '')+'|'+(x.get('path','') or '')+'|'+(x.get('id','') or '')) for x in d.get('data',[])]\""]
        wallhavenSearchCmd.running = true
    }
    function downloadWallhaven(item, applyAfter) {
        if (!item) return
        var parts = String(item).split("|")
        var full = parts[1] || ""
        var id = parts[2] || ("wallhaven-" + Date.now())
        if (full === "") return
        var ext = full.split(".").pop() || "jpg"
        var out = wallpaperDir + "/wallhaven-" + id + "." + ext
        wallhavenApplyAfter = !!applyAfter
        wallhavenDownloadCmd.downloadedPath = ""
        wallhavenLoading = true
        wallhavenStatus = applyAfter ? "Downloading and setting..." : "Downloading..."
        wallhavenDownloadCmd.running = false
        wallhavenDownloadCmd.command = ["sh", "-c", "mkdir -p " + shellQuote(wallpaperDir) + " && curl -fsSL --retry 2 -o " + shellQuote(out) + " " + shellQuote(full) + " && printf '%s\\n' " + shellQuote(out) + " || { rm -f -- " + shellQuote(out) + "; exit 1; }"]
        wallhavenDownloadCmd.running = true
    }

    function deleteWallpaper(path) {
        if (!path) return
        wallpaperDeleteCmd.running = false
        wallpaperDeleteCmd.command = ["sh", "-c", "rm -f -- " + shellQuote(path)]
        wallpaperDeleteCmd.running = true
    }

    function openSettings() {
        launcherOpen = false
        wallpaperPickerOpen = false
        keybindsOpen = false
        powerOpen = false
        deckOpen = false
        searchText = ""
        wifiPasswordSsid = ""
        wifiPassword = ""
        settingsOpen = true
        settingsFocus = "sidebar"
        settingsSideIndex = Math.max(0, settingsSections.indexOf(settingsSection))
        settingsSystemIndex = 0
        refreshQuickSettings()
        refreshStatusNow()
        if (!batteryStatusProc.running) batteryStatusProc.running = true
    }
    function closeSettings() { settingsOpen = false; wifiPasswordSsid = ""; wifiPassword = "" }

    function openKeybinds() {
        launcherOpen = false
        wallpaperPickerOpen = false
        settingsOpen = false
        powerOpen = false
        deckOpen = false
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
        deckOpen = false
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

    function saveWallpaperPath(path) {
        saveWallpaper.command = ["sh", "-c",
            "mkdir -p " + shellQuote(configHome + "/quickshell") + " && " +
            "printf '%s' " + shellQuote(path) + " > " + shellQuote(configHome + "/quickshell/wallpaper.txt") + " && " +
            "{ [ -f " + shellQuote(sddmSyncScript) + " ] && (sh " + shellQuote(sddmSyncScript) + " >/dev/null 2>&1 &) ; } || true"]
        saveWallpaper.running = true
    }
    function setWallpaper(path) {
        wallpaperPath = path
        saveWallpaperPath(path)
        closeWallpaperPicker()
    }
    // Re-anchor selection after any list refresh and heal a deleted/missing active wallpaper.
    function syncWallpaperSelection(list) {
        var files = list || wallpaperFiles
        var idx = files.indexOf(wallpaperPath)
        if (idx >= 0) {
            if (wallpaperIndex < 0 || wallpaperIndex >= files.length) wallpaperIndex = idx
            return
        }
        wallpaperIndex = Math.max(0, Math.min(wallpaperIndex, files.length - 1))
        if (wallpaperPath === "") return
        if (files.length > 0) {
            var p = files[wallpaperIndex]
            wallpaperPath = p
            saveWallpaperPath(p)
        } else {
            wallpaperPath = ""
            saveWallpaperPath("")
        }
    }

    function shellQuote(s) {
        return "'" + String(s).replace(/'/g, "'\\''") + "'"
    }

    function runCmd(cmd) {
        settingsCmd.running = false
        settingsCmd.command = ["sh", "-c", cmd]
        settingsCmd.running = true
    }

    function accentValue(idx) {
        var i = Math.max(0, Math.min(accentOptions.length - 1, idx))
        return accentOptions[i].value
    }

    function applyAccent() {
        var custom = accentIndex === accentOptions.length
        var color = custom ? customAccent : accentOptions[Math.max(0, Math.min(accentOptions.length - 1, accentIndex))].value
        var saved = custom ? customAccent : String(accentIndex)
        saveAccent.running = false
        saveAccent.command = ["sh", "-c", "sh " + shellQuote(themeSyncScript) + " " + shellQuote(color) + " " + shellQuote(saved)]
        saveAccent.running = true
    }

    function refreshWifi() { wifiStatusProc.running = true; wifiListProc.running = true }
    function parseNmcliTerse(line) {
        var out = []
        var cur = ""
        for (var i = 0; i < line.length; i++) {
            var ch = line.charAt(i)
            if (ch === "\\" && i + 1 < line.length) {
                cur += line.charAt(i + 1)
                i++
            } else if (ch === ":") {
                out.push(cur)
                cur = ""
            } else {
                cur += ch
            }
        }
        out.push(cur)
        return out
    }
    function wifiActivateNetwork(n) {
        if (!n) return
        if (n.active) {
            wifiPasswordSsid = ""
            wifiPassword = ""
            return
        }
        if (n.security === "" || n.security === "--") {
            wifiPasswordSsid = ""
            wifiPassword = ""
            runCmd("nmcli dev wifi connect " + shellQuote(n.ssid))
            wifiRefreshTimer.restart()
            wifiRefreshTimer2.restart()
        } else if (n.saved) {
            wifiPasswordSsid = ""
            wifiPassword = ""
            runCmd("nmcli connection up id " + shellQuote(n.ssid))
            wifiRefreshTimer.restart()
            wifiRefreshTimer2.restart()
        } else {
            wifiPasswordSsid = n.ssid
            wifiPassword = ""
        }
    }
    function wifiSubmitPassword() {
        var ssid = wifiPasswordSsid
        var pass = wifiPassword
        if (ssid === "") return
        wifiPassword = ""
        wifiPasswordSsid = ""
        var cmd = "nmcli dev wifi connect " + shellQuote(ssid)
        if (pass !== "") cmd += " password " + shellQuote(pass)
        runCmd(cmd)
        wifiRefreshTimer.restart()
        wifiRefreshTimer2.restart()
    }
    function toggleWifi() {
        wifiEnabled = !wifiEnabled
        wifiPasswordSsid = ""
        wifiPassword = ""
        runCmd("nmcli radio wifi " + (wifiEnabled ? "on" : "off"))
        wifiRefreshTimer.restart()
        wifiRefreshTimer2.restart()
    }
    function wifiDisconnect() {
        wifiPasswordSsid = ""
        wifiPassword = ""
        wifiSsid = "Not connected"
        runCmd("nmcli -t -f DEVICE,TYPE dev status | awk -F: '$2==\"wifi\"{print $1; exit}' | xargs -r nmcli device disconnect")
        wifiRefreshTimer.restart()
        wifiRefreshTimer2.restart()
    }
    function refreshBt() { btStatusProc.running = true; btListProc.running = true }
    function refreshBrightness() { brightnessFile.reload(); root.syncBrightness() }
    function refreshSound() { root.syncAudioSink() }
    function refreshWifiStatus() { wifiStatusProc.running = true }
    function refreshDefaults() { defaultAppsProc.running = true }
    function refreshPasswordlessSudo() { passwordlessSudoProc.running = false; passwordlessSudoProc.command = ["sh", "-c", "sudo -n -l 2>/dev/null | grep -q NOPASSWD && echo on || echo off"]; passwordlessSudoProc.running = true }
    function togglePasswordlessSudo() {
        root.pushNotification({ appName: "Orbit", summary: passwordlessSudo ? "Passwordless sudo: disabling…" : "Passwordless sudo: enabling…", body: "Please wait…" })
        root.runCmd("bash " + shellQuote(toggleSudoScript))
        passwordlessSudoRefreshTimer.restart()
        passwordlessSudoRefreshTimer2.restart()
        passwordlessSudoRefreshTimer3.restart()
    }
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
    function refreshQuickSettings() { refreshWifi(); refreshBt(); refreshBrightness(); refreshSound(); refreshDefaults(); refreshPasswordlessSudo() }

    function volumeIconFor(pct, muted) {
        if (muted || pct <= 0) return "󰖁"
        if (pct < 35) return "󰕿"
        if (pct < 70) return "󰖀"
        return "󰕾"
    }
    function writeSinkVolume(pct, unmute) {
        var sink = Pipewire.defaultAudioSink
        if (!Pipewire.ready || !sink || !sink.ready || !sink.audio) return
        if (unmute && sink.audio.muted) sink.audio.muted = false
        sink.audio.volume = Math.max(0, Math.min(1.5, pct / 100))
    }
    function writeSinkMuted(muted) {
        var sink = Pipewire.defaultAudioSink
        if (!Pipewire.ready || !sink || !sink.ready || !sink.audio) return
        sink.audio.muted = muted
    }
    function syncAudioSink() {
        var sink = Pipewire.defaultAudioSink
        if (!Pipewire.ready || !sink || !sink.ready || !sink.audio) return
        var vol = Number(sink.audio.volume)
        if (!isFinite(vol) || vol < 0) return
        var pct = Math.round(vol * 100)
        var muted = !!sink.audio.muted
        var changed = root.lastVolumePercent !== -1 && (pct !== root.lastVolumePercent || muted !== root.volumeMuted)
        root.volumeMuted = muted
        root.volumeText = pct + "%"
        root.volumeIcon = root.volumeIconFor(pct, muted)
        root.lastVolumePercent = pct
        if (changed) root.showOsd(root.volumeIcon, muted ? "Muted" : "Volume", pct)
    }
    function syncBrightness() {
        var raw = parseInt(brightnessFile.text().trim(), 10)
        var max = parseInt(maxBrightnessFile.text().trim(), 10)
        if (!isFinite(raw) || !isFinite(max) || max <= 0) {
            root.hasBrightness = false
            return
        }
        var n = Math.max(0, Math.min(100, Math.round(raw * 100 / max)))
        var changed = root.lastBrightnessValue !== -1 && n !== root.lastBrightnessValue
        root.brightnessValue = n
        root.hasBrightness = true
        if (changed) root.showOsd("󰃠", "Brightness", n)
        root.lastBrightnessValue = n
    }
    function syncBattery() {
        var dev = UPower.displayDevice
        if (!dev || !dev.ready || !dev.isPresent) {
            root.hasBattery = false
            return
        }
        root.hasBattery = true
        var raw = Number(dev.percentage)
        if (!isFinite(raw) || raw <= 0) return
        var pct = Math.round(raw * 100)
        var charging = dev.state === UPowerDeviceState.Charging || dev.state === UPowerDeviceState.FullyCharged
        var discharging = dev.state === UPowerDeviceState.Discharging
        if (root.batteryCharging !== charging) {
            root.batteryTransitionGuard = true
            batteryTransitionTimer.restart()
        }
        root.batteryCharging = charging
        root.batteryDischarging = discharging
        root.batteryText = pct + "%"
        if (charging) root.batteryIcon = ""
        else if (pct >= 90) root.batteryIcon = "󰁹"
        else if (pct >= 70) root.batteryIcon = "󰂁"
        else if (pct >= 50) root.batteryIcon = "󰁿"
        else if (pct >= 30) root.batteryIcon = "󰁽"
        else if (pct >= 10) root.batteryIcon = "󰁻"
        else root.batteryIcon = "󰂎"

        if (charging) {
            root.lowBatteryWarned = false
            root.criticalBatteryWarned = false
        } else if (discharging && pct > 0 && !root.batteryTransitionGuard) {
            if (pct > 20) root.lowBatteryWarned = false
            if (pct > 10) root.criticalBatteryWarned = false
            if (pct <= 10 && !root.criticalBatteryWarned) {
                root.criticalBatteryWarned = true
                root.lowBatteryWarned = true
                root.pushNotification({ appName: "Battery", summary: "Critical battery", body: "Battery at " + pct + "%. Plug in now." })
            } else if (pct <= 20 && !root.lowBatteryWarned) {
                root.lowBatteryWarned = true
                root.pushNotification({ appName: "Battery", summary: "Low battery", body: "Battery at " + pct + "%." })
            }
        }
    }

    function bumpVolume(dir) {
        var cur = parseInt(root.volumeText) || 0
        var next = dir === "5%+" ? Math.min(150, cur + 5) : Math.max(0, cur - 5)
        root.volumeMuted = false
        root.volumeText = next + "%"
        root.volumeIcon = root.volumeIconFor(next, false)
        root.lastVolumePercent = next
        showOsd(root.volumeIcon, "Volume", next)
        writeSinkVolume(next, true)
    }
    function toggleMute() {
        root.volumeMuted = !root.volumeMuted
        var pct = parseInt(root.volumeText) || 0
        root.lastVolumePercent = pct
        root.volumeIcon = root.volumeIconFor(pct, root.volumeMuted)
        showOsd(root.volumeIcon, root.volumeMuted ? "Muted" : "Volume", pct)
        writeSinkMuted(root.volumeMuted)
    }
    function bumpBrightness(dir) {
        var next = dir === "5%+" ? Math.min(100, root.brightnessValue + 5) : Math.max(1, root.brightnessValue - 5)
        root.brightnessValue = next
        root.lastBrightnessValue = next
        showOsd("󰃠", "Brightness", next)
        runCmd("brightnessctl set " + next + "%")
    }

    function showOsd(icon, label, value) {
        if (root.panelOpen || root.deckOpen) return
        osdToastMode = false
        osdIcon = icon
        osdLabel = label
        osdValue = Math.max(0, Math.min(150, value))
        osdVisible = true
        root.osdPulse++
        osdHideTimer.restart()
    }

    function showOsdToast(icon, text) {
        if (root.panelOpen || root.deckOpen) return
        osdToastMode = true
        osdIcon = icon
        osdLabel = text
        osdValue = 0
        osdVisible = true
        root.osdPulse++
        osdHideTimer.restart()
    }

    function parseJson(text) {
        try {
            var v = JSON.parse(String(text || "").trim())
            return v && typeof v === "object" ? v : null
        } catch (e) {
            return null
        }
    }

    function applyPowerStatus(d) {
        if (!d) return
        if (typeof d.profile === "string" && d.profile !== "") root.powerProfile = d.profile
        root.powerOverride = d.override !== null && d.override !== undefined && d.override !== ""
        if (typeof d.ac === "boolean") root.powerAc = d.ac
        if (isFinite(Number(d.watts))) root.powerWatts = Math.max(0, Number(d.watts))
        if (isFinite(Number(d.capacity))) root.powerCapacity = Number(d.capacity)
        if (typeof d.charging === "boolean") root.powerCharging = d.charging
    }

    function applyBatteryStatus(d) {
        if (!d) return
        if (isFinite(Number(d.limit))) root.batteryLimit = Number(d.limit)
        if (isFinite(Number(d.applied))) root.batteryApplied = Number(d.applied)
        if (isFinite(Number(d.health))) root.batteryHealth = Number(d.health)
        if (isFinite(Number(d.cycles))) root.batteryCycles = Number(d.cycles)
        if (isFinite(Number(d.capacity))) root.batteryDesignCapacity = Number(d.capacity)
    }

    function applyTouchpadStatus(d) {
        if (!d) return
        if (typeof d.enabled === "boolean") root.touchpadEnabled = d.enabled
        if (typeof d.tap_to_click === "boolean") root.touchpadTap = d.tap_to_click
        if (typeof d.natural_scroll === "boolean") root.touchpadNatural = d.natural_scroll
        if (typeof d.auto_disable === "boolean") root.touchpadAutoDisable = d.auto_disable
        if (typeof d.effective_enabled === "boolean") root.touchpadEffective = d.effective_enabled
        if (typeof d.mouse_present === "boolean") root.touchpadMousePresent = d.mouse_present
        if (typeof d.device === "string") root.touchpadDevice = d.device
    }

    function applyNightLightStatus(d) {
        if (!d) return
        if (typeof d.enabled === "boolean") root.nightLightEnabled = d.enabled
        if (typeof d.scheduled === "boolean") root.nightLightScheduled = d.scheduled
        if (typeof d.active === "boolean") root.nightLightActive = d.active
        if (typeof d.start === "string") root.nightLightStart = d.start
        if (typeof d.end === "string") root.nightLightEnd = d.end
    }

    function cyclePowerProfile() {
        if (powerCycleProc.running) return
        powerCycleProc.running = true
    }

    function setBatteryLimit(limit) {
        var v = Number(limit)
        if (v !== 60 && v !== 80 && v !== 100) return
        root.batteryLimit = v
        if (batterySetProc.running) batterySetProc.running = false
        batterySetProc.command = ["python3", root.batteryCareScript, "--set", String(v)]
        batterySetProc.running = true
    }

    function cycleBatteryLimit(dir) {
        var cur = root.batteryLimitOptions.indexOf(root.batteryLimit)
        if (cur < 0) cur = root.batteryLimitOptions.length - 1
        var next = (cur + dir + root.batteryLimitOptions.length) % root.batteryLimitOptions.length
        root.setBatteryLimit(root.batteryLimitOptions[next])
    }

    function toggleTouchpad() {
        if (touchpadProc.running) return
        touchpadProc.command = ["python3", root.touchpadScript, "--toggle"]
        touchpadProc.running = true
    }

    function setTouchpadField(field, enabled) {
        touchpadProc.command = ["python3", root.touchpadScript, "--set", field + "=" + (enabled ? "on" : "off")]
        touchpadProc.running = true
    }

    function toggleTouchpadField(field) {
        if (field === "enabled") root.setTouchpadField("enabled", !root.touchpadEnabled)
        else if (field === "tap_to_click") root.setTouchpadField("tap_to_click", !root.touchpadTap)
        else if (field === "natural_scroll") root.setTouchpadField("natural_scroll", !root.touchpadNatural)
        else if (field === "auto_disable") root.setTouchpadField("auto_disable", !root.touchpadAutoDisable)
    }

    function toggleNightLight() {
        if (nightLightProc.running) return
        nightLightProc.command = ["python3", root.nightLightScript, "--set", root.nightLightEnabled ? "off" : "on"]
        nightLightProc.running = true
    }

    function resetIdleMonitors() {
        // Disabling an IdleMonitor resets its timer; toggling re-arms from zero.
        dimMonitor.enabled = false; dpmsMonitor.enabled = false
        lockMonitor.enabled = false; suspendMonitor.enabled = false
        qtTimerIdleRestart.restart()
    }
    Timer { id: qtTimerIdleRestart; interval: 60; repeat: false; onTriggered: root.armIdleMonitors() }
    function armIdleMonitors() {
        if (root.caffeineActive || root.mediaPlaying || root.sessionLocked) return
        dimMonitor.enabled = true; dpmsMonitor.enabled = true
        lockMonitor.enabled = true; suspendMonitor.enabled = true
    }
    function toggleCaffeine() {
        root.caffeineActive = !root.caffeineActive
    }
    function saveCaffeineState() {
        if (root.caffeineRestoring) return
        var state = root.caffeineActive ? "on" : "off"
        saveCaffeine.running = false
        saveCaffeine.command = ["sh", "-c", "mkdir -p " + shellQuote(configHome + "/quickshell") + " && printf '%s\n' " + shellQuote(state) + " > " + shellQuote(root.caffeineStatePath)]
        saveCaffeine.running = true
    }
    onCaffeineActiveChanged: {
        if (root.caffeineActive) {
            dimMonitor.enabled = false; dpmsMonitor.enabled = false
            lockMonitor.enabled = false; suspendMonitor.enabled = false
            pendingSuspendTimer.stop()
            root.wakeFromIdle()
        } else {
            root.resetIdleMonitors()
        }
        if (root.caffeineRestoring) return
        root.saveCaffeineState()
        root.showOsdToast("󰅶", "Caffeine: " + (root.caffeineActive ? "On" : "Off"))
    }
    onMediaPlayingChanged: {
        if (mediaPlaying) {
            dimMonitor.enabled = false; dpmsMonitor.enabled = false
            lockMonitor.enabled = false; suspendMonitor.enabled = false
            root.wakeFromIdle()
        } else root.resetIdleMonitors()
    }
    onSessionLockedChanged: {
        if (sessionLocked) {
            dimMonitor.enabled = false; dpmsMonitor.enabled = false
            lockMonitor.enabled = false; suspendMonitor.enabled = false
        } else root.resetIdleMonitors()
    }

    function enterDim() {
        if (root.caffeineActive || root.mediaPlaying || root.sessionLocked) return
        root.idleDimmed = true
    }
    function enterDpmsOff() {
        if (root.caffeineActive || root.mediaPlaying || root.sessionLocked) return
        root.idleDpmsOff = true
        root.runCmd("hyprctl eval 'hl.dispatch(hl.dsp.dpms({ action = \"off\" }))' >/dev/null 2>&1")
    }
    function wakeFromIdle() {
        if (!root.idleDimmed && !root.idleDpmsOff) return
        var wasDpms = root.idleDpmsOff
        root.idleDimmed = false
        root.idleDpmsOff = false
        if (wasDpms) root.runCmd("hyprctl eval 'hl.dispatch(hl.dsp.dpms({ action = \"on\" }))' >/dev/null 2>&1")
    }

    function lockSession() {
        if (root.sessionLocked) return
        root.closePanels()
        root.closeDeck()
        root.wakeFromIdle()
        root.lockPassword = ""
        root.lockError = ""
        root.lockPamActive = false
        root.sessionLocked = true
    }

    function unlockSession() {
        root.sessionLocked = false
        root.lockPassword = ""
        root.lockError = ""
        root.resetIdleMonitors()
    }

    function submitLockPassword(pw) {
        if (root.lockPamActive) return
        root.lockPassword = String(pw || "")
        root.lockError = ""
        root.lockPamActive = true
        if (!lockPam.start()) {
            root.lockPamActive = false
            root.lockError = "PAM unavailable"
        }
    }


    function setVolumePercent(pct) {
        pct = Math.max(0, Math.min(150, pct))
        root.volumeMuted = false
        root.volumeText = pct + "%"
        root.volumeIcon = root.volumeIconFor(pct, false)
        root.lastVolumePercent = pct
        if (!root.settingsOpen) showOsd(root.volumeIcon, "Volume", pct)
        writeSinkVolume(pct, true)
    }

    function setBrightnessPercent(pct) {
        pct = Math.max(1, Math.min(100, pct))
        root.brightnessValue = pct
        root.lastBrightnessValue = pct
        if (!root.settingsOpen) showOsd("󰃠", "Brightness", pct)
        runCmd("brightnessctl set " + pct + "%")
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
        function togglePasswordlessSudo(): void { root.togglePasswordlessSudo() }
        function openSettings(): void { root.openSettings() }
        function openSettingsSection(section: string): void {
            if (root.settingsSections.indexOf(section) === -1) return
            root.openSettings()
            root.settingsSection = section
            root.settingsSideIndex = root.settingsSections.indexOf(section)
            root.settingsFocus = "content"
            root.settingsSystemIndex = 0
            root.refreshQuickSettings()
        }
        function closeSettings(): void { root.closeSettings() }
        function toggleKeybinds(): void { root.toggleKeybinds() }
        function openKeybinds(): void { root.openKeybinds() }
        function closeKeybinds(): void { root.closeKeybinds() }
        function togglePowerMenu(): void { root.togglePowerMenu() }
        function openPowerMenu(): void { root.openPowerMenu() }
        function closePowerMenu(): void { root.closePowerMenu() }
        function toggleIsland(): void { root.toggleIsland() }
        function toggleDeck(): void { root.toggleDeck() }
        function openDeck(): void { root.openDeck() }
        function closeDeck(): void { root.closeDeck() }
        function volumeUp(): void { root.bumpVolume("5%+") }
        function volumeDown(): void { root.bumpVolume("5%-") }
        function volumeMute(): void { root.toggleMute() }
        function brightnessUp(): void { root.bumpBrightness("5%+") }
        function brightnessDown(): void { root.bumpBrightness("5%-") }
        function cyclePowerProfile(): void { root.cyclePowerProfile() }
        function toggleTouchpad(): void { root.toggleTouchpad() }
        function lockSession(): void { root.lockSession() }
        function toggleNightLight(): void { root.toggleNightLight() }
        function toggleCaffeine(): void { root.toggleCaffeine() }
        function setBatteryLimit(limit: int): void { root.setBatteryLimit(limit) }
    }

    Process { id: settingsCmd; command: ["sh", "-c", "true"] }
    Process { id: sudoToggleCmd; command: ["sh", "-c", "true"] }

    Process {
        id: powerCycleProc
        command: ["python3", root.powerScript, "--cycle"]
        stdout: StdioCollector {
            onStreamFinished: {
                var raw = String(text || "").trim()
                var d = root.parseJson(raw)
                if (d && typeof d.profile === "string") root.applyPowerStatus(d)
                else if (raw === "power-saver" || raw === "balanced" || raw === "performance") root.powerProfile = raw
                if (root.powerProfile !== "") root.showOsdToast("󰓅", "Power: " + root.powerProfileLabel)
            }
        }
        onRunningChanged: if (!running) root.refreshStatusSoon()
    }

    Process {
        id: batterySetProc
        command: ["python3", root.batteryCareScript, "--status"]
        stdout: StdioCollector {
            onStreamFinished: {
                var raw = String(text || "").trim()
                var d = root.parseJson(raw)
                if (d) root.applyBatteryStatus(d)
                else if (raw === "60" || raw === "80" || raw === "100") root.batteryApplied = Number(raw)
            }
        }
        onRunningChanged: if (!running) { root.refreshStatusSoon(); if (!batteryStatusProc.running) batteryStatusProc.running = true }
    }

    Process {
        id: touchpadProc
        command: ["python3", root.touchpadScript, "--status"]
        stdout: StdioCollector {
            onStreamFinished: {
                var d = root.parseJson(text)
                if (d) {
                    root.applyTouchpadStatus(d)
                    var on = d.effective_enabled === true
                    root.showOsdToast("󰍽", "Touchpad: " + (on ? "On" : "Off"))
                }
            }
        }
        onRunningChanged: if (!running) root.refreshStatusSoon()
    }

    Process {
        id: nightLightProc
        command: ["python3", root.nightLightScript, "--status"]
        stdout: StdioCollector {
            onStreamFinished: {
                var d = root.parseJson(text)
                if (d) {
                    root.applyNightLightStatus(d)
                    root.showOsdToast("󰖔", "Night light: " + (d.enabled ? "On" : "Off"))
                }
            }
        }
        onRunningChanged: if (!running) root.refreshStatusSoon()
    }

    // Runtime status files written by the daemons. Polled once a second; the
    // files are tiny JSON snapshots and the reloads are no-ops when unchanged.
    FileView {
        id: powerStatusFile
        path: root.runtimeDir + "/orbit-power-status.json"
        blockAllReads: true
        preload: false
        printErrors: false
        onTextChanged: root.applyPowerStatus(root.parseJson(text()))
    }
    FileView {
        id: touchpadStatusFile
        path: root.runtimeDir + "/orbit-touchpad-status.json"
        blockAllReads: true
        preload: false
        printErrors: false
        onTextChanged: root.applyTouchpadStatus(root.parseJson(text()))
    }
    FileView {
        id: nightLightStatusFile
        path: root.runtimeDir + "/orbit-night-light-status.json"
        blockAllReads: true
        preload: false
        printErrors: false
        onTextChanged: root.applyNightLightStatus(root.parseJson(text()))
    }

    function refreshStatusNow() {
        powerStatusFile.reload()
        touchpadStatusFile.reload()
        nightLightStatusFile.reload()
    }
    function refreshStatusSoon() { statusSoonTimer.restart() }
    Timer { id: statusSoonTimer; interval: 120; repeat: false; onTriggered: root.refreshStatusNow() }
    // Status files are polled only while a panel or the Deck is on screen;
    // at rest the island keeps just the lightweight lid and thermal reads.
    Timer {
        id: statusTimer
        interval: 1000
        repeat: true
        running: root.panelOpen || root.deckOpen
        triggeredOnStart: true
        onTriggered: root.refreshStatusNow()
    }

    // Battery care config poll: on boot, after a set, and while Settings is open.
    Process { id: batteryStatusProc; command: ["python3", root.batteryCareScript, "--status"]; stdout: StdioCollector { onStreamFinished: { var d = root.parseJson(text); if (d) root.applyBatteryStatus(d) } } }
    Timer { interval: 15000; repeat: true; running: root.settingsOpen; onTriggered: if (!batterySetProc.running && !batteryStatusProc.running) batteryStatusProc.running = true }

    // Thermals: resolve hwmon paths once, then read two small files every 2 s.
    Process {
        id: thermalScan
        command: ["sh", "-c", "for h in /sys/class/hwmon/hwmon*; do [ -r \"$h/name\" ] || continue; n=$(cat \"$h/name\" 2>/dev/null); if [ \"$n\" = coretemp ] && [ -r \"$h/temp1_input\" ]; then printf 'T%s\\n' \"$h/temp1_input\"; fi; if [ \"$n\" = asus ] && [ -r \"$h/fan1_input\" ]; then printf 'F%s\\n' \"$h/fan1_input\"; fi; done"]
        stdout: SplitParser {
            onRead: function(line) {
                var l = line.trim()
                if (l.indexOf("T/") === 0) root.cpuTempPath = l.slice(1)
                else if (l.indexOf("F/") === 0) root.fanPath = l.slice(1)
            }
        }
        onRunningChanged: if (!running) { thermalTempFile.reload(); thermalFanFile.reload(); root.syncThermals() }
    }
    FileView { id: thermalTempFile; path: root.cpuTempPath; blockAllReads: true; preload: false; printErrors: false; onTextChanged: root.syncThermals() }
    FileView { id: thermalFanFile; path: root.fanPath; blockAllReads: true; preload: false; printErrors: false; onTextChanged: root.syncThermals() }

    function syncThermals() {
        if (root.cpuTempPath !== "") {
            var raw = parseFloat(String(thermalTempFile.text() || "").trim())
            if (isFinite(raw) && raw > 0) root.cpuTempC = raw / 1000
        }
        if (root.fanPath !== "") {
            var fan = parseInt(String(thermalFanFile.text() || "").trim(), 10)
            if (isFinite(fan) && fan >= 0) root.fanRpm = fan
        }
        root.evaluateThermalWarning()
    }
    function evaluateThermalWarning() {
        if (root.cpuTempC >= 90) {
            root.thermalHighTicks++
            if (root.thermalHighTicks >= 15 && !root.thermalWarned) {
                root.thermalWarned = true
                root.pushNotification({
                    appName: "Thermal",
                    summary: "CPU running hot",
                    body: "Package at " + Math.round(root.cpuTempC) + "°C for 30 s · fan " + root.fanRpm + " rpm"
                })
            }
        } else if (root.cpuTempC > 0 && root.cpuTempC < 80) {
            root.thermalHighTicks = 0
            root.thermalWarned = false
        } else if (root.cpuTempC <= 0) {
            root.thermalHighTicks = 0
        }
    }
    Timer {
        id: thermalTimer
        interval: 2000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: {
            if (root.cpuTempPath !== "") thermalTempFile.reload()
            if (root.fanPath !== "") thermalFanFile.reload()
        }
    }
    // hwmon indices can move between boots; retry discovery until both exist.
    Timer {
        id: thermalRescan
        interval: 30000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: {
            if ((root.cpuTempPath === "" || root.fanPath === "") && !thermalScan.running)
                thermalScan.running = true
        }
    }

    // Lid switch: lock always; suspend only on battery when closed on battery.
    FileView {
        id: lidFile
        path: "/proc/acpi/button/lid/LID/state"
        watchChanges: true
        blockAllReads: true
        preload: false
        printErrors: false
        onFileChanged: reload()
        onTextChanged: {
            var t = String(text() || "").toLowerCase()
            var closed = t.indexOf("closed") !== -1
            if (!root.lidInitialized) {
                root.lidInitialized = true
                root.lidClosed = closed
                return
            }
            if (closed === root.lidClosed) return
            root.lidClosed = closed
            if (closed) {
                root.lockSession()
                if (!root.powerAc && !root.caffeineActive) pendingSuspendTimer.restart()
            } else {
                pendingSuspendTimer.stop()
            }
        }
        Component.onCompleted: reload()
    }
    // /proc/acpi lid state has no inotify events; poll it once a second.
    Timer {
        id: lidTimer
        interval: 1000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: if (root.lidInitialized) lidFile.reload()
    }
    Timer {
        id: pendingSuspendTimer
        interval: 1400
        repeat: false
        onTriggered: if (!root.powerAc && !root.caffeineActive && root.sessionLocked) suspendProc.running = true
    }
    Process { id: suspendProc; command: ["systemctl", "suspend"] }

    // Shared PAM context for the session lock (env override for isolated tests).
    PamContext {
        id: lockPam
        config: String(Quickshell.env("ORBIT_LOCK_PAM_CONFIG") || "login")
        configDirectory: String(Quickshell.env("ORBIT_LOCK_PAM_DIR") || "/etc/pam.d")
        user: String(Quickshell.env("USER") || "")
        onPamMessage: {
            if (responseRequired) respond(root.lockPassword)
        }
        onCompleted: function(result) {
            root.lockPamActive = false
            root.lockPassword = ""
            if (result === PamResult.Success) {
                root.lockError = ""
                root.unlockSession()
            } else {
                root.lockError = "Incorrect password"
            }
        }
        onError: function(err) {
            root.lockPamActive = false
            root.lockPassword = ""
            root.lockError = "Authentication error"
        }
    }

    // Idle chain: dim -> DPMS off -> lock -> suspend. Paused while media plays.
    IdleMonitor {
        id: dimMonitor
        timeout: root.idleDimTimeout
        respectInhibitors: true
        enabled: false
        onIsIdleChanged: {
            if (isIdle) root.enterDim()
            else root.wakeFromIdle()
        }
    }
    IdleMonitor {
        id: dpmsMonitor
        timeout: root.idleDpmsTimeout
        respectInhibitors: true
        enabled: false
        onIsIdleChanged: if (isIdle) root.enterDpmsOff()
    }
    IdleMonitor {
        id: lockMonitor
        timeout: root.idleLockTimeout
        respectInhibitors: true
        enabled: false
        onIsIdleChanged: if (isIdle) root.lockSession()
    }
    IdleMonitor {
        id: suspendMonitor
        timeout: root.idleSuspendTimeout
        respectInhibitors: true
        enabled: false
        onIsIdleChanged: {
            if (!isIdle) return
            if (!root.sessionLocked) root.lockSession()
            if (root.sessionLocked) pendingSuspendTimer.restart()
        }
    }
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
    Process {
        id: wifiStatusProc
        command: ["sh", "-c", "nmcli -t -f WIFI g 2>/dev/null; echo '---'; nmcli -t -f TYPE,STATE,CONNECTION dev status 2>/dev/null | awk -F: '$1==\"wifi\" && $2==\"connected\" {print $3; exit}'"]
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
                if (ssid !== "") ssid = root.parseNmcliTerse(ssid).join(":")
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

    FileView {
        id: brightnessFile
        path: "/sys/class/backlight/intel_backlight/brightness"
        watchChanges: true
        onFileChanged: reload()
        onTextChanged: root.syncBrightness()
        Component.onCompleted: root.syncBrightness()
    }
    FileView {
        id: maxBrightnessFile
        path: "/sys/class/backlight/intel_backlight/max_brightness"
        watchChanges: true
        onFileChanged: reload()
        onTextChanged: root.syncBrightness()
        Component.onCompleted: root.syncBrightness()
    }

    Process {
        id: wifiListProc
        command: ["sh", "-c", "nmcli -t -f IN-USE,SSID,SIGNAL,SECURITY dev wifi list --rescan yes 2>/dev/null | head -30; echo '---saved---'; nmcli -t -f NAME connection show 2>/dev/null"]
        property var nets: []
        property var savedNames: []
        property bool afterMarker: false
        stdout: SplitParser {
            onRead: function(line) {
                if (line.trim() === "---saved---") {
                    wifiListProc.afterMarker = true
                    return
                }
                if (wifiListProc.afterMarker) {
                    var name = root.parseNmcliTerse(line)[0] || ""
                    if (name !== "" && wifiListProc.savedNames.indexOf(name) === -1) wifiListProc.savedNames.push(name)
                    return
                }
                var parts = root.parseNmcliTerse(line)
                if (parts.length < 3) return
                var active = parts[0].trim() === "*"
                var ssid = parts[1] || ""
                if (ssid === "") return
                var security = parts.length > 3 ? parts.slice(3).join(":") : ""
                wifiListProc.nets.push({
                    active: active,
                    ssid: ssid,
                    signal: parts[2] || "",
                    security: security,
                    saved: false
                })
            }
        }
        onRunningChanged: {
            if (running) {
                nets = []
                savedNames = []
                afterMarker = false
            } else {
                var bySsid = {}
                for (var i = 0; i < nets.length; i++) {
                    var n = nets[i]
                    var sig = parseInt(n.signal, 10) || 0
                    var prev = bySsid[n.ssid]
                    if (!prev) {
                        bySsid[n.ssid] = {
                            active: n.active,
                            ssid: n.ssid,
                            signal: sig,
                            security: n.security,
                            saved: savedNames.indexOf(n.ssid) !== -1
                        }
                    } else {
                        if (n.active) prev.active = true
                        if (sig > prev.signal) prev.signal = sig
                        if ((prev.security === "" || prev.security === "--") && n.security !== "") prev.security = n.security
                    }
                }
                var completed = []
                for (var key in bySsid) completed.push(bySsid[key])
                completed.sort(function(a, b) {
                    if (a.active !== b.active) return a.active ? -1 : 1
                    return b.signal - a.signal
                })
                root.wifiNetworks = completed
            }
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
        command: ["sh", "-c", "cat " + shellQuote(configHome + "/quickshell/wallpaper.txt") + " 2>/dev/null"]
        stdout: SplitParser {
            onRead: function(line) {
                var p = line.trim()
                if (p === "") return
                root.wallpaperPath = p
                if (root.wallpaperFiles.length > 0 && root.wallpaperFiles.indexOf(p) < 0) root.syncWallpaperSelection()
            }
        }
        Component.onCompleted: running = true
    }

    Process {
        id: loadAccent
        property bool gotLine: false
        command: ["sh", "-c", "cat " + shellQuote(configHome + "/quickshell/accent.txt") + " 2>/dev/null"]
        stdout: SplitParser {
            onRead: function(line) {
                var v = line.trim()
                if (/^#[0-9a-fA-F]{6}$/.test(v)) {
                    loadAccent.gotLine = true
                    var hex = v.toLowerCase()
                    if (root.accentIndex === root.accentCustomIndex) {
                        if (root.customAccent !== hex) root.customAccent = hex
                        else root.applyAccent()
                    } else {
                        root.customAccent = hex
                        root.accentIndex = root.accentCustomIndex
                    }
                    return
                }
                var n = parseInt(v, 10)
                if (isNaN(n)) return
                loadAccent.gotLine = true
                var clamped = Math.max(0, Math.min(root.accentOptions.length - 1, n))
                if (clamped !== root.accentIndex) root.accentIndex = clamped
                else root.applyAccent()
            }
        }
        onRunningChanged: {
            if (!running && !gotLine) root.applyAccent()
        }
        Component.onCompleted: running = true
    }


    Process { id: saveWallpaper; command: ["sh", "-c", "true"] }
    Process { id: saveAccent; command: ["sh", "-c", "true"] }
    Process { id: saveCaffeine; command: ["sh", "-c", "true"] }

    // Caffeine state persists in config across Quickshell reloads,
    // restarts and reboots.
    Process {
        id: loadCaffeine
        command: ["sh", "-c", "cat " + shellQuote(root.caffeineStatePath) + " 2>/dev/null"]
        stdout: SplitParser {
            onRead: function(line) {
                var v = line.trim()
                if (v !== "on" && v !== "off") return
                root.caffeineActive = (v === "on")
            }
        }
        onRunningChanged: {
            if (!running) root.caffeineRestoring = false
        }
        Component.onCompleted: running = true
    }

    Process {
        id: passwordlessSudoProc
        stdout: SplitParser {
            onRead: function(line) {
                var v = (line || "").trim()
                if (v === "on" || v === "off") root.passwordlessSudo = (v === "on")
            }
        }
    }
    Timer { id: passwordlessSudoRefreshTimer; interval: 1500; repeat: false; onTriggered: root.refreshPasswordlessSudo() }
    Timer { id: passwordlessSudoRefreshTimer2; interval: 4000; repeat: false; onTriggered: root.refreshPasswordlessSudo() }
    Timer { id: passwordlessSudoRefreshTimer3; interval: 8000; repeat: false; onTriggered: root.refreshPasswordlessSudo() }

    Process {
        id: wallhavenSearchCmd
        property var results: []
        stdout: SplitParser {
            onRead: function(line) {
                var p = (line || "").trim()
                if (p !== "") wallhavenSearchCmd.results.push(p)
            }
        }
        onRunningChanged: {
            if (running) results = []
            else {
                root.wallhavenResults = results.slice()
                root.wallhavenLoading = false
                root.wallhavenStatus = root.wallhavenResults.length > 0 ? (root.wallhavenResults.length + " results") : "No results"
            }
        }
    }

    Process {
        id: wallhavenDownloadCmd
        property string downloadedPath: ""
        stdout: SplitParser {
            onRead: function(line) {
                var p = (line || "").trim()
                if (p === "") return
                wallhavenDownloadCmd.downloadedPath = p
                root.wallhavenStatus = "Downloaded: " + p.split("/").pop()
            }
        }
        onExited: function(exitCode) {
            root.wallhavenLoading = false
            var ok = exitCode === 0 && downloadedPath !== ""
            if (!ok) root.wallhavenStatus = "Download failed"
            var apply = root.wallhavenApplyAfter && ok
            root.wallhavenApplyAfter = false
            if (apply) root.setWallpaper(downloadedPath)
            root.refreshWallpapers()
        }
    }

    Process {
        id: wallpaperDeleteCmd
        onExited: function() {
            root.refreshWallpapers()
        }
    }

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
                var next = files.slice()
                var prev = root.wallpaperFiles
                var same = prev.length === next.length
                if (same) for (var i = 0; i < next.length; i++) if (prev[i] !== next[i]) { same = false; break }
                if (!same) root.wallpaperFiles = next
                root.syncWallpaperSelection(next)
            }
        }
    }

    // Keep the local picker in step with files dropped/removed outside the shell.
    Timer {
        interval: 2500
        repeat: true
        running: root.wallpaperPickerOpen && !root.wallpaperDownloadMode
        onTriggered: root.refreshWallpapers()
    }

    Timer {
        id: clockTimer
        interval: Math.max(50, 60000 - (Date.now() % 60000))
        running: true
        repeat: false
        onTriggered: {
            root.clockText = Qt.formatDateTime(new Date(), "HH:mm")
            interval = Math.max(50, 60000 - (Date.now() % 60000))
            restart()
        }
    }

    PwObjectTracker {
        objects: Pipewire.defaultAudioSink ? [Pipewire.defaultAudioSink] : []
        Component.onCompleted: root.syncAudioSink()
    }
    Connections {
        target: Pipewire
        function onReadyChanged() { root.syncAudioSink() }
        function onDefaultAudioSinkChanged() { root.syncAudioSink() }
    }
    Connections {
        target: Pipewire.defaultAudioSink
        ignoreUnknownSignals: true
        function onReadyChanged() { root.syncAudioSink() }
    }
    Connections {
        target: Pipewire.defaultAudioSink && Pipewire.defaultAudioSink.audio ? Pipewire.defaultAudioSink.audio : null
        ignoreUnknownSignals: true
        function onVolumesChanged() { root.syncAudioSink() }
        function onMutedChanged() { root.syncAudioSink() }
    }
    Connections {
        target: UPower.displayDevice
        ignoreUnknownSignals: true
        function onReadyChanged() { root.syncBattery() }
        function onPercentageChanged() { root.syncBattery() }
        function onStateChanged() { root.syncBattery() }
        function onIsPresentChanged() { root.syncBattery() }
        Component.onCompleted: root.syncBattery()
    }
    Timer {
        id: batteryTransitionTimer
        interval: 2500
        repeat: false
        onTriggered: root.batteryTransitionGuard = false
    }


    // Dynamic island
    PanelWindow {
        id: win
        visible: !root.islandHidden
        anchors { top: true; left: true; right: true }
        margins.top: root.notchGap
        exclusiveZone: root.notchReservedHeight
        color: "transparent"
        implicitHeight: root.panelWindowMode ? (screen ? screen.height : 1080) : 300
        mask: root.panelWindowMode ? null : pillMask
        WlrLayershell.keyboardFocus: root.panelOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        Region {
            id: pillMask
            item: pill
            radius: 0
            topLeftRadius: 0
            topRightRadius: 0
            bottomLeftRadius: Math.round(pill.bottomCornerRadius)
            bottomRightRadius: Math.round(pill.bottomCornerRadius)
        }

        MouseArea {
            anchors.fill: parent
            enabled: root.panelOpen
            onClicked: root.closePanels()
        }

        // GPU accent glow behind the media pill; follows pill morph without repaint cost.
        Item {
            id: mediaAura
            anchors.centerIn: pill
            width: pill.width
            height: pill.height
            opacity: (root.mediaPlaying || root.osdMode) ? 1 : 0
            visible: opacity > 0.01
            Behavior on opacity { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }

            Rectangle {
                id: auraSource
                anchors.centerIn: parent
                width: pill.width
                height: pill.height
                radius: 0
                topLeftRadius: 0
                topRightRadius: 0
                bottomLeftRadius: pill.bottomCornerRadius
                bottomRightRadius: pill.bottomCornerRadius
                color: root.cAccent
                visible: false
            }

            MultiEffect {
                source: auraSource
                anchors.centerIn: auraSource
                width: auraSource.width
                height: auraSource.height
                autoPaddingEnabled: true
                blurEnabled: true
                blur: 1.0
                blurMax: 64
                opacity: 0.6
            }
        }

        Rectangle {
            id: pill
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            property real bottomCornerRadius: ((root.panelOpen || root.hoverExpanded) && !root.osdMode) ? root.pillRadiusExpanded : height / 2
            Behavior on bottomCornerRadius { NumberAnimation { duration: root.morphDuration; easing.type: root.morphEase } }
            radius: 0
            topLeftRadius: 0
            topRightRadius: 0
            bottomLeftRadius: bottomCornerRadius
            bottomRightRadius: bottomCornerRadius
            color: root.cSurface
            clip: true

            // Media backdrop: accent wash only; the artwork stays on the fixed vinyl disc.
            Rectangle {
                id: mediaBackdrop
                anchors.fill: parent
                radius: 0
                topLeftRadius: 0
                topRightRadius: 0
                bottomLeftRadius: parent.bottomLeftRadius
                bottomRightRadius: parent.bottomRightRadius
                visible: opacity > 0.01
                opacity: (root.hoverExpanded && root.mediaActive && !root.panelOpen && !root.osdMode) ? 1 : 0
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.rgba(root.cAccent.r, root.cAccent.g, root.cAccent.b, 0.22) }
                    GradientStop { position: 0.42; color: Qt.rgba(root.cAccent.r, root.cAccent.g, root.cAccent.b, 0.04) }
                    GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.20) }
                }
                Behavior on opacity { NumberAnimation { duration: root.morphDuration; easing.type: root.morphEase } }
            }

            // Glass sheen: top highlight fading into the panel body.
            Rectangle {
                anchors.fill: parent
                radius: 0
                topLeftRadius: 0
                topRightRadius: 0
                bottomLeftRadius: parent.bottomLeftRadius
                bottomRightRadius: parent.bottomRightRadius
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.07) }
                    GradientStop { position: 0.28; color: Qt.rgba(1, 1, 1, 0) }
                    GradientStop { position: 0.78; color: Qt.rgba(1, 1, 1, 0) }
                    GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.12) }
                }
            }

            // Outline redrawn taller and shifted up so the top edge is clipped off
            // against the screen edge, leaving only the sides and rounded bottom.
            Rectangle {
                id: pillBorder
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.topMargin: -12
                anchors.bottom: parent.bottom
                radius: 0
                topLeftRadius: 0
                topRightRadius: 0
                bottomLeftRadius: parent.bottomLeftRadius
                bottomRightRadius: parent.bottomRightRadius
                color: "transparent"
                border.color: root.osdMode ? root.cAccent : (root.panelOpen ? root.cAccentLine : root.cBorderStrong)
                border.width: 1
            }

            implicitWidth: root.osdMode ? root.pillOsdWidth
                : root.settingsOpen ? root.pillSettingsWidth
                : root.wallpaperPickerOpen ? root.pillWallpaperWidth
                : root.launcherOpen ? root.pillLauncherWidth
                : root.polkitOpen ? root.pillPolkitWidth
                : root.keybindsOpen ? root.pillKeybindsWidth
                : root.powerOpen ? root.pillPowerWidth
                : root.hoverExpanded ? (root.mediaActive ? root.pillExpandedMediaWidth : root.pillExpandedIdleWidth)
                : root.mediaPlaying ? (root.batteryCharging ? root.pillCompactPlayingChargingWidth : root.pillCompactPlayingWidth)
                : (root.batteryCharging ? root.pillCompactIdleChargingWidth : root.pillCompactIdleWidth)
            implicitHeight: root.osdMode ? root.pillOsdHeight
                : root.settingsOpen ? (settingsLoader.item ? settingsLoader.item.desiredHeight : 0)
                : root.wallpaperPickerOpen ? ((wallpaperLoader.item ? wallpaperLoader.item.implicitHeight : 0) + 2 * root.panelMargin)
                : root.launcherOpen ? ((launcherLoader.item ? launcherLoader.item.implicitHeight : 0) + 2 * root.panelMargin)
                : root.polkitOpen ? ((polkitLoader.item ? polkitLoader.item.implicitHeight : 0) + 2 * root.panelMarginWide)
                : root.keybindsOpen ? root.pillKeybindsHeight
                : root.powerOpen ? ((powerLoader.item ? powerLoader.item.implicitHeight : 0) + 2 * root.panelMarginWide)
                : root.hoverExpanded ? (root.mediaActive ? root.pillExpandedMediaHeight : root.pillExpandedIdleHeight)
                : (root.mediaPlaying ? root.pillCompactPlayingHeight : root.pillCompactIdleHeight)

            Behavior on implicitWidth { NumberAnimation { duration: root.morphDuration; easing.type: root.morphEase } }
            Behavior on implicitHeight { NumberAnimation { duration: root.morphDuration; easing.type: root.morphEase } }

            HoverHandler {
                id: hoverHandler
                enabled: !root.panelOpen && !root.osdMode
                onHoveredChanged: {
                    if (hovered) hoverDelay.restart()
                    else { hoverDelay.stop(); root.hoverExpanded = false }
                }
            }
            Timer {
                id: hoverDelay
                interval: 140
                repeat: false
                onTriggered: if (hoverHandler.hovered && !root.panelOpen && !root.osdMode) { root.hoverExpanded = true; root.refreshWifiStatus(); root.refreshPasswordlessSudo() }
            }

            // Status row + workspace glyph stack
            // Compact: fixed 18px status row at compactStatusTop, 0.5px gap, 5px glyphs.
            // Playing pill keeps the same 26px height and widens horizontally instead.
            // Expanded: keeps the original centered status row with implicit sizing.
            Item {
                id: statusRow
                anchors.horizontalCenter: parent.horizontalCenter
                y: root.hoverExpanded ? root.expandedContentTop : root.compactStatusTop
                width: root.hoverExpanded ? statusLayout.implicitWidth : pill.width
                height: root.hoverExpanded ? statusLayout.implicitHeight : root.compactStatusHeight
                visible: !root.panelOpen && !root.osdMode
                opacity: (!root.panelOpen && !root.osdMode) ? 1 : 0
                Behavior on y { NumberAnimation { duration: root.morphDuration; easing.type: root.morphEase } }
                Behavior on width { NumberAnimation { duration: root.morphDuration; easing.type: root.morphEase } }
                Behavior on height { NumberAnimation { duration: root.morphDuration; easing.type: root.morphEase } }
                Behavior on opacity { enabled: !root.panelOpen && !root.osdMode; NumberAnimation { duration: root.morphFadeDuration; easing.type: Easing.OutCubic } }

                RowLayout {
                    id: statusLayout
                    anchors.centerIn: parent
                    spacing: 8

                    // Expanded content (single layout, conditional sections)
                    Column {
                        id: expandedCol
                        spacing: root.mediaGap
                        Layout.alignment: Qt.AlignVCenter
                        visible: root.hoverExpanded && !root.panelOpen

                        // Status rings row
                        Row {
                            spacing: 16
                            anchors.horizontalCenter: parent.horizontalCenter

                            // Battery
                            Row {
                                id: detailsRow
                                property int batteryPercent: parseInt(root.batteryText) || 0
                                property color batteryColor: root.batteryCharging ? root.cSuccess : (batteryPercent <= 10 ? root.cDanger : (batteryPercent <= 20 ? root.cWarn : root.cSuccess))
                                property real reveal: root.ringProgress(0)
                                visible: root.hasBattery
                                opacity: reveal
                                spacing: 6

                                Ring {
                                    size: root.ringSize
                                    thickness: 3
                                    trackColor: root.cBorderHex
                                    color: detailsRow.batteryColor
                                    value: Math.max(0, Math.min(100, detailsRow.batteryPercent)) / 100 * detailsRow.reveal
                                    centerText: String(detailsRow.batteryPercent)
                                    centerSize: 8
                                    centerBold: true
                                    centerColor: root.cText
                                }
                                Text { text: "BAT"; color: root.cTextMuted; font.pixelSize: 10; font.family: "JetBrainsMono Nerd Font"; anchors.verticalCenter: parent.verticalCenter }
                            }

                            // Volume
                            Row {
                                id: volumeRow
                                property int volumePercent: parseInt(root.volumeText) || 0
                                property string volumeColor: root.volumeMuted ? root.cTextInactiveHex : root.accentColor
                                property real reveal: root.ringProgress(1)
                                opacity: reveal
                                spacing: 6

                                Ring {
                                    size: root.ringSize
                                    thickness: 3
                                    trackColor: root.cBorderHex
                                    color: volumeRow.volumeColor
                                    value: Math.max(0, Math.min(150, volumeRow.volumePercent)) / 150 * volumeRow.reveal
                                    centerText: root.volumeIcon
                                    centerSize: 12
                                    centerColor: root.cText
                                }
                            }

                            // Brightness
                            Row {
                                id: brightnessRow
                                property string brightnessColor: accentColor
                                property real reveal: root.ringProgress(2)
                                visible: root.hasBrightness
                                opacity: reveal
                                spacing: 6

                                Ring {
                                    size: root.ringSize
                                    thickness: 3
                                    trackColor: root.cBorderHex
                                    color: brightnessRow.brightnessColor
                                    value: Math.max(0, Math.min(100, root.brightnessValue)) / 100 * brightnessRow.reveal
                                    centerText: "󰃠"
                                    centerSize: 12
                                    centerColor: root.cText
                                }
                            }

                            // Wi-Fi
                            Row {
                                id: wifiRow
                                property bool connected: root.wifiEnabled && root.wifiSsid !== "Not connected" && root.wifiSsid !== "Wi-Fi off"
                                property string wifiIcon: !root.wifiEnabled ? "󰤭" : (connected ? "󰖩" : "󰤯")
                                property string wifiColor: connected ? accentColor : root.cTextInactiveHex
                                property real reveal: root.ringProgress(3)
                                opacity: reveal
                                spacing: 6

                                Ring {
                                    size: root.ringSize
                                    thickness: 3
                                    trackColor: root.cBorderHex
                                    color: wifiRow.wifiColor
                                    value: wifiRow.reveal
                                    centerText: wifiRow.wifiIcon
                                    centerSize: 12
                                    centerColor: root.cText
                                }
                            }

                            // Power profile (click cycles; Super+P does the same)
                            Item {
                                id: powerRingSlot
                                width: root.ringSize
                                height: root.ringSize
                                opacity: root.ringProgress(4)
                                visible: opacity > 0.01

                                Ring {
                                    anchors.centerIn: parent
                                    size: root.ringSize
                                    thickness: 3
                                    trackColor: root.cBorderHex
                                    color: root.powerOverride ? root.cWarn : root.cAccent
                                    value: root.ringProgress(4)
                                    centerText: root.powerProfileLetter
                                    centerSize: 11
                                    centerBold: true
                                    centerColor: root.cText
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.cyclePowerProfile()
                                }
                                Rectangle {
                                    visible: root.passwordlessSudo && root.hoverExpanded && !root.panelOpen && !root.osdMode
                                    width: 13
                                    height: 13
                                    radius: 7
                                    anchors.horizontalCenter: parent.left
                                    anchors.verticalCenter: parent.top
                                    color: root.cAccent
                                    border.width: 1
                                    border.color: root.cSurface
                                    Text {
                                        anchors.centerIn: parent
                                        text: root.sudoIcon
                                        color: root.cInk
                                        font.pixelSize: 7
                                        font.family: "JetBrainsMono Nerd Font"
                                    }
                                }
                                Rectangle {
                                    visible: root.caffeineActive && root.hoverExpanded && !root.panelOpen && !root.osdMode
                                    width: 13
                                    height: 13
                                    radius: 7
                                    anchors.horizontalCenter: parent.right
                                    anchors.verticalCenter: parent.top
                                    color: root.cAccent
                                    border.width: 1
                                    border.color: root.cSurface
                                    Text {
                                        anchors.centerIn: parent
                                        text: root.caffeineIcon
                                        color: root.cInk
                                        font.pixelSize: 7
                                        font.family: "JetBrainsMono Nerd Font"
                                    }
                                }
                            }
                        }

                        // Now Playing Deck — full-bloom media card
                        Item {
                            id: mediaHoverRow
                            width: root.mediaCardWidth
                            height: root.mediaCardHeight
                            visible: root.mediaActive
                            opacity: root.expandReveal
                            scale: 0.97 + 0.03 * root.expandReveal
                            transform: Translate { y: (1 - root.expandReveal) * 8 }

                            Row {
                                width: parent.width
                                height: parent.height
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.horizontalCenter: parent.horizontalCenter
                                // The 136px vinyl ring sits inside a 144px stage; nudge the row
                                // left so the visible ring and deck ink have matching side margins.
                                anchors.horizontalCenterOffset: -2
                                spacing: 18

                                // Vinyl stage — circular cover art spinning like a record
                                Item {
                                    id: artStage
                                    width: 144; height: 144
                                    anchors.verticalCenter: parent.verticalCenter

                                    // Static outer accent ring.
                                    Rectangle {
                                        anchors.centerIn: parent
                                        width: 136; height: 136; radius: 68
                                        color: "transparent"
                                        border.width: 1
                                        border.color: root.cAccentLine
                                        opacity: 0.9
                                    }

                                    Rectangle {
                                        id: hoverArtFrame
                                        anchors.centerIn: parent
                                        width: 124; height: 124; radius: 62
                                        color: root.cSurfaceInset
                                        border.width: 2
                                        border.color: root.cAccentLine
                                        clip: true

                                        property bool frontA: true
                                        property string pendingA: ""
                                        property string pendingB: ""
                                        property string artUrl: root.activePlayer && root.activePlayer.trackArtUrl ? root.activePlayer.trackArtUrl : ""
                                        readonly property bool frontReady: frontA ? (artA.status === Image.Ready) : (artB.status === Image.Ready)
                                        onArtUrlChanged: syncArt()
                                        Component.onCompleted: syncArt()
                                        function syncArt() {
                                            var url = artUrl
                                            if (url === "") {
                                                artClearTimer.stop()
                                                pendingA = ""
                                                pendingB = ""
                                                artA.source = ""
                                                artB.source = ""
                                                frontA = true
                                                return
                                            }
                                            if (frontA) {
                                                if (String(artA.source) === url) {
                                                    if (String(artB.source) !== "") { artClearTimer.stop(); pendingB = ""; artB.source = "" }
                                                    return
                                                }
                                                pendingB = url
                                                artB.source = url
                                            } else {
                                                if (String(artB.source) === url) {
                                                    if (String(artA.source) !== "") { artClearTimer.stop(); pendingA = ""; artA.source = "" }
                                                    return
                                                }
                                                pendingA = url
                                                artA.source = url
                                            }
                                        }
                                        function activateSlot(isA) {
                                            frontA = isA
                                            if (isA) pendingA = ""
                                            else pendingB = ""
                                            artClearTimer.restart()
                                        }
                                        Timer {
                                            id: artClearTimer
                                            interval: 320
                                            repeat: false
                                            onTriggered: {
                                                if (hoverArtFrame.frontA) {
                                                    if (hoverArtFrame.pendingB === "" && String(artB.source) !== "" && String(artB.source) !== String(artA.source)) artB.source = ""
                                                } else if (hoverArtFrame.pendingA === "" && String(artA.source) !== "" && String(artA.source) !== String(artB.source)) {
                                                    artA.source = ""
                                                }
                                            }
                                        }

                                        // Circular mask: Qt's Rectangle clip is rectangular,
                                        // so the spinning square artwork needs a real round mask.
                                        Rectangle {
                                            id: vinylMask
                                            anchors.fill: hoverArtFrame
                                            anchors.margins: 2
                                            radius: 60
                                            color: "black"
                                            visible: false
                                            layer.enabled: true
                                        }

                                        Item {
                                            id: vinylDisc
                                            anchors.fill: parent
                                            anchors.margins: 2
                                            rotation: root.vinylAngle

                                            Item {
                                                id: vinylContent
                                                anchors.fill: parent
                                                visible: false

                                                Rectangle {
                                                    id: artFallback
                                                    anchors.fill: parent
                                                    visible: opacity > 0.001
                                                    opacity: hoverArtFrame.frontReady ? 0 : 1
                                                    Behavior on opacity { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                                                    gradient: Gradient {
                                                        GradientStop { position: 0.0; color: Qt.rgba(root.cAccent.r, root.cAccent.g, root.cAccent.b, 0.42) }
                                                        GradientStop { position: 0.55; color: Qt.rgba(root.cAccent.r, root.cAccent.g, root.cAccent.b, 0.18) }
                                                        GradientStop { position: 1.0; color: Qt.rgba(0.08, 0.08, 0.10, 0.6) }
                                                    }
                                                    Text {
                                                        anchors.centerIn: parent
                                                        text: "󰎈"
                                                        color: root.cAccent
                                                        font.pixelSize: 40
                                                        font.family: "JetBrainsMono Nerd Font"
                                                    }
                                                }

                                                Image {
                                                    id: artA
                                                    anchors.fill: parent
                                                    fillMode: Image.PreserveAspectCrop
                                                    asynchronous: true
                                                    cache: false
                                                    source: ""
                                                    opacity: (hoverArtFrame.frontA && status === Image.Ready) ? 1 : 0
                                                    Behavior on opacity { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                                                    onStatusChanged: {
                                                        if (status === Image.Ready && !hoverArtFrame.frontA && hoverArtFrame.pendingA === String(source) && hoverArtFrame.artUrl === String(source))
                                                            hoverArtFrame.activateSlot(true)
                                                    }
                                                }

                                                Image {
                                                    id: artB
                                                    anchors.fill: parent
                                                    fillMode: Image.PreserveAspectCrop
                                                    asynchronous: true
                                                    cache: false
                                                    source: ""
                                                    opacity: (hoverArtFrame.frontA || status !== Image.Ready) ? 0 : 1
                                                    Behavior on opacity { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                                                    onStatusChanged: {
                                                        if (status === Image.Ready && hoverArtFrame.frontA && hoverArtFrame.pendingB === String(source) && hoverArtFrame.artUrl === String(source))
                                                            hoverArtFrame.activateSlot(false)
                                                    }
                                                }

                                                // Faint vinyl grooves.
                                                Canvas {
                                                    anchors.fill: parent
                                                    antialiasing: true
                                                    onPaint: {
                                                        var ctx = getContext("2d")
                                                        ctx.reset()
                                                        var c = width / 2
                                                        ctx.lineWidth = 1
                                                        var radii = [57, 52, 47, 41, 34, 25]
                                                        for (var i = 0; i < radii.length; i++) {
                                                            ctx.strokeStyle = "rgba(255,255,255," + (0.04 + i * 0.004) + ")"
                                                            ctx.beginPath()
                                                            ctx.arc(c, c, radii[i], 0, Math.PI * 2)
                                                            ctx.stroke()
                                                        }
                                                    }
                                                    Component.onCompleted: requestPaint()
                                                }
                                            }

                                            MultiEffect {
                                                anchors.fill: parent
                                                source: vinylContent
                                                maskEnabled: true
                                                maskSource: vinylMask
                                            }
                                        }

                                        // Static glass highlight over the spinning record.
                                        Rectangle {
                                            anchors.fill: parent
                                            anchors.margins: 2
                                            radius: 60
                                            color: "transparent"
                                            gradient: Gradient {
                                                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.10) }
                                                GradientStop { position: 0.30; color: Qt.rgba(1, 1, 1, 0.0) }
                                                GradientStop { position: 0.75; color: Qt.rgba(0, 0, 0, 0.0) }
                                                GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.18) }
                                            }
                                        }
                                        Rectangle {
                                            anchors.fill: parent
                                            anchors.margins: 2
                                            radius: 60
                                            color: "transparent"
                                            border.width: 1
                                            border.color: Qt.rgba(1, 1, 1, 0.14)
                                        }
                                    }

                                    // Center spindle hole.
                                    Rectangle {
                                        anchors.centerIn: parent
                                        width: 12; height: 12; radius: 6
                                        color: root.cInk
                                        border.width: 1
                                        border.color: root.cAccentLine
                                    }
                                    Rectangle {
                                        anchors.centerIn: parent
                                        width: 4; height: 4; radius: 2
                                        color: root.cWell
                                    }
                                }

                                // Track info, scrubber, transport
                                Column {
                                    id: deckInfo
                                    width: 318
                                    height: 144
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 0

                                    RowLayout {
                                        width: parent.width
                                        height: 14
                                        spacing: 6
                                        Rectangle { width: 6; height: 6; radius: 3; color: root.cAccent }
                                        Text {
                                            text: root.activePlayer && root.activePlayer.identity ? String(root.activePlayer.identity).toUpperCase() : "NOW PLAYING"
                                            color: root.cAccent
                                            font.pixelSize: 9
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.bold: true
                                            font.letterSpacing: 1.2
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }
                                        Text {
                                            text: root.mediaPlaying ? "PLAYING" : "PAUSED"
                                            color: root.cTextFaint
                                            font.pixelSize: 8
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.letterSpacing: 1.0
                                        }
                                    }

                                    Item { width: 1; height: 7 }

                                    Text {
                                        id: deckTitle
                                        property real reveal: 1
                                        width: parent.width
                                        text: root.mediaTitle !== "" ? root.mediaTitle : "Playing"
                                        color: root.cText
                                        font.pixelSize: 18
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.weight: Font.DemiBold
                                        elide: Text.ElideRight
                                        maximumLineCount: 1
                                        opacity: reveal
                                        transform: Translate { y: (1 - deckTitle.reveal) * 6 }
                                        SequentialAnimation {
                                            id: deckTitleAnim
                                            NumberAnimation { target: deckTitle; property: "reveal"; from: 0; to: 1; duration: 300; easing.type: Easing.OutQuint }
                                        }
                                    }
                                    Item { width: 1; height: 3 }
                                    Text {
                                        id: deckArtist
                                        property real reveal: 1
                                        width: parent.width
                                        text: root.mediaArtist !== "" ? root.mediaArtist : "Unknown artist"
                                        color: root.cTextMuted
                                        font.pixelSize: 11
                                        font.family: "JetBrainsMono Nerd Font"
                                        elide: Text.ElideRight
                                        maximumLineCount: 1
                                        opacity: reveal
                                        transform: Translate { y: (1 - deckArtist.reveal) * 6 }
                                        SequentialAnimation {
                                            id: deckArtistAnim
                                            NumberAnimation { target: deckArtist; property: "reveal"; from: 0; to: 1; duration: 320; easing.type: Easing.OutQuint }
                                        }
                                    }
                                    Connections {
                                        target: root
                                        function onTitlePulseChanged() { deckTitleAnim.restart() }
                                        function onArtistPulseChanged() { deckArtistAnim.restart() }
                                    }

                                    Item { width: 1; height: 12 }

                                    // Scrubber
                                    Row {
                                        width: parent.width
                                        height: 16
                                        spacing: 8
                                        Text {
                                            width: 32
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: root.mediaTime((deckScrub.previewFrac >= 0 ? deckScrub.previewFrac : root.mediaProgress) * root.mediaLength)
                                            color: root.cTextDim
                                            font.pixelSize: 9
                                            font.family: "JetBrainsMono Nerd Font"
                                        }
                                        Item {
                                            width: parent.width - 32 - 32 - 16
                                            height: 16
                                            anchors.verticalCenter: parent.verticalCenter

                                            Rectangle {
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: parent.width; height: 5; radius: 2.5
                                                color: Qt.rgba(1, 1, 1, 0.13)
                                            }
                                            Rectangle {
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: parent.width * (deckScrub.previewFrac >= 0 ? deckScrub.previewFrac : root.mediaProgress)
                                                height: 5; radius: 2.5
                                                color: root.cAccent
                                                Behavior on width {
                                                    enabled: deckScrub.previewFrac < 0
                                                    NumberAnimation { duration: 420; easing.type: Easing.Linear }
                                                }
                                            }
                                            Rectangle {
                                                width: 11; height: 11; radius: 5.5
                                                color: root.cText
                                                border.width: 2
                                                border.color: root.cAccent
                                                anchors.verticalCenter: parent.verticalCenter
                                                x: Math.max(0, Math.min(parent.width - width, parent.width * (deckScrub.previewFrac >= 0 ? deckScrub.previewFrac : root.mediaProgress) - width / 2))
                                                Behavior on x {
                                                    enabled: deckScrub.previewFrac < 0
                                                    NumberAnimation { duration: 420; easing.type: Easing.Linear }
                                                }
                                            }
                                            MouseArea {
                                                id: deckScrub
                                                anchors.fill: parent
                                                property real previewFrac: -1
                                                enabled: root.activePlayer && root.activePlayer.canSeek && root.mediaLength > 0
                                                hoverEnabled: true
                                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                                function fracAt(x) { return Math.max(0, Math.min(1, x / width)) }
                                                onPressed: (mouse) => previewFrac = fracAt(mouse.x)
                                                onPositionChanged: (mouse) => { if (pressed) previewFrac = fracAt(mouse.x) }
                                                onReleased: (mouse) => { if (previewFrac >= 0) { root.seekMediaTo(previewFrac); previewFrac = -1 } }
                                                onCanceled: previewFrac = -1
                                            }
                                        }
                                        Text {
                                            width: 32
                                            horizontalAlignment: Text.AlignRight
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: root.mediaTime(root.mediaLength)
                                            color: root.cTextFaint
                                            font.pixelSize: 9
                                            font.family: "JetBrainsMono Nerd Font"
                                        }
                                    }

                                    Item { width: 1; height: 9 }

                                    // Transport row
                                    Item {
                                        width: parent.width
                                        height: 44

                                        Row {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            anchors.verticalCenter: parent.verticalCenter
                                            spacing: 10

                                            Rectangle {
                                                width: 32; height: 32; radius: 11
                                                anchors.verticalCenter: parent.verticalCenter
                                                color: prevMa.containsMouse ? root.cHover : "transparent"
                                                scale: prevMa.pressed ? 0.9 : 1
                                                Behavior on color { ColorAnimation { duration: 100 } }
                                                Behavior on scale { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
                                                Text {
                                                    anchors.centerIn: parent
                                                    text: "󰒮"
                                                    color: prevMa.containsMouse ? root.cAccent : root.cTextDim
                                                    font.pixelSize: 17
                                                    font.family: "JetBrainsMono Nerd Font"
                                                }
                                                MouseArea {
                                                    id: prevMa
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    enabled: root.activePlayer && root.activePlayer.canGoPrevious
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: if (root.activePlayer && root.activePlayer.canGoPrevious) root.activePlayer.previous()
                                                }
                                            }

                                            Rectangle {
                                                width: 44; height: 44; radius: 22
                                                anchors.verticalCenter: parent.verticalCenter
                                                color: playMa.containsMouse ? Qt.lighter(root.cAccent, 1.12) : root.cAccent
                                                scale: playMa.pressed ? 0.93 : (playMa.containsMouse ? 1.05 : 1)
                                                Behavior on color { ColorAnimation { duration: 120 } }
                                                Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                                                Text {
                                                    anchors.centerIn: parent
                                                    text: root.mediaPlaying ? "󰏤" : "󰐊"
                                                    color: root.cInk
                                                    font.pixelSize: 21
                                                    font.family: "JetBrainsMono Nerd Font"
                                                }
                                                MouseArea {
                                                    id: playMa
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    enabled: root.activePlayer && root.activePlayer.canTogglePlaying
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: if (root.activePlayer && root.activePlayer.canTogglePlaying) root.activePlayer.togglePlaying()
                                                }
                                            }

                                            Rectangle {
                                                width: 32; height: 32; radius: 11
                                                anchors.verticalCenter: parent.verticalCenter
                                                color: nextMa.containsMouse ? root.cHover : "transparent"
                                                scale: nextMa.pressed ? 0.9 : 1
                                                Behavior on color { ColorAnimation { duration: 100 } }
                                                Behavior on scale { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
                                                Text {
                                                    anchors.centerIn: parent
                                                    text: "󰒭"
                                                    color: nextMa.containsMouse ? root.cAccent : root.cTextDim
                                                    font.pixelSize: 17
                                                    font.family: "JetBrainsMono Nerd Font"
                                                }
                                                MouseArea {
                                                    id: nextMa
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    enabled: root.activePlayer && root.activePlayer.canGoNext
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: if (root.activePlayer && root.activePlayer.canGoNext) root.activePlayer.next()
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                        }
                    }


                }

                Item {
                    id: compactLayer
                    anchors.fill: parent
                    readonly property real badgeWidth: compactBadgeRow.badgeWidth

                    Text {
                        id: clockLabel
                        visible: opacity > 0.01
                        opacity: (!root.hoverExpanded && !root.panelOpen && !root.osdMode) ? 1 : 0
                        text: root.clockText
                        color: root.cText
                        font.pixelSize: 13
                        font.family: "JetBrainsMono Nerd Font"
                        font.bold: true
                        x: {
                            var badges = compactLayer.badgeWidth
                            if (root.mediaPlaying)
                                return compactMediaRow.x + compactMediaRow.implicitWidth + 8 + badges
                            var extra = (root.hasBattery && root.batteryCharging) ? (6 + chargingBolt.implicitWidth) : 0
                            return (parent.width - implicitWidth - extra + badges) / 2
                        }
                        y: (parent.height - implicitHeight) / 2
                        Behavior on opacity { NumberAnimation { duration: root.morphFadeDuration; easing.type: Easing.OutCubic } }
                    }
                    Row {
                        id: compactBadgeRow
                        readonly property real badgeWidth: {
                            var w = 0
                            if (root.passwordlessSudo) w += sudoCompactGlyph.implicitWidth + root.compactBadgeGap
                            if (root.caffeineActive) w += caffeineCompactGlyph.implicitWidth + root.compactBadgeGap
                            return w
                        }
                        visible: opacity > 0.01
                        opacity: ((root.passwordlessSudo || root.caffeineActive) && !root.hoverExpanded && !root.panelOpen && !root.osdMode) ? 1 : 0
                        spacing: root.compactBadgeGap
                        x: clockLabel.x - implicitWidth - root.compactBadgeGap
                        y: (parent.height - implicitHeight) / 2
                        Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

                        Text {
                            id: sudoCompactGlyph
                            visible: root.passwordlessSudo
                            text: root.sudoIcon
                            color: root.cAccent
                            font.pixelSize: 12
                            font.family: "JetBrainsMono Nerd Font"
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Text {
                            id: caffeineCompactGlyph
                            visible: root.caffeineActive
                            text: root.caffeineIcon
                            color: root.cAccent
                            font.pixelSize: 12
                            font.family: "JetBrainsMono Nerd Font"
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                    // Compact media indicator (when playing, not hovered)
                    Row {
                        id: compactMediaRow
                        visible: opacity > 0.01
                        opacity: (root.mediaPlaying && !root.hoverExpanded && !root.panelOpen && !root.osdMode) ? 1 : 0
                        spacing: 6
                        x: {
                            if (!root.mediaPlaying) return 12
                            var extra = (root.hasBattery && root.batteryCharging) ? (6 + chargingBolt.implicitWidth) : 0
                            var payload = implicitWidth + 8 + compactLayer.badgeWidth + clockLabel.implicitWidth + extra
                            return (compactLayer.width - payload) / 2
                        }
                        y: (parent.height - implicitHeight) / 2
                        Behavior on opacity { NumberAnimation { duration: root.morphFadeDuration; easing.type: Easing.OutCubic } }

                        // Compact equalizer — five gradient capsules with desynced wave motion.
                        Item {
                            width: 24
                            height: 18
                            Row {
                                anchors.centerIn: parent
                                spacing: 3
                                height: 16
                                Repeater {
                                    model: [0, 1, 2, 3, 4]
                                    delegate: Item {
                                        required property int modelData
                                        width: 2.5
                                        height: 16
                                        Rectangle {
                                            width: parent.width
                                            radius: 1.25
                                            anchors.bottom: parent.bottom
                                            height: root.eqHeight(modelData)
                                            opacity: root.mediaPlaying ? 1 : 0.45
                                            gradient: Gradient {
                                                GradientStop { position: 0.0; color: root.cAccent }
                                                GradientStop { position: 1.0; color: Qt.rgba(root.cAccent.r, root.cAccent.g, root.cAccent.b, 0.45) }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        Item {
                            id: mediaTitleBox
                            width: 124
                            height: 18
                            clip: true
                            property real overflow: Math.max(0, mediaTitleText.implicitWidth - width)
                            onOverflowChanged: root.marqueeEpoch = root.fxTime
                            Text {
                                id: mediaTitleText
                                text: root.mediaTitle !== "" ? root.mediaTitle : "Playing"
                                color: root.cTextDim
                                font.pixelSize: 11
                                font.family: "JetBrainsMono Nerd Font"
                                anchors.verticalCenter: parent.verticalCenter
                                x: root.marqueeX(mediaTitleBox.overflow)
                            }
                        }
                    }


                    Text {
                        id: chargingBolt
                        visible: opacity > 0.01
                        opacity: (!root.hoverExpanded && root.hasBattery && root.batteryCharging && !root.panelOpen && !root.osdMode) ? 1 : 0
                        text: ""
                        color: root.cSuccess
                        font.pixelSize: 13
                        font.family: "JetBrainsMono Nerd Font"
                        anchors.left: clockLabel.right
                        anchors.leftMargin: 6
                        anchors.verticalCenter: clockLabel.verticalCenter
                        Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                    }


                }
            }
            Row {
                id: workspaceGlyphRow
                anchors.horizontalCenter: parent.horizontalCenter
                y: root.hoverExpanded ? (root.expandedContentTop + root.ringSize + (root.mediaActive ? root.mediaGap + root.mediaCardHeight : 0) + 4) : (root.compactStatusTop + root.compactStatusHeight - 1.5)
                height: 5
                spacing: 4
                opacity: (!root.panelOpen && !root.osdMode && !(root.mediaPlaying && !root.hoverExpanded) && Hyprland.workspaces.values.length > 0) ? 1 : 0
                visible: opacity > 0.01
                Behavior on opacity { NumberAnimation { duration: root.morphFadeDuration; easing.type: Easing.OutCubic } }
                Behavior on y { NumberAnimation { duration: root.morphDuration; easing.type: root.morphEase } }
                Repeater {
                    model: Hyprland.workspaces
                    delegate: Rectangle {
                        id: workspaceGlyph
                        required property var modelData
                        anchors.verticalCenter: parent.verticalCenter
                        width: modelData.focused ? 18 : 5
                        height: 5
                        radius: 2.5
                        color: modelData.focused ? root.cAccent : root.cTextFaint
                        scale: 1
                        Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                        Behavior on color { ColorAnimation { duration: 150 } }
                        SequentialAnimation {
                            id: workspacePulse
                            NumberAnimation { target: workspaceGlyph; property: "scale"; to: 1.4; duration: 110; easing.type: Easing.OutCubic }
                            NumberAnimation { target: workspaceGlyph; property: "scale"; to: 1; duration: 180; easing.type: Easing.OutCubic }
                        }
                        Connections {
                            target: modelData
                            function onFocusedChanged() { if (modelData.focused) workspacePulse.restart() }
                        }
                    }
                }
            }
            // Inset playback progress capsule, safely inside the pill's rounded border.
            Item {
                id: mediaProgressBar
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                anchors.bottomMargin: 3
                height: 2.5
                visible: root.mediaPlaying && !root.panelOpen && !root.hoverExpanded && !root.osdMode
                Rectangle {
                    anchors.fill: parent
                    radius: 1.25
                    color: Qt.rgba(1, 1, 1, 0.12)
                }
                Rectangle {
                    height: parent.height
                    width: parent.width * root.mediaProgress
                    color: root.cAccent
                    radius: 1.25
                }
            }
            MouseArea {
                id: mediaSeekArea
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                anchors.bottomMargin: 1
                height: 10
                enabled: !root.hoverExpanded && root.mediaPlaying && !root.panelOpen && !root.osdMode && root.activePlayer && root.activePlayer.canSeek && root.mediaLength > 0
                hoverEnabled: enabled
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                acceptedButtons: Qt.LeftButton
                onClicked: (mouse) => root.seekMediaTo(mouse.x / width)
            }

            // Integrated OSD: volume/brightness takes over the pill briefly.
            Item {
                id: islandOsd
                anchors.fill: parent
                visible: root.osdVisible
                opacity: root.osdMode ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    spacing: 10
                    visible: !root.osdToastMode

                    Text {
                        id: osdIconText
                        text: root.osdIcon
                        color: root.cAccent
                        font.pixelSize: 17
                        font.family: "JetBrainsMono Nerd Font"
                        scale: 1
                        SequentialAnimation {
                            id: osdIconPulse
                            NumberAnimation { target: osdIconText; property: "scale"; from: 0.82; to: 1.12; duration: 120; easing.type: Easing.OutCubic }
                            NumberAnimation { target: osdIconText; property: "scale"; to: 1; duration: 140; easing.type: Easing.OutCubic }
                        }
                        Connections {
                            target: root
                            function onOsdPulseChanged() { osdIconPulse.restart() }
                        }
                    }
                    Text {
                        text: root.osdLabel
                        color: root.cTextDim
                        font.pixelSize: 12
                        font.family: "JetBrainsMono Nerd Font"
                        Layout.preferredWidth: 78
                        elide: Text.ElideRight
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 6
                        radius: 3
                        color: root.cSurfaceInset
                        border.width: 1
                        border.color: root.cBorder

                        Rectangle {
                            width: Math.max(0, (parent.width - 2) * Math.max(0, Math.min(1, root.osdValue / ((root.osdLabel.indexOf("Volume") !== -1 || root.osdLabel === "Muted") ? 150 : 100))))
                            height: parent.height - 2
                            anchors.left: parent.left
                            anchors.leftMargin: 1
                            anchors.verticalCenter: parent.verticalCenter
                            radius: 3
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0.0; color: Qt.darker(root.cAccent, 1.12) }
                                GradientStop { position: 1.0; color: root.cAccent }
                            }
                            Behavior on width { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                        }
                    }
                    Text {
                        text: root.osdValue + "%"
                        color: root.cText
                        font.pixelSize: 11
                        font.family: "JetBrainsMono Nerd Font"
                        font.weight: Font.DemiBold
                        Layout.preferredWidth: 34
                        horizontalAlignment: Text.AlignRight
                    }
                }

                Row {
                    anchors.centerIn: parent
                    spacing: 10
                    visible: root.osdToastMode

                    Text {
                        id: osdToastIconText
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.osdIcon
                        color: root.cAccent
                        font.pixelSize: 17
                        font.family: "JetBrainsMono Nerd Font"
                        scale: 1
                        SequentialAnimation {
                            id: osdToastPulse
                            NumberAnimation { target: osdToastIconText; property: "scale"; from: 0.82; to: 1.12; duration: 120; easing.type: Easing.OutCubic }
                            NumberAnimation { target: osdToastIconText; property: "scale"; to: 1; duration: 140; easing.type: Easing.OutCubic }
                        }
                        Connections {
                            target: root
                            function onOsdPulseChanged() { osdToastPulse.restart() }
                        }
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.osdLabel
                        color: root.cText
                        font.pixelSize: 12
                        font.family: "JetBrainsMono Nerd Font"
                        textFormat: Text.PlainText
                    }
                }
            }

            Loader {
                id: launcherLoader
                anchors.fill: parent
                active: root.launcherOpen
                sourceComponent: Component { Launcher { shellRoot: root } }
                onLoaded: item.focusPanel()
            }

            Loader {
                id: wallpaperLoader
                anchors.fill: parent
                active: root.wallpaperPickerOpen
                sourceComponent: Component { WallpaperPicker { shellRoot: root } }
                onLoaded: item.focusPanel()
            }

            Loader {
                id: powerLoader
                anchors.fill: parent
                active: root.powerOpen
                sourceComponent: Component { PowerMenu { shellRoot: root } }
                onLoaded: item.focusPanel()
            }

            Loader {
                id: keybindsLoader
                anchors.fill: parent
                active: root.keybindsOpen
                sourceComponent: Component { KeybindsPanel { shellRoot: root } }
                onLoaded: item.focusPanel()
            }

            Loader {
                id: polkitLoader
                anchors.fill: parent
                active: root.polkitOpen
                sourceComponent: Component { PolkitPrompt { shellRoot: root } }
                onLoaded: item.focusPanel()
            }

            Loader {
                id: settingsLoader
                anchors.fill: parent
                active: root.settingsOpen
                sourceComponent: Component { SettingsPanel { shellRoot: root } }
                onLoaded: item.focusPanel()
            }
        }
    }




    // Idle dim scrim: full-screen, input-transparent, never over the lock.
    PanelWindow {
        id: dimOverlay
        visible: root.idleDimmed && !root.sessionLocked
        anchors { top: true; left: true; right: true; bottom: true }
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        WlrLayershell.namespace: "orbit-dim"
        WlrLayershell.exclusionMode: ExclusionMode.Ignore
        mask: Region { x: 0; y: 0; width: 0; height: 0 }
        Rectangle {
            anchors.fill: parent
            color: "#000000"
            opacity: 0.55
        }
    }

    WlSessionLock {
        id: sessionLock
        locked: root.sessionLocked
        WlSessionLockSurface {
            color: "#08080c"
            LockScreen {
                anchors.fill: parent
                shellRoot: root
            }
        }
    }

    Component.onCompleted: {
        root.refreshStatusNow()
        root.refreshPasswordlessSudo()
        batteryStatusProc.running = true
        root.resetIdleMonitors()
    }

    Wallpaper {
        shellRoot: root
        wallpaperPath: root.wallpaperPath
    }

    NotificationsPopup {
        shellRoot: root
    }

    LazyLoader {
        active: root.deckMounted
        component: DeckPanel { shellRoot: root }
    }
}
