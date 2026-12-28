import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts

ShellRoot {
    id: root

    readonly property string homeDir: String(Quickshell.env("HOME") || "")
    readonly property string configHome: String(Quickshell.env("XDG_CONFIG_HOME") || (homeDir + "/.config"))
    readonly property string cacheHome: String(Quickshell.env("XDG_CACHE_HOME") || (homeDir + "/.cache"))

    property string wallpaperPath: ""
    property color accent: "#a6e3a1"
    readonly property color accentLine: Qt.rgba(accent.r, accent.g, accent.b, 0.45)
    readonly property color accentSoft: Qt.rgba(accent.r, accent.g, accent.b, 0.14)
    property string clockHour: Qt.formatDateTime(new Date(), "HH")
    property string clockMinute: Qt.formatDateTime(new Date(), "mm")
    property string clockDate: Qt.formatDateTime(new Date(), "dddd, MMM d")

    function applyWallpaperText(raw) {
        var p = String(raw || "").trim().split("\n")[0].trim()
        if (p !== root.wallpaperPath) root.wallpaperPath = p
    }

    function applyAccentText(raw) {
        var v = String(raw || "").trim().split("\n")[0].trim()
        if (/^#[0-9a-fA-F]{6}$/.test(v)) root.accent = v.toLowerCase()
    }

    // Single sources watched directly instead of polling with a shell process.
    FileView {
        id: wallpaperFile
        path: root.configHome + "/quickshell/wallpaper.txt"
        watchChanges: true
        blockLoading: true
        printErrors: false
        onFileChanged: reload()
        onTextChanged: root.applyWallpaperText(text())
        Component.onCompleted: root.applyWallpaperText(text())
    }

    FileView {
        id: accentFile
        path: root.cacheHome + "/orbit-shell/accent.txt"
        watchChanges: true
        blockLoading: true
        printErrors: false
        onFileChanged: reload()
        onTextChanged: root.applyAccentText(text())
        Component.onCompleted: root.applyAccentText(text())
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            var now = new Date()
            root.clockHour = Qt.formatDateTime(now, "HH")
            root.clockMinute = Qt.formatDateTime(now, "mm")
            root.clockDate = Qt.formatDateTime(now, "dddd, MMM d")
        }
    }

    // Wallpaper background
    PanelWindow {
        anchors { top: true; bottom: true; left: true; right: true }
        color: "#0f0f14"
        WlrLayershell.layer: WlrLayer.Background
        WlrLayershell.exclusionMode: ExclusionMode.Ignore
        exclusiveZone: -1

        Image {
            anchors.fill: parent
            source: root.wallpaperPath !== "" ? "file://" + root.wallpaperPath : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
            sourceSize.width: 1920
            visible: root.wallpaperPath !== ""
            opacity: status === Image.Ready ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        }

        // Glass vignette so the clock stays legible over any wallpaper.
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#66101016" }
                GradientStop { position: 0.34; color: "#00000000" }
                GradientStop { position: 0.68; color: "#00000000" }
                GradientStop { position: 1.0; color: "#88101016" }
            }
        }
    }

    // Desktop clock widget
    PanelWindow {
        id: clockWin
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Bottom
        WlrLayershell.exclusionMode: ExclusionMode.Ignore
        exclusiveZone: -1
        mask: Region { item: clockBlock }

        Item {
            id: clockBlock
            width: clockCol.implicitWidth
            height: clockCol.implicitHeight
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: -70

            // Soft accent halo behind the digits.
            Rectangle {
                anchors.centerIn: parent
                width: clockCol.width + 200
                height: 86
                radius: 48
                color: root.accent
                opacity: 0.05
            }

            Column {
                id: clockCol
                anchors.centerIn: parent
                spacing: 20

                RowLayout {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 8

                    Text {
                        text: root.clockHour
                        color: "#f2f2f6"
                        font.pixelSize: 118
                        font.family: "JetBrainsMono Nerd Font"
                        font.weight: Font.Thin
                        font.letterSpacing: -3
                        Layout.alignment: Qt.AlignBaseline
                    }
                    Text {
                        text: ":"
                        color: root.accent
                        opacity: 0.85
                        font.pixelSize: 104
                        font.family: "JetBrainsMono Nerd Font"
                        font.weight: Font.Thin
                        Layout.alignment: Qt.AlignBaseline
                    }
                    Text {
                        text: root.clockMinute
                        color: "#f2f2f6"
                        font.pixelSize: 118
                        font.family: "JetBrainsMono Nerd Font"
                        font.weight: Font.Thin
                        font.letterSpacing: -3
                        Layout.alignment: Qt.AlignBaseline
                    }
                }

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: dateRow.implicitWidth + 34
                    height: 40
                    radius: 20
                    color: Qt.rgba(0.08, 0.08, 0.10, 0.78)
                    border.width: 1
                    border.color: root.accentLine

                    RowLayout {
                        id: dateRow
                        anchors.centerIn: parent
                        spacing: 10

                        Rectangle {
                            width: 6
                            height: 6
                            radius: 3
                            color: root.accent
                        }
                        Text {
                            text: root.clockDate
                            color: "#c6c6d2"
                            font.pixelSize: 14
                            font.family: "JetBrainsMono Nerd Font"
                            font.weight: Font.Medium
                            font.letterSpacing: 1.2
                        }
                    }
                }
            }
        }
    }
}
