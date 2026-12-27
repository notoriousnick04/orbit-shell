import QtQuick 2.15
import QtQuick.Controls 2.15
import SddmComponents 2.0

Rectangle {
    id: root
    color: "#0a0a0a"
    width: parent ? parent.width : 1920
    height: parent ? parent.height : 1080

    Image {
        id: bgImage
        anchors.fill: parent
        property string primarySource: "file:///var/tmp/orbit-sddm-background.jpg"
        property string fallbackSource: "background.jpg"
        source: primarySource
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
        visible: status === Image.Ready
        onStatusChanged: {
            if (status === Image.Error && source !== fallbackSource)
                source = fallbackSource
        }
    }

    Rectangle {
        anchors.fill: parent
        color: "#0a0a0a"
        opacity: bgImage.status === Image.Ready ? 0.45 : 1.0
    }

    property int sessionIndex: sessionModel.lastIndex >= 0 ? sessionModel.lastIndex : 0
    property string currentTime: Qt.formatDateTime(new Date(), "hh:mm")
    property string currentDate: Qt.formatDateTime(new Date(), "dddd, MMMM d")
    property string username: userModel.lastUser !== "" ? userModel.lastUser : (userModel.count > 0 ? userModel.data(userModel.index(0, 0), 257) : "")

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: {
            root.currentTime = Qt.formatDateTime(new Date(), "hh:mm")
            root.currentDate = Qt.formatDateTime(new Date(), "dddd, MMMM d")
        }
    }

    Rectangle {
        anchors.fill: parent
        color: "transparent"

        Rectangle {
            width: 420
            height: 420
            radius: 210
            color: "transparent"
            border.color: "#1a1a1a"
            border.width: 1
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -20
        }

        Rectangle {
            width: 300
            height: 300
            radius: 150
            color: "transparent"
            border.color: "#161616"
            border.width: 1
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -20
        }
    }

    Column {
        anchors.top: parent.top
        anchors.topMargin: 72
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 6

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.currentTime
            color: "#f0f0f2"
            font.pixelSize: 64
            font.family: "JetBrainsMono Nerd Font"
            font.weight: Font.Light
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.currentDate
            color: "#9a9aa2"
            font.pixelSize: 14
            font.family: "JetBrainsMono Nerd Font"
            font.letterSpacing: 1
        }
    }

    Column {
        id: centerBlock
        anchors.centerIn: parent
        anchors.verticalCenterOffset: 40
        spacing: 22
        width: 360

        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 10

            Rectangle {
                width: 72
                height: 72
                radius: 36
                color: "#141414"
                border.color: "#2a2a2a"
                border.width: 1
                anchors.horizontalCenter: parent.horizontalCenter

                Text {
                    anchors.centerIn: parent
                    text: "◉"
                    color: "#d8dbe2"
                    font.pixelSize: 28
                    font.family: "JetBrainsMono Nerd Font"
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.username !== "" ? root.username : "user"
                color: "#f0f0f2"
                font.pixelSize: 18
                font.family: "JetBrainsMono Nerd Font"
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Welcome back"
                color: "#9a9aa2"
                font.pixelSize: 12
                font.family: "JetBrainsMono Nerd Font"
            }
        }

        Rectangle {
            id: panel
            width: parent.width
            height: panelCol.implicitHeight + 36
            radius: 18
            color: "#111111"
            border.color: "#2a2a2a"
            border.width: 1

            Column {
                id: panelCol
                anchors.centerIn: parent
                width: parent.width - 40
                spacing: 14

                Rectangle {
                    width: parent.width
                    height: 42
                    radius: 8
                    color: "#141414"
                    border.color: userField.activeFocus ? "#b8c4d8" : "#333333"
                    border.width: 1

                    TextInput {
                        id: userField
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        verticalAlignment: TextInput.AlignVCenter
                        text: root.username
                        color: "#f0f0f2"
                        font.pixelSize: 14
                        font.family: "JetBrainsMono Nerd Font"
                        selectByMouse: true
                        clip: true
                        onTextChanged: root.username = text
                        Keys.onReturnPressed: passwordField.focus = true
                        Keys.onEnterPressed: passwordField.focus = true
                    }

                    Text {
                        anchors.fill: userField
                        anchors.leftMargin: 12
                        verticalAlignment: Text.AlignVCenter
                        text: "Username"
                        color: "#66666e"
                        font.pixelSize: 14
                        font.family: "JetBrainsMono Nerd Font"
                        visible: !userField.text && !userField.activeFocus
                    }
                }

                PasswordBox {
                    id: passwordField
                    width: parent.width
                    height: 42
                    font.pixelSize: 14
                    color: "#f0f0f2"
                    borderColor: "#333333"
                    focusColor: "#b8c4d8"
                    hoverColor: "#b8c4d8"
                    textColor: "#f0f0f2"
                    focus: true

                    Keys.onReturnPressed: sddm.login(root.username, passwordField.text, root.sessionIndex)
                    Keys.onEnterPressed: sddm.login(root.username, passwordField.text, root.sessionIndex)
                }

                Text {
                    id: errorText
                    text: ""
                    color: "#ff8f8f"
                    font.pixelSize: 12
                    font.family: "JetBrainsMono Nerd Font"
                    visible: text !== ""
                    wrapMode: Text.WordWrap
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                }

                Rectangle {
                    width: parent.width
                    height: 38
                    radius: 10
                    color: loginMouse.containsMouse ? "#222222" : "#181818"
                    border.color: loginMouse.containsMouse ? "#4a4a52" : "#333333"
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: "Sign in"
                        color: "#f0f0f2"
                        font.pixelSize: 13
                        font.family: "JetBrainsMono Nerd Font"
                    }

                    MouseArea {
                        id: loginMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: sddm.login(root.username, passwordField.text, root.sessionIndex)
                    }
                }
            }
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 22

            Text {
                text: "Sleep"
                color: sleepMouse.containsMouse ? "#d7d7db" : "#8a8a92"
                font.pixelSize: 12
                font.family: "JetBrainsMono Nerd Font"
                MouseArea {
                    id: sleepMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: sddm.suspend()
                }
            }

            Text {
                text: "Reboot"
                color: rebootMouse.containsMouse ? "#ffd28a" : "#8a8a92"
                font.pixelSize: 12
                font.family: "JetBrainsMono Nerd Font"
                MouseArea {
                    id: rebootMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: sddm.reboot()
                }
            }

            Text {
                text: "Power off"
                color: powerMouse.containsMouse ? "#ff9a9a" : "#8a8a92"
                font.pixelSize: 12
                font.family: "JetBrainsMono Nerd Font"
                MouseArea {
                    id: powerMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: sddm.powerOff()
                }
            }
        }
    }

    Text {
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.leftMargin: 28
        anchors.bottomMargin: 24
        text: "ORBIT"
        color: "#66666e"
        font.pixelSize: 12
        font.family: "JetBrainsMono Nerd Font"
        font.letterSpacing: 6
    }

    Text {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: 28
        anchors.bottomMargin: 24
        text: sessionModel.data(sessionModel.index(root.sessionIndex, 0), 4) || "Hyprland"
        color: "#66666e"
        font.pixelSize: 12
        font.family: "JetBrainsMono Nerd Font"
    }

    Connections {
        target: sddm
        function onLoginFailed() {
            errorText.text = "Incorrect password"
            passwordField.text = ""
            passwordField.focus = true
        }
        function onLoginSucceeded() {
            errorText.text = ""
        }
    }
}
