import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

ShellRoot {
    id: root

    readonly property string homeDir: String(Quickshell.env("HOME") || "")
    readonly property string configHome: String(Quickshell.env("XDG_CONFIG_HOME") || (homeDir + "/.config"))

    function shellQuote(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'" }

    property string wallpaperPath: ""
    property string clockTime: Qt.formatDateTime(new Date(), "HH:mm")
    property string clockDate: Qt.formatDateTime(new Date(), "dddd, MMM d")

    Process {
        id: loadSavedWallpaper
        command: ["sh", "-c", "cat " + shellQuote(configHome + "/quickshell/wallpaper.txt") + " 2>/dev/null"]
        stdout: SplitParser {
            onRead: function(line) {
                var p = line.trim()
                if (p !== "") root.wallpaperPath = p
            }
        }
        Component.onCompleted: running = true
    }

    // Poll for wallpaper changes (picker writes wallpaper.txt)
    Timer {
        interval: 3000
        running: true
        repeat: true
        onTriggered: loadSavedWallpaper.running = true
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            var now = new Date()
            root.clockTime = Qt.formatDateTime(now, "HH:mm")
            root.clockDate = Qt.formatDateTime(now, "dddd, MMM d")
        }
    }

    // Wallpaper background
    PanelWindow {
        anchors { top: true; bottom: true; left: true; right: true }
        color: "#111116"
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
            anchors.verticalCenterOffset: -60

            Column {
                id: clockCol
                anchors.centerIn: parent
                spacing: 6

                Text {
                    text: root.clockTime
                    color: "#f5f5f7"
                    font.pixelSize: 96
                    font.family: "JetBrainsMono Nerd Font"
                    font.bold: true
                    x: (clockCol.width - width) / 2
                }

                Text {
                    text: root.clockDate
                    color: "#cfcfd5"
                    font.pixelSize: 22
                    font.family: "JetBrainsMono Nerd Font"
                    x: (clockCol.width - width) / 2
                }
            }
        }
    }
}
