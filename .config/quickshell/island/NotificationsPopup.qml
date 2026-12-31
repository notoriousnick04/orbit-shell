import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts

PanelWindow {
    id: notifWin
    required property var shellRoot
    anchors { top: true; right: true }
    margins.top: shellRoot.notchGap
    margins.right: shellRoot.notchGap
    exclusiveZone: 0
    color: "transparent"
    implicitWidth: 348
    implicitHeight: Math.max(1, notifCol.implicitHeight)
    visible: shellRoot.notificationCount > 0
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    mask: Region { item: notifCol }

    Flickable {
        anchors.fill: parent
        contentWidth: width
        contentHeight: Math.max(height, notifCol.implicitHeight)
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: notifCol
            width: parent.width
            spacing: 8

            Repeater {
                model: shellRoot.notificationModel
                delegate: Item {
                    id: notifItem
                    width: notifCol.width
                    height: leaving ? 0 : card.height
                    clip: true
                    opacity: presence
                    property real presence: 0
                    property bool leavingRole: leaving
                    Behavior on height { NumberAnimation { duration: 200; easing.type: Easing.InCubic } }
                    Behavior on presence { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    transform: Translate { x: (1 - notifItem.presence) * 18 }
                    Component.onCompleted: presence = 1
                    onLeavingRoleChanged: if (leavingRole) presence = 0

                    Rectangle {
                        id: card
                        width: parent.width
                        height: contentCol.implicitHeight + 26
                        radius: 0
                        topLeftRadius: 16
                        topRightRadius: index === 0 ? 0 : 16
                        bottomLeftRadius: 16
                        bottomRightRadius: 16
                        color: shellRoot.cSurfaceRaised
                        border.color: shellRoot.cBorder
                        border.width: 1
                        clip: true

                        Rectangle {
                            anchors.fill: parent
                            radius: 0
                            topLeftRadius: parent.topLeftRadius
                            topRightRadius: parent.topRightRadius
                            bottomLeftRadius: parent.bottomLeftRadius
                            bottomRightRadius: parent.bottomRightRadius
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.05) }
                                GradientStop { position: 0.4; color: Qt.rgba(1, 1, 1, 0) }
                            }
                        }

                        Rectangle {
                            anchors.left: parent.left
                            anchors.leftMargin: 8
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            anchors.topMargin: 12
                            anchors.bottomMargin: 12
                            width: 3
                            radius: 1.5
                            color: shellRoot.cAccent
                        }

                        Column {
                            id: contentCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.leftMargin: 22
                            anchors.rightMargin: 14
                            anchors.topMargin: 13
                            spacing: 6

                            Row {
                                width: parent.width
                                spacing: 8

                                Rectangle {
                                    width: 22
                                    height: 22
                                    radius: 7
                                    color: shellRoot.cAccentSoft
                                    border.width: 1
                                    border.color: shellRoot.cAccentLine
                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰂚"
                                        color: shellRoot.cAccent
                                        font.pixelSize: 11
                                        font.family: "JetBrainsMono Nerd Font"
                                    }
                                }
                                Text {
                                    text: appName || "Notification"
                                    color: shellRoot.cTextMuted
                                    font.pixelSize: 10
                                    font.family: "JetBrainsMono Nerd Font"
                                    elide: Text.ElideRight
                                    width: parent.width - 30
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }
                            Text {
                                width: parent.width
                                text: summary || ""
                                color: shellRoot.cText
                                font.pixelSize: 12
                                font.family: "JetBrainsMono Nerd Font"
                                font.weight: Font.DemiBold
                                wrapMode: Text.WordWrap
                                visible: text !== ""
                            }
                            Text {
                                width: parent.width
                                text: body || ""
                                color: shellRoot.cTextDim
                                font.pixelSize: 11
                                font.family: "JetBrainsMono Nerd Font"
                                wrapMode: Text.WordWrap
                                visible: text !== ""
                            }
                        }
                    }
                }
            }
        }
    }
}
