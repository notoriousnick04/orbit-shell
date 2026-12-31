import QtQuick
import QtQuick.Layouts
import Quickshell

ColumnLayout {
    id: launcherCol
    required property var shellRoot
    function focusPanel() { searchInput.forceActiveFocus() }
    anchors.fill: parent
    anchors.margins: shellRoot.panelMargin
    spacing: 10
    visible: shellRoot.launcherOpen
    opacity: launcherShown ? 1 : 0
    property bool launcherShown: false
    Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
    Component.onCompleted: { if (visible) launcherShown = true; focusPanel() }
    onVisibleChanged: {
        if (visible) focusPanel()
        else launcherShown = false
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 44
        radius: 14
        color: shellRoot.cSurfaceInset
        border.width: 1
        border.color: searchInput.activeFocus ? shellRoot.cAccentLine : shellRoot.cBorder
        Behavior on border.color { ColorAnimation { duration: 120 } }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 10
            spacing: 10

            Text {
                text: "󰍉"
                color: searchInput.activeFocus ? shellRoot.cAccent : shellRoot.cTextMuted
                font.pixelSize: 16
                font.family: "JetBrainsMono Nerd Font"
                Behavior on color { ColorAnimation { duration: 120 } }
            }

            TextInput {
                id: searchInput
                Layout.fillWidth: true
                text: shellRoot.searchText
                color: shellRoot.cText
                selectionColor: shellRoot.cAccent
                selectedTextColor: shellRoot.cOnAccent
                font.pixelSize: 14
                font.family: "JetBrainsMono Nerd Font"
                focus: shellRoot.launcherOpen
                clip: true
                onTextChanged: {
                    if (shellRoot.searchText !== text) {
                        shellRoot.searchText = text
                        shellRoot.selectedIndex = 0
                    }
                }
                onVisibleChanged: {
                    if (visible) {
                        text = ""
                        forceActiveFocus()
                    }
                }
                Keys.onDownPressed: { if (shellRoot.appResults.length > 0) shellRoot.selectedIndex = Math.min(shellRoot.selectedIndex + 1, shellRoot.appResults.length - 1) }
                Keys.onUpPressed: { if (shellRoot.selectedIndex > 0) shellRoot.selectedIndex = shellRoot.selectedIndex - 1 }
                Keys.onReturnPressed: shellRoot.launchSelected()
                Keys.onEnterPressed: shellRoot.launchSelected()
                Keys.onEscapePressed: shellRoot.closeLauncher()
            }

            Text {
                visible: searchInput.text === ""
                text: "Search apps"
                color: shellRoot.cTextFaint
                font.pixelSize: 13
                font.family: "JetBrainsMono Nerd Font"
            }

            Text {
                text: shellRoot.clockText
                color: shellRoot.cTextMuted
                font.pixelSize: 12
                font.family: "JetBrainsMono Nerd Font"
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(appList.contentHeight, shellRoot.launcherListMaxHeight)
        implicitHeight: Math.min(appList.contentHeight, shellRoot.launcherListMaxHeight)
        spacing: 7

        ListView {
            id: appList
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
        spacing: shellRoot.launcherRowSpacing
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height
        model: shellRoot.appResults
        currentIndex: shellRoot.selectedIndex
        highlightFollowsCurrentItem: true
        onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)

        delegate: Rectangle {
            id: appRow
            required property var modelData
            required property int index
            width: appList.width
            height: shellRoot.launcherRowHeight
            radius: 12
            color: index === shellRoot.selectedIndex ? shellRoot.cAccentSoft
                 : (rowHover.containsMouse ? shellRoot.cHover : "transparent")
            border.width: index === shellRoot.selectedIndex ? 1 : 0
            border.color: shellRoot.cAccentLine
            Behavior on color { ColorAnimation { duration: 100 } }

            Rectangle {
                anchors.left: parent.left
                anchors.leftMargin: 5
                anchors.verticalCenter: parent.verticalCenter
                width: 3
                height: 18
                radius: 1.5
                color: shellRoot.cAccent
                visible: index === shellRoot.selectedIndex
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 15
                anchors.rightMargin: 12
                spacing: 10

                Rectangle {
                    Layout.preferredWidth: 28
                    Layout.preferredHeight: 28
                    radius: 9
                    color: index === shellRoot.selectedIndex ? Qt.rgba(1, 1, 1, 0.06) : shellRoot.cSurfaceRaised
                    border.width: 1
                    border.color: index === shellRoot.selectedIndex ? shellRoot.cAccentLine : shellRoot.cBorder

                    Item {
                        anchors.centerIn: parent
                        width: 18
                        height: 18

                        Image {
                            id: appIcon
                            anchors.fill: parent
                            source: {
                                var icon = modelData.icon || ""
                                if (icon === "") return ""
                                if (icon.indexOf("/") === 0) return "file://" + icon
                                return Quickshell.iconPath(icon, "")
                            }
                            sourceSize.width: 18
                            sourceSize.height: 18
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                            visible: status === Image.Ready
                        }
                        Text {
                            anchors.centerIn: parent
                            visible: !appIcon.visible
                            text: "󰣆"
                            color: shellRoot.cTextDim
                            font.pixelSize: 14
                            font.family: "JetBrainsMono Nerd Font"
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: modelData.name || ""
                    color: index === shellRoot.selectedIndex ? shellRoot.cText : shellRoot.cTextDim
                    font.pixelSize: 13
                    font.family: "JetBrainsMono Nerd Font"
                    font.weight: index === shellRoot.selectedIndex ? Font.DemiBold : Font.Normal
                    elide: Text.ElideRight
                }
                Text {
                    Layout.maximumWidth: 170
                    text: modelData.genericName || ""
                    color: shellRoot.cTextFaint
                    font.pixelSize: 11
                    font.family: "JetBrainsMono Nerd Font"
                    elide: Text.ElideRight
                }
            }

            MouseArea {
                id: rowHover
                anchors.fill: parent
                hoverEnabled: true
                onEntered: shellRoot.selectedIndex = index
                onClicked: { shellRoot.selectedIndex = index; shellRoot.launchSelected() }
            }
        }
        }

        OrbitScrollBar {
            Layout.preferredWidth: 5
            Layout.fillHeight: true
            flick: appList
            theme: shellRoot
        }
    }

    Rectangle {
        visible: shellRoot.launcherOpen && shellRoot.appResults.length === 0
        Layout.alignment: Qt.AlignHCenter
        Layout.topMargin: 18
        width: 280
        height: 92
        radius: 16
        color: shellRoot.cSurfaceInset
        border.width: 1
        border.color: shellRoot.cBorder

        Column {
            anchors.centerIn: parent
            spacing: 6
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "󰍉"
                color: shellRoot.cTextFaint
                font.pixelSize: 22
                font.family: "JetBrainsMono Nerd Font"
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "No apps found"
                color: shellRoot.cTextMuted
                font.pixelSize: 12
                font.family: "JetBrainsMono Nerd Font"
            }
        }
    }
}
