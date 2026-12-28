import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: keybindsCol
    required property var shellRoot
    anchors.fill: parent
    anchors.margins: 16
    spacing: 10
    visible: shellRoot.keybindsOpen
    opacity: keybindsShown ? 1 : 0
    property bool keybindsShown: false
    focus: shellRoot.keybindsOpen
    Keys.onEscapePressed: shellRoot.closeKeybinds()
    onVisibleChanged: {
        if (visible) { forceActiveFocus(); keybindsShowTimer.restart() }
        else { keybindsShown = false; keybindsShowTimer.stop() }
    }
    Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
    Timer { id: keybindsShowTimer; interval: 150; repeat: false; onTriggered: keybindsCol.keybindsShown = true }

    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        Text { text: "󰌌"; color: shellRoot.accentColor; font.pixelSize: 16; font.family: "JetBrainsMono Nerd Font" }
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
                    { keys: "Super + Shift + A", desc: "Open OpenCode" },
                    { keys: "Super + H", desc: "Toggle keybinds" },
                    { keys: "Super + Space", desc: "Toggle island visibility" },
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
