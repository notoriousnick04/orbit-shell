import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: notifPanelCol
    required property var shellRoot
    anchors.fill: parent
    anchors.margins: 16
    spacing: 10
    visible: shellRoot.notificationsOpen
    opacity: notifPanelShown ? 1 : 0
    property bool notifPanelShown: false
    focus: shellRoot.notificationsOpen
    Keys.onEscapePressed: shellRoot.closeNotifications()
    onVisibleChanged: {
        if (visible) { forceActiveFocus(); notifShowTimer.restart() }
        else { notifPanelShown = false; notifShowTimer.stop() }
    }
    Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
    Timer { id: notifShowTimer; interval: 150; repeat: false; onTriggered: notifPanelCol.notifPanelShown = true }

    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        Text { text: "󰂚"; color: shellRoot.accentColor; font.pixelSize: 16; font.family: "JetBrainsMono Nerd Font" }
        Text { text: "Notifications"; color: "#f5f5f7"; font.pixelSize: 18; font.family: "JetBrainsMono Nerd Font"; font.bold: true }
        Item { Layout.fillWidth: true }
        Text { text: "Esc to close"; color: "#66666e"; font.pixelSize: 10; font.family: "JetBrainsMono Nerd Font" }
    }

    Rectangle { Layout.fillWidth: true; height: 1; color: "#33333a" }

    Flickable {
        Layout.fillWidth: true
        Layout.fillHeight: true
        contentHeight: notifList.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: notifList
            width: parent.width
            spacing: 6

            Repeater {
                model: shellRoot.notifications
                delegate: Rectangle {
                    required property var modelData
                    width: notifList.width
                    height: 64
                    radius: 10
                    color: "#18181d"
                    border.color: "#2f2f36"
                    border.width: 1
                    clip: true

                    Column {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        anchors.topMargin: 8
                        anchors.bottomMargin: 8
                        spacing: 2

                        Row {
                            spacing: 6
                            Text { text: modelData.appName || "Notification"; color: shellRoot.accentColor; font.pixelSize: 11; font.family: "JetBrainsMono Nerd Font" }
                        }
                        Text {
                            width: parent.width
                            text: modelData.summary || ""
                            color: "#f5f5f7"
                            font.pixelSize: 12
                            font.family: "JetBrainsMono Nerd Font"
                            font.bold: true
                            wrapMode: Text.WordWrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                        }
                        Text {
                            width: parent.width
                            text: modelData.body || ""
                            color: "#cfcfd5"
                            font.pixelSize: 11
                            font.family: "JetBrainsMono Nerd Font"
                            wrapMode: Text.WordWrap
                            maximumLineCount: 3
                            elide: Text.ElideRight
                        }
                    }
                }
            }
        }
    }
}