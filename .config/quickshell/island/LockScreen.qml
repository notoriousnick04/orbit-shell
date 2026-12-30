import QtQuick
import QtQuick.Layouts

Item {
    id: lockRoot
    required property var shellRoot

    property date now: new Date()
    readonly property string mono: "JetBrainsMono Nerd Font"
    readonly property bool locked: shellRoot.sessionLocked

    anchors.fill: parent
    focus: true

    Rectangle {
        anchors.fill: parent
        color: "#08080c"

        // Soft accent halo behind the clock column.
        Rectangle {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -60
            width: 560
            height: 360
            radius: 180
            color: lockRoot.shellRoot.cAccent
            opacity: 0.07
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: passwordInput.forceActiveFocus()
    }

    ColumnLayout {
        anchors.centerIn: parent
        spacing: 0

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: Qt.formatTime(lockRoot.now, "HH:mm")
            color: lockRoot.shellRoot.cText
            font.family: lockRoot.mono
            font.pixelSize: 76
            font.weight: Font.DemiBold
            textFormat: Text.PlainText
        }

        Text {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: 2
            text: Qt.locale("en_US").toString(lockRoot.now, "dddd, d MMMM")
            color: lockRoot.shellRoot.cTextDim
            font.family: lockRoot.mono
            font.pixelSize: 14
            textFormat: Text.PlainText
        }

        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: 48
            width: 300
            height: 46
            radius: 15
            color: lockRoot.shellRoot.cSurfaceInset
            border.width: 1
            border.color: passwordInput.activeFocus ? lockRoot.shellRoot.cAccentLine : lockRoot.shellRoot.cBorder
            Behavior on border.color { ColorAnimation { duration: 120 } }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                spacing: 8

                Text {
                    text: "󰌾"
                    color: lockRoot.locked ? lockRoot.shellRoot.cAccent : lockRoot.shellRoot.cTextMuted
                    font.family: lockRoot.mono
                    font.pixelSize: 16
                }

                TextInput {
                    id: passwordInput
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    verticalAlignment: TextInput.AlignVCenter
                    echoMode: TextInput.Password
                    passwordCharacter: "•"
                    passwordMaskDelay: 0
                    color: lockRoot.shellRoot.cText
                    font.family: lockRoot.mono
                    font.pixelSize: 14
                    selectByMouse: true
                    selectionColor: lockRoot.shellRoot.cAccent
                    selectedTextColor: lockRoot.shellRoot.cOnAccent
                    enabled: lockRoot.locked && !lockRoot.shellRoot.lockPamActive
                    focus: true

                    Text {
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        visible: passwordInput.text === ""
                        text: lockRoot.shellRoot.lockPamActive ? "Checking…" : "Password"
                        color: lockRoot.shellRoot.cTextMuted
                        font.family: lockRoot.mono
                        font.pixelSize: 14
                    }

                    onAccepted: {
                        if (text === "" || lockRoot.shellRoot.lockPamActive) return
                        var pw = text
                        text = ""
                        lockRoot.shellRoot.submitLockPassword(pw)
                    }
                    Keys.onEscapePressed: text = ""
                    onTextEdited: lockRoot.shellRoot.lockError = ""
                }

                Text {
                    visible: lockRoot.shellRoot.lockPamActive
                    text: "…"
                    color: lockRoot.shellRoot.cAccent
                    font.family: lockRoot.mono
                    font.pixelSize: 16
                }
            }
        }

        Text {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: 12
            Layout.preferredHeight: 18
            text: lockRoot.shellRoot.lockError
            color: lockRoot.shellRoot.cDangerBright
            font.family: lockRoot.mono
            font.pixelSize: 11
            textFormat: Text.PlainText
        }

        Text {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: 4
            text: "Enter to unlock · Esc clears"
            color: lockRoot.shellRoot.cTextFaint
            font.family: lockRoot.mono
            font.pixelSize: 10
        }
    }

    Timer {
        interval: 1000
        repeat: true
        running: lockRoot.visible && lockRoot.locked
        triggeredOnStart: true
        onTriggered: lockRoot.now = new Date()
    }

    onVisibleChanged: if (visible) passwordInput.forceActiveFocus()
    Connections {
        target: lockRoot.shellRoot
        function onSessionLockedChanged() {
            if (lockRoot.shellRoot.sessionLocked) {
                passwordInput.text = ""
                passwordInput.forceActiveFocus()
            }
        }
        function onLockPamActiveChanged() {
            if (!lockRoot.shellRoot.lockPamActive && lockRoot.shellRoot.sessionLocked)
                passwordInput.forceActiveFocus()
        }
    }

    Component.onCompleted: passwordInput.forceActiveFocus()
}
