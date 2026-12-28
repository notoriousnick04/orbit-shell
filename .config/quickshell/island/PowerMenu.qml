import QtQuick
import QtQuick.Layouts

Column {
    id: powerCol
    required property var shellRoot
    anchors.fill: parent
    anchors.margins: shellRoot.panelMarginWide
    spacing: shellRoot.powerPanelSpacing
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
    Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
    Timer { id: powerShowTimer; interval: 150; repeat: false; onTriggered: powerCol.powerShown = true }

    RowLayout {
        width: parent.width
        spacing: 8

        Rectangle {
            width: 28
            height: 28
            radius: 9
            color: shellRoot.cAccentSoft
            border.width: 1
            border.color: shellRoot.cAccentLine
            Text {
                anchors.centerIn: parent
                text: "⏻"
                color: shellRoot.cAccent
                font.pixelSize: 14
                font.family: "JetBrainsMono Nerd Font"
            }
        }
        Text {
            text: "Power"
            color: shellRoot.cText
            font.pixelSize: 16
            font.family: "JetBrainsMono Nerd Font"
            font.weight: Font.DemiBold
        }
        Item { Layout.fillWidth: true }
        Rectangle {
            width: escHint.implicitWidth + 16
            height: 24
            radius: 8
            color: shellRoot.cSurfaceInset
            border.width: 1
            border.color: shellRoot.cBorder
            Text {
                id: escHint
                anchors.centerIn: parent
                text: "Esc to close"
                color: shellRoot.cTextFaint
                font.pixelSize: 10
                font.family: "JetBrainsMono Nerd Font"
            }
        }
    }

    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: shellRoot.powerActionSpacing
        Repeater {
            model: powerCol.actions
            delegate: Rectangle {
                required property var modelData
                required property int index
                width: shellRoot.powerActionWidth
                height: shellRoot.powerActionHeight
                radius: 16
                color: powerCol.powerIndex === index ? shellRoot.cAccentSoft
                     : (powerMa.containsMouse ? shellRoot.cHover : shellRoot.cSurfaceRaised)
                border.width: 1
                border.color: powerCol.powerIndex === index ? shellRoot.cAccentLine : shellRoot.cBorder
                Behavior on color { ColorAnimation { duration: 120 } }
                Behavior on border.color { ColorAnimation { duration: 120 } }

                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.05) }
                        GradientStop { position: 0.45; color: Qt.rgba(1, 1, 1, 0) }
                    }
                }

                Column {
                    anchors.centerIn: parent
                    spacing: 7
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: modelData.icon
                        color: powerCol.powerIndex === index ? shellRoot.cAccent : shellRoot.cTextDim
                        font.pixelSize: 19
                        font.family: "JetBrainsMono Nerd Font"
                        Behavior on color { ColorAnimation { duration: 120 } }
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: modelData.label
                        color: powerCol.powerIndex === index ? shellRoot.cText : shellRoot.cTextMuted
                        font.pixelSize: 11
                        font.family: "JetBrainsMono Nerd Font"
                        font.weight: powerCol.powerIndex === index ? Font.DemiBold : Font.Normal
                    }
                }
                MouseArea {
                    id: powerMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onEntered: powerCol.powerIndex = index
                    onClicked: { shellRoot.runCmd(modelData.cmd); shellRoot.closePowerMenu() }
                }
            }
        }
    }
}
