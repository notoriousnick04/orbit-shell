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
    implicitWidth: 340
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
            width: 340
            spacing: 8

            Repeater {
                model: shellRoot.notifications
                delegate: Rectangle {
                    required property var modelData
                    width: 340
                    radius: 14
                    color: "#18181d"
                    border.color: "#2f2f36"
                    border.width: 1
                    implicitHeight: contentCol.implicitHeight + 22
                    clip: true

                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: 4
                        radius: 2
                        color: shellRoot.accentColor
                    }

                    Column {
                        id: contentCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.leftMargin: 16
                        anchors.rightMargin: 12
                        anchors.topMargin: 11
                        spacing: 5

                        Row {
                            width: parent.width
                            spacing: 6
                            Text { text: "󰂚"; color: shellRoot.accentColor; font.pixelSize: 11; font.family: "JetBrainsMono Nerd Font"; anchors.verticalCenter: parent.verticalCenter }
                            Text {
                                text: modelData.appName || "Notification"
                                color: "#9a9aa2"
                                font.pixelSize: 10
                                font.family: "JetBrainsMono Nerd Font"
                                elide: Text.ElideRight
                                width: parent.width - 20
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                        Text {
                            width: parent.width
                            text: modelData.summary || ""
                            color: "#f5f5f7"
                            font.pixelSize: 12
                            font.family: "JetBrainsMono Nerd Font"
                            font.bold: true
                            wrapMode: Text.WordWrap
                            visible: text !== ""
                        }
                        Text {
                            width: parent.width
                            text: modelData.body || ""
                            color: "#cfcfd5"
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
