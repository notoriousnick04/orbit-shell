import QtQuick

Column {
    id: polkitCol
    required property var shellRoot
    anchors.fill: parent
    anchors.margins: 16
    spacing: 10
    visible: shellRoot.polkitOpen
    opacity: polkitShown ? 1 : 0
    property bool polkitShown: false
    Keys.onEscapePressed: shellRoot.closePolkit(true)
    Keys.onReturnPressed: shellRoot.submitPolkit()
    onVisibleChanged: {
        if (visible) { forceActiveFocus(); polkitPassInput.forceActiveFocus(); polkitCol.polkitShown = true }
        else { polkitShown = false }
    }
    Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

    Row {
        spacing: 8
        Text { text: "󰌾"; color: shellRoot.accentColor; font.pixelSize: 16; font.family: "JetBrainsMono Nerd Font" }
        Text { text: "Authentication required"; color: "#f5f5f7"; font.pixelSize: 13; font.family: "JetBrainsMono Nerd Font"; font.bold: true }
    }

    Text {
        width: parent.width
        text: shellRoot.polkitMessage
        color: "#b8b8bf"
        font.pixelSize: 11
        font.family: "JetBrainsMono Nerd Font"
        wrapMode: Text.WordWrap
        maximumLineCount: 2
        elide: Text.ElideRight
    }

    Rectangle {
        width: parent.width
        height: 38
        radius: 10
        color: "#1b1b20"
        border.width: 1
        border.color: polkitPassInput.activeFocus ? shellRoot.accentColor : "#2a2a31"

        Row {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            spacing: 8

            Text { text: "󰟵"; color: "#888892"; font.pixelSize: 13; font.family: "JetBrainsMono Nerd Font"; anchors.verticalCenter: parent.verticalCenter }

            Item {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 30
                height: polkitPassInput.implicitHeight

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: shellRoot.polkitPrompt
                    color: "#66666e"
                    font.pixelSize: 12
                    font.family: "JetBrainsMono Nerd Font"
                    visible: !polkitPassInput.text && !polkitPassInput.activeFocus
                }

                TextInput {
                    id: polkitPassInput
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    color: "#f0f0f2"
                    focus: shellRoot.polkitOpen
                    selectionColor: "#44444c"
                    selectedTextColor: "#ffffff"
                    font.pixelSize: 12
                    font.family: "JetBrainsMono Nerd Font"
                    clip: true
                    echoMode: shellRoot.polkitResponseVisible ? TextInput.Normal : TextInput.Password
                    passwordCharacter: "•"
                    text: shellRoot.polkitPassword
                    onTextChanged: shellRoot.polkitPassword = text
                    onAccepted: shellRoot.submitPolkit()
                    Keys.onEscapePressed: shellRoot.closePolkit(true)
                }
            }
        }
    }

    Text {
        visible: shellRoot.polkitSupp !== ""
        width: parent.width
        text: shellRoot.polkitSupp
        color: shellRoot.polkitSuppError ? "#f38ba8" : "#a6adc8"
        font.pixelSize: 10
        font.family: "JetBrainsMono Nerd Font"
        wrapMode: Text.WordWrap
    }

    Row {
        spacing: 8
        anchors.right: parent.right

        Rectangle {
            width: cancelPolkitText.implicitWidth + 20
            height: 30
            radius: 8
            color: cancelPolkitMa.containsMouse ? "#2a2a31" : "#1f1f24"
            border.width: 1
            border.color: "#33333a"
            Text { id: cancelPolkitText; anchors.centerIn: parent; text: "Cancel"; color: "#d6d6db"; font.pixelSize: 11; font.family: "JetBrainsMono Nerd Font" }
            MouseArea { id: cancelPolkitMa; anchors.fill: parent; hoverEnabled: true; onClicked: shellRoot.closePolkit(true) }
        }

        Rectangle {
            width: authPolkitText.implicitWidth + 20
            height: 30
            radius: 8
            color: authPolkitMa.containsMouse ? "#b7f5b0" : shellRoot.accentColor
            Text { id: authPolkitText; anchors.centerIn: parent; text: "Authenticate"; color: "#111116"; font.pixelSize: 11; font.family: "JetBrainsMono Nerd Font"; font.bold: true }
            MouseArea { id: authPolkitMa; anchors.fill: parent; hoverEnabled: true; onClicked: shellRoot.submitPolkit() }
        }
    }
}
