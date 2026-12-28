import QtQuick
import QtQuick.Layouts
import Quickshell

ColumnLayout {
    id: launcherCol
    required property var shellRoot
    function focusInput() { searchInput.forceActiveFocus() }
                anchors.fill: parent
                anchors.margins: 14
                spacing: 10
                visible: shellRoot.launcherOpen
                opacity: launcherShown ? 1 : 0
                property bool launcherShown: false
                Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                onVisibleChanged: {
                    if (visible) launcherShowTimer.restart()
                    else { launcherShown = false; launcherShowTimer.stop() }
                }
                Timer { id: launcherShowTimer; interval: 150; repeat: false; onTriggered: launcherCol.launcherShown = true }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    Text { text: "󰍉"; color: "#a0a0a8"; font.pixelSize: 16; font.family: "JetBrainsMono Nerd Font" }

                    TextInput {
                        id: searchInput
                        Layout.fillWidth: true
                        text: shellRoot.searchText
                        color: "#f5f5f7"
                        selectionColor: "#558ab4f8"
                        selectedTextColor: "#ffffff"
                        font.pixelSize: 15
                        font.family: "JetBrainsMono Nerd Font"
                        focus: shellRoot.launcherOpen
                        onTextChanged: {
                            if (shellRoot.searchText !== text) {
                                shellRoot.searchText = text
                                shellRoot.selectedIndex = 0
                                shellRoot.refreshApps()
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

                    Text { text: shellRoot.clockText; color: "#8a8a90"; font.pixelSize: 12; font.family: "JetBrainsMono Nerd Font" }
                }
                Text { text: "WS: " + (shellRoot.workspaces.length > 0 ? shellRoot.workspaces.join(" ") : ""); color: "#66666e"; font.pixelSize: 10; font.family: "JetBrainsMono Nerd Font" }

                Rectangle { Layout.fillWidth: true; height: 1; color: "#33333a" }

                ListView {
                    id: appList
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.min(contentHeight, 320)
                    implicitHeight: Math.min(contentHeight, 320)
                    clip: true
                    spacing: 2
                    boundsBehavior: Flickable.StopAtBounds
                    interactive: contentHeight > height
                    model: shellRoot.appResults
                    currentIndex: shellRoot.selectedIndex
                    highlightFollowsCurrentItem: true
                    onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)

                    delegate: Rectangle {
                        required property var modelData
                        required property int index
                        width: appList.width
                        height: 34
                        radius: 10
                        color: index === shellRoot.selectedIndex ? "#3a3a42" : "transparent"

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 10

                            Item {
                                Layout.preferredWidth: 18
                                Layout.preferredHeight: 18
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
                                    color: "#d6d6db"
                                    font.pixelSize: 14
                                    font.family: "JetBrainsMono Nerd Font"
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: modelData.name || ""
                                color: index === shellRoot.selectedIndex ? "#ffffff" : "#d6d6db"
                                font.pixelSize: 13
                                font.family: "JetBrainsMono Nerd Font"
                                elide: Text.ElideRight
                            }
                            Text {
                                text: modelData.genericName || ""
                                color: "#7a7a82"
                                font.pixelSize: 11
                                font.family: "JetBrainsMono Nerd Font"
                                elide: Text.ElideRight
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            onEntered: shellRoot.selectedIndex = index
                            onClicked: { shellRoot.selectedIndex = index; shellRoot.launchSelected() }
                        }
                    }
                }

                Text {
                    visible: shellRoot.launcherOpen && shellRoot.appResults.length === 0
                    text: "No apps found"
                    color: "#7a7a82"
                    font.pixelSize: 12
                    font.family: "JetBrainsMono Nerd Font"
                    Layout.alignment: Qt.AlignHCenter
                }
            }

