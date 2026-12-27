import Quickshell
import QtQuick
import QtQuick.Layouts

PanelWindow {
    id: osdWin
    required property var shellRoot
    anchors { bottom: true; left: true; right: true }
    margins.bottom: 60
    exclusiveZone: 0
    color: "transparent"
    implicitHeight: 64
    visible: shellRoot.osdVisible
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

            Text { text: shellRoot.osdIcon; color: "#f0f0f2"; font.pixelSize: 16; font.family: "JetBrainsMono Nerd Font" }
            Text { text: shellRoot.osdLabel; color: "#d6d6db"; font.pixelSize: 12; font.family: "JetBrainsMono Nerd Font"; Layout.preferredWidth: 70 }
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 6
                radius: 3
                color: "#2a2a30"
                Rectangle {
                    width: parent.width * Math.max(0, Math.min(1, shellRoot.osdValue / (shellRoot.osdLabel.indexOf("Volume") !== -1 ? 150 : 100)))
                    height: parent.height
                    radius: 3
                    color: shellRoot.accentColor
                    Behavior on width { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                }
            }
            Text { text: shellRoot.osdValue + "%"; color: "#8a8a90"; font.pixelSize: 11; font.family: "JetBrainsMono Nerd Font"; Layout.preferredWidth: 34 }
        }
    }
}
