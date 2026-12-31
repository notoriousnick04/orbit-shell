import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: keybindsCol
    required property var shellRoot
    anchors.fill: parent
    anchors.margins: shellRoot.panelMarginWide
    spacing: shellRoot.keybindsPanelSpacing
    visible: shellRoot.keybindsOpen
    opacity: keybindsShown ? 1 : 0
    property bool keybindsShown: false
    focus: shellRoot.keybindsOpen
    function focusPanel() { forceActiveFocus() }
    Keys.onEscapePressed: shellRoot.closeKeybinds()
    Component.onCompleted: { if (visible) keybindsShown = true; focusPanel() }
    onVisibleChanged: {
        if (visible) focusPanel()
        else keybindsShown = false
    }
    Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

    RowLayout {
        Layout.fillWidth: true
        Layout.preferredHeight: shellRoot.keybindsHeaderHeight
        spacing: 10

        Rectangle {
            width: 28
            height: 28
            radius: 9
            color: shellRoot.cAccentSoft
            border.width: 1
            border.color: shellRoot.cAccentLine
            Text {
                anchors.centerIn: parent
                text: "󰌌"
                color: shellRoot.cAccent
                font.pixelSize: 14
                font.family: "JetBrainsMono Nerd Font"
            }
        }
        Text {
            text: "Keybinds"
            color: shellRoot.cText
            font.pixelSize: 16
            font.family: "JetBrainsMono Nerd Font"
            font.weight: Font.DemiBold
        }
        Item { Layout.fillWidth: true }
        Rectangle {
            width: escKey.implicitWidth + 16
            height: 24
            radius: 8
            color: shellRoot.cSurfaceInset
            border.width: 1
            border.color: shellRoot.cBorder
            Text {
                id: escKey
                anchors.centerIn: parent
                text: "Esc to close"
                color: shellRoot.cTextFaint
                font.pixelSize: 10
                font.family: "JetBrainsMono Nerd Font"
            }
        }
    }

    Rectangle { Layout.fillWidth: true; height: 1; color: shellRoot.cBorder }

    Flickable {
        Layout.fillWidth: true
        Layout.fillHeight: true
        contentHeight: kbList.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: kbList
            width: parent.width
            spacing: shellRoot.keybindsRowSpacing

            Repeater {
                model: [
                    { keys: "Super + Enter", desc: "Terminal (kitty)" },
                    { keys: "Super + Shift + Enter", desc: "Browser (default)" },
                    { keys: "Super + E", desc: "File manager" },
                    { keys: "Super (double tap)", desc: "Toggle launcher" },
                    { keys: "Super + Shift + W", desc: "Toggle wallpaper picker" },
                    { keys: "Super + Shift + S", desc: "Toggle settings" },
                    { keys: "Super + Shift + A", desc: "Open OpenCode" },
                    { keys: "Super + P", desc: "Cycle power profile" },
                    { keys: "Super + Shift + P", desc: "Toggle pseudo-tiling" },
                    { keys: "Super + T", desc: "Toggle touchpad" },
                    { keys: "Super + L", desc: "Lock session" },
                    { keys: "Super + C", desc: "Toggle caffeine mode" },
                    { keys: "Super + H", desc: "Toggle keybinds" },
                    { keys: "Super + Space", desc: "Toggle deck" },
                    { keys: "Super + Shift + Space", desc: "Toggle island visibility" },
                    { keys: "Super + W", desc: "Close window" },
                    { keys: "Super + F", desc: "Fullscreen" },
                    { keys: "Super + V", desc: "Toggle floating" },
                    { keys: "Super + J", desc: "Toggle split" },
                    { keys: "Super + Arrow Keys", desc: "Focus window" },
                    { keys: "Super + 1..0", desc: "Switch workspace" },
                    { keys: "Super + Shift + 1..0", desc: "Move window to workspace" },
                    { keys: "Super + Mouse Wheel", desc: "Workspace scroll" },
                    { keys: "Super + Mouse Drag (LMB)", desc: "Move window" },
                    { keys: "Super + Mouse Drag (RMB)", desc: "Resize window" },
                    { keys: "Super + M", desc: "Exit / shutdown menu" },
                    { keys: "Power Button", desc: "Toggle power menu" },
                    { keys: "XF86AudioRaiseVolume", desc: "Volume up" },
                    { keys: "XF86AudioLowerVolume", desc: "Volume down" },
                    { keys: "XF86AudioMute", desc: "Toggle mute" },
                    { keys: "XF86AudioMicMute", desc: "Toggle microphone mute" },
                    { keys: "XF86MonBrightnessUp", desc: "Brightness up" },
                    { keys: "XF86MonBrightnessDown", desc: "Brightness down" },
                    { keys: "XF86AudioNext/Play/Pause", desc: "Media controls" }
                ]
                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    width: kbList.width
                    height: shellRoot.keybindsRowHeight
                    radius: 10
                    color: index % 2 === 0 ? shellRoot.cSurfaceRaised : "transparent"

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 6
                        anchors.rightMargin: 8
                        spacing: 10

                        Rectangle {
                            Layout.preferredWidth: 220
                            Layout.preferredHeight: 24
                            radius: 8
                            color: shellRoot.cSurfaceInset
                            border.width: 1
                            border.color: shellRoot.cBorderStrong
                            Text {
                                anchors.centerIn: parent
                                text: modelData.keys
                                color: shellRoot.cText
                                font.pixelSize: 10
                                font.family: "JetBrainsMono Nerd Font"
                                font.weight: Font.DemiBold
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: modelData.desc
                            color: shellRoot.cTextDim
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
