import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts

PanelWindow {
    id: notifWin
    required property var shellRoot
    anchors { top: true; right: true }
    margins.top: 16
    margins.right: 16
    exclusiveZone: 0
    color: "transparent"
    implicitWidth: 348
    implicitHeight: Math.max(1, notifCol.implicitHeight)
    visible: shellRoot.notifications.length > 0
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    mask: Region { item: notifCol }

    Flickable {
        Layout.fillWidth: true
        Layout.fillHeight: true
        contentHeight: notifCol.childrenRect ? notifCol.childrenRect.height : notifCol.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: notifCol
            width: 348
            spacing: 8

            Repeater {
                model: shellRoot.notifications
                delegate: Rectangle {
                    required property var modelData
                    width: 348
                    radius: 16
                    color: shellRoot.cSurfaceRaised
                    border.color: shellRoot.cBorder
                    border.width: 1
                    implicitHeight: contentCol.implicitHeight + 26
                    clip: true

                    Rectangle {
                        anchors.fill: parent
                        radius: parent.radius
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
                                text: modelData.appName || "Notification"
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
                            text: modelData.summary || ""
                            color: shellRoot.cText
                            font.pixelSize: 12
                            font.family: "JetBrainsMono Nerd Font"
                            font.weight: Font.DemiBold
                            wrapMode: Text.WordWrap
                            visible: text !== ""
                        }
                        Text {
                            width: parent.width
                            text: modelData.body || ""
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
