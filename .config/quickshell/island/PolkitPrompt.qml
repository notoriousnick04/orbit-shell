import QtQuick

Column {
    id: polkitCol
    required property var shellRoot
    anchors.fill: parent
    anchors.margins: shellRoot.panelMarginWide
    spacing: 10
    visible: shellRoot.polkitOpen
    opacity: polkitShown ? 1 : 0
    property bool polkitShown: false
    Keys.onEscapePressed: shellRoot.closePolkit(true)
    Keys.onReturnPressed: shellRoot.submitPolkit()
    function focusPanel() { forceActiveFocus(); polkitPassInput.forceActiveFocus() }
    Component.onCompleted: { if (visible) polkitShown = true; focusPanel() }
    onVisibleChanged: {
        if (visible) focusPanel()
        else polkitShown = false
    }
    Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

    Row {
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
                text: "󰌾"
                color: shellRoot.cAccent
                font.pixelSize: 14
                font.family: "JetBrainsMono Nerd Font"
            }
        }
        Column {
            spacing: 1
            anchors.verticalCenter: parent.verticalCenter
            Text {
                text: "Authentication required"
                color: shellRoot.cText
                font.pixelSize: 13
                font.family: "JetBrainsMono Nerd Font"
                font.weight: Font.DemiBold
            }
            Text {
                text: shellRoot.polkitMessage
                color: shellRoot.cTextMuted
                font.pixelSize: 10
                font.family: "JetBrainsMono Nerd Font"
                elide: Text.ElideRight
                width: Math.min(implicitWidth, 300)
            }
        }
    }

    Rectangle {
        width: parent.width
        height: 42
        radius: 12
        color: shellRoot.cSurfaceInset
        border.width: 1
        border.color: polkitPassInput.activeFocus ? shellRoot.cAccentLine : shellRoot.cBorder
        Behavior on border.color { ColorAnimation { duration: 120 } }

        Row {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            spacing: 8

            Text {
                text: "󰟵"
                color: polkitPassInput.activeFocus ? shellRoot.cAccent : shellRoot.cTextFaint
                font.pixelSize: 14
                font.family: "JetBrainsMono Nerd Font"
                anchors.verticalCenter: parent.verticalCenter
            }

            Item {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 30
                height: 20

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: shellRoot.polkitPrompt
                    color: shellRoot.cTextFaint
                    font.pixelSize: 12
                    font.family: "JetBrainsMono Nerd Font"
                    visible: !polkitPassInput.text && !polkitPassInput.activeFocus
                }

                TextInput {
                    id: polkitPassInput
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    color: shellRoot.cText
                    focus: shellRoot.polkitOpen
                    selectionColor: shellRoot.cAccent
                    selectedTextColor: shellRoot.cOnAccent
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
        color: shellRoot.polkitSuppError ? shellRoot.cDanger : shellRoot.cTextMuted
        font.pixelSize: 10
        font.family: "JetBrainsMono Nerd Font"
        wrapMode: Text.WordWrap
    }

    Row {
        spacing: 8
        anchors.right: parent.right

        Rectangle {
            width: cancelPolkitText.implicitWidth + 24
            height: 32
            radius: 10
            color: cancelPolkitMa.containsMouse ? shellRoot.cHover : shellRoot.cSurfaceInset
            border.width: 1
            border.color: cancelPolkitMa.containsMouse ? shellRoot.cBorderStrong : shellRoot.cBorder
            Text {
                id: cancelPolkitText
                anchors.centerIn: parent
                text: "Cancel"
                color: shellRoot.cTextDim
                font.pixelSize: 11
                font.family: "JetBrainsMono Nerd Font"
            }
            MouseArea {
                id: cancelPolkitMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: shellRoot.closePolkit(true)
            }
        }

        Rectangle {
            width: authPolkitText.implicitWidth + 26
            height: 32
            radius: 10
            color: authPolkitMa.containsMouse ? Qt.lighter(shellRoot.cAccent, 1.08) : shellRoot.cAccent
            scale: authPolkitMa.pressed ? 0.97 : 1
            Behavior on scale { NumberAnimation { duration: 90 } }
            Behavior on color { ColorAnimation { duration: 120 } }
            Text {
                id: authPolkitText
                anchors.centerIn: parent
                text: "Authenticate"
                color: shellRoot.cOnAccentLabel
                font.pixelSize: 11
                font.family: "JetBrainsMono Nerd Font"
                font.weight: Font.Bold
            }
            MouseArea {
                id: authPolkitMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: shellRoot.submitPolkit()
            }
        }
    }
}
