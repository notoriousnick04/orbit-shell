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

    RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 7

        Flickable {
            id: kbFlick
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: width
            contentHeight: kbList.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: kbList
                width: kbFlick.width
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
                    { keys: "Super + M", desc: "Exit / shutdown menu" },
                    { keys: "Power Button", desc: "Toggle power menu" }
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

    // Slim scrollbar: track appears only when the list overflows, thumb is draggable.
    Rectangle {
        id: kbScrollTrack
        visible: kbFlick.contentHeight > kbFlick.height
        Layout.preferredWidth: 5
        Layout.fillHeight: true
        radius: width / 2
        color: shellRoot.cSurfaceInset
        opacity: (kbFlick.moving || kbFlick.flicking || kbScrollInput.containsMouse) ? 1 : 0.85
        Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

        Rectangle {
            id: kbScrollThumb
            width: parent.width
            radius: width / 2
            height: Math.max(28, kbScrollTrack.height * kbFlick.height / Math.max(1, kbFlick.contentHeight))
            y: {
                var maxY = Math.max(1, kbFlick.contentHeight - kbFlick.height)
                var travel = Math.max(0, kbScrollTrack.height - height)
                return travel * Math.max(0, Math.min(1, kbFlick.contentY / maxY))
            }
            color: kbScrollInput.containsMouse ? shellRoot.cAccent : shellRoot.cAccentLine
            Behavior on color { ColorAnimation { duration: 120 } }

            MouseArea {
                id: kbScrollInput
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton
                cursorShape: Qt.PointingHandCursor
                function scrollToY(mouseY) {
                    var travel = Math.max(0, kbScrollTrack.height - kbScrollThumb.height)
                    var maxY = Math.max(0, kbFlick.contentHeight - kbFlick.height)
                    if (travel <= 0 || maxY <= 0) return
                    var target = Math.max(0, Math.min(travel, mouseY - kbScrollThumb.height / 2))
                    kbFlick.contentY = target / travel * maxY
                }
                onPressed: (mouse) => scrollToY(mouse.y)
                onPositionChanged: (mouse) => { if (pressed) scrollToY(mouse.y) }
            }
        }
    }
    }
}
