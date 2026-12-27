import QtQuick
import QtQuick.Layouts

Column {
    id: powerCol
    required property var shellRoot
    anchors.fill: parent
    anchors.margins: 16
    spacing: 12
    visible: shellRoot.powerOpen
    opacity: powerShown ? 1 : 0
    property bool powerShown: false
    property int powerIndex: 0
    property var actions: [
        { label: "Suspend", icon: "󰤄", cmd: "systemctl suspend" },
        { label: "Reboot", icon: "󰜉", cmd: "systemctl reboot" },
        { label: "Shutdown", icon: "⏻", cmd: "systemctl poweroff" },
        { label: "Logout", icon: "󰍃", cmd: "hyprctl dispatch 'hl.dsp.exit()'" }
    ]
    focus: shellRoot.powerOpen
    Keys.onEscapePressed: shellRoot.closePowerMenu()
    Keys.onLeftPressed: powerIndex = Math.max(0, powerIndex - 1)
    Keys.onRightPressed: powerIndex = Math.min(actions.length - 1, powerIndex + 1)
    Keys.onReturnPressed: { shellRoot.runCmd(actions[powerIndex].cmd); shellRoot.closePowerMenu() }
    onVisibleChanged: {
        if (visible) { forceActiveFocus(); powerShowTimer.restart(); powerIndex = 0 }
        else { powerShown = false; powerShowTimer.stop() }
    }
    Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
    Timer { id: powerShowTimer; interval: 150; repeat: false; onTriggered: powerCol.powerShown = true }

    RowLayout {
        width: parent.width
        spacing: 8
        Text { text: "⏻"; color: shellRoot.accentColor; font.pixelSize: 16; font.family: "JetBrainsMono Nerd Font" }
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
                border.color: powerCol.powerIndex === index ? shellRoot.accentColor : "#2f2f36"
                Column {
                    anchors.centerIn: parent
                    spacing: 6
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.icon; color: powerCol.powerIndex === index ? shellRoot.accentColor : "#e6e6ea"; font.pixelSize: 18; font.family: "JetBrainsMono Nerd Font" }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.label; color: "#d6d6db"; font.pixelSize: 11; font.family: "JetBrainsMono Nerd Font" }
                }
                MouseArea {
                    id: powerMa
                    anchors.fill: parent
                    hoverEnabled: true
                    onEntered: powerCol.powerIndex = index
                    onClicked: { shellRoot.runCmd(modelData.cmd); shellRoot.closePowerMenu() }
                }
            }
        }
    }
}
