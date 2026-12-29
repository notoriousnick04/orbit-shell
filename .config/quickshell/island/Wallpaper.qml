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

    property bool frontA: true
    property string wallA: wallpaperPath
    property string wallB: ""
    property string pendingPath: ""

    function requestPath(path) {
        if (path === "") return
        var frontPath = frontA ? wallA : wallB
        if (path === frontPath) {
            if (frontA && wallB !== "") { wallB = ""; pendingPath = "" }
            else if (!frontA && wallA !== "") { wallA = ""; pendingPath = "" }
            return
        }
        if (frontA && wallB === path && imgB.status === Image.Ready) { activate(false); return }
        if (!frontA && wallA === path && imgA.status === Image.Ready) { activate(true); return }
        pendingPath = path
        if (frontA) wallB = path
        else wallA = path
    }
    function activate(isA) {
        frontA = isA
        pendingPath = ""
        releaseTimer.restart()
    }
    Timer {
        id: releaseTimer
        interval: 320
        repeat: false
        onTriggered: {
            if (wallpaperWin.frontA) {
                if (wallpaperWin.pendingPath !== wallpaperWin.wallB) wallpaperWin.wallB = ""
            } else if (wallpaperWin.pendingPath !== wallpaperWin.wallA) {
                wallpaperWin.wallA = ""
            }
        }
    }
    Connections {
        target: wallpaperWin
        function onWallpaperPathChanged() { wallpaperWin.requestPath(wallpaperWin.wallpaperPath) }
    }

    Image {
        id: imgA
        anchors.fill: parent
        source: wallpaperWin.wallA !== "" ? "file://" + wallpaperWin.wallA : ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: true
        sourceSize.width: 1920
        opacity: (wallpaperWin.frontA && status === Image.Ready) ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
        onStatusChanged: {
            if (status === Image.Ready && !wallpaperWin.frontA && wallpaperWin.wallA !== "" && wallpaperWin.pendingPath === wallpaperWin.wallA)
                wallpaperWin.activate(true)
        }
    }

    Image {
        id: imgB
        anchors.fill: parent
        source: wallpaperWin.wallB !== "" ? "file://" + wallpaperWin.wallB : ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: true
        sourceSize.width: 1920
        opacity: (!wallpaperWin.frontA && status === Image.Ready) ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
        onStatusChanged: {
            if (status === Image.Ready && wallpaperWin.frontA && wallpaperWin.wallB !== "" && wallpaperWin.pendingPath === wallpaperWin.wallB)
                wallpaperWin.activate(false)
        }
    }
}
