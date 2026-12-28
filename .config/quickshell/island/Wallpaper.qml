import Quickshell
import Quickshell.Wayland
import QtQuick

PanelWindow {
    id: wallpaperWin
    required property var shellRoot
    required property string wallpaperPath
    anchors { top: true; bottom: true; left: true; right: true }
    color: shellRoot.cWallpaperBase
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    exclusiveZone: -1

    property bool showA: true
    property string wallA: wallpaperPath
    property string wallB: ""

    Connections {
        target: wallpaperWin
        function onWallpaperPathChanged() {
            if (wallpaperWin.wallpaperPath === "") return
            if (wallpaperWin.showA) { wallpaperWin.wallB = wallpaperWin.wallpaperPath; wallpaperWin.showA = false }
            else { wallpaperWin.wallA = wallpaperWin.wallpaperPath; wallpaperWin.showA = true }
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
