import QtQuick
import QtQuick.Layouts

RowLayout {
    id: settingsCol
    required property var shellRoot
                anchors.fill: parent
                anchors.margins: 16
                spacing: 14
                visible: shellRoot.settingsOpen
                opacity: settingsShown ? 1 : 0
                property bool settingsShown: false
                focus: shellRoot.settingsOpen && shellRoot.wifiPasswordSsid === ""
                Keys.onEscapePressed: {
                    if (shellRoot.settingsFocus === "content") shellRoot.settingsFocus = "sidebar"
                    else shellRoot.closeSettings()
                }
                Keys.onLeftPressed: {
                    if (shellRoot.settingsFocus === "sidebar") return
                    if (shellRoot.settingsSection === "defaults") { shellRoot.cycleDefault(-1); return }
                    if (shellRoot.settingsSection === "appearance") { shellRoot.accentIndex = Math.max(0, shellRoot.accentIndex - 1); return }
                    shellRoot.settingsFocus = "sidebar"
                }
                Keys.onRightPressed: {
                    if (shellRoot.settingsFocus === "sidebar") { shellRoot.settingsFocus = "content"; return }
                    if (shellRoot.settingsSection === "defaults") { shellRoot.cycleDefault(1); return }
                    if (shellRoot.settingsSection === "appearance") { shellRoot.accentIndex = Math.min(shellRoot.accentOptions.length, shellRoot.accentIndex + 1); return }
                }
                Keys.onTabPressed: {
                    if (shellRoot.settingsFocus === "sidebar") { shellRoot.settingsFocus = "content" }
                    else { shellRoot.settingsFocus = "sidebar" }
                }
                Keys.onUpPressed: {
                    if (shellRoot.settingsFocus === "sidebar") {
                        shellRoot.settingsSideIndex = Math.max(0, shellRoot.settingsSideIndex - 1)
                        shellRoot.settingsSection = shellRoot.settingsSections[shellRoot.settingsSideIndex]
                        shellRoot.refreshQuickSettings()
                        return
                    }
                    if (shellRoot.settingsSection === "network") shellRoot.settingsNetIndex = Math.max(0, shellRoot.settingsNetIndex - 1)
                    else if (shellRoot.settingsSection === "bluetooth") shellRoot.settingsBtIndex = Math.max(0, shellRoot.settingsBtIndex - 1)
                    else if (shellRoot.settingsSection === "defaults") shellRoot.defaultsIndex = Math.max(0, shellRoot.defaultsIndex - 1)
                    else if (shellRoot.settingsSection === "appearance") shellRoot.accentIndex = Math.max(0, shellRoot.accentIndex - 1)
                }
                Keys.onDownPressed: {
                    if (shellRoot.settingsFocus === "sidebar") {
                        shellRoot.settingsSideIndex = Math.min(shellRoot.settingsSections.length - 1, shellRoot.settingsSideIndex + 1)
                        shellRoot.settingsSection = shellRoot.settingsSections[shellRoot.settingsSideIndex]
                        shellRoot.refreshQuickSettings()
                        return
                    }
                    if (shellRoot.settingsSection === "network") shellRoot.settingsNetIndex = Math.min(Math.max(0, shellRoot.wifiNetworks.length - 1), shellRoot.settingsNetIndex + 1)
                    else if (shellRoot.settingsSection === "bluetooth") shellRoot.settingsBtIndex = Math.min(Math.max(0, shellRoot.btDevices.length - 1), shellRoot.settingsBtIndex + 1)
                    else if (shellRoot.settingsSection === "defaults") shellRoot.defaultsIndex = Math.min(1, shellRoot.defaultsIndex + 1)
                    else if (shellRoot.settingsSection === "appearance") shellRoot.accentIndex = Math.min(shellRoot.accentOptions.length, shellRoot.accentIndex + 1)
                }
                Keys.onReturnPressed: {
                    if (shellRoot.settingsFocus === "sidebar") { shellRoot.settingsFocus = "content"; return }
                    if (shellRoot.settingsSection === "network") {
                        if (shellRoot.wifiNetworks.length > 0) {
                            var n = shellRoot.wifiNetworks[Math.max(0, Math.min(shellRoot.settingsNetIndex, shellRoot.wifiNetworks.length - 1))]
                            if (n) {
                                if (n.active) { shellRoot.wifiPasswordSsid = ""; shellRoot.wifiPassword = "" }
                                else if (n.security === "" || n.security === "--") { shellRoot.runCmd("nmcli dev wifi connect '" + n.ssid.replace(/'/g, "") + "'"); wifiRefreshTimer.restart(); wifiRefreshTimer2.restart() }
                                else { shellRoot.runCmd("nmcli connection up id '" + n.ssid.replace(/'/g, "") + "' || nmcli dev wifi connect '" + n.ssid.replace(/'/g, "") + "'"); shellRoot.wifiPasswordSsid = n.ssid; shellRoot.wifiPassword = ""; wifiRefreshTimer.restart(); wifiRefreshTimer2.restart() }
                            }
                        }
                    } else if (shellRoot.settingsSection === "bluetooth") {
                        if (shellRoot.btDevices.length > 0) {
                            var d = shellRoot.btDevices[Math.max(0, Math.min(shellRoot.settingsBtIndex, shellRoot.btDevices.length - 1))]
                            if (d) shellRoot.runCmd("bluetoothctl connect " + d.mac)
                        }
                    } else if (shellRoot.settingsSection === "appearance") {
                        shellRoot.applyAccent()
                    } else if (shellRoot.settingsSection === "defaults") {
                        shellRoot.applyDefault()
                    } else if (shellRoot.settingsSection === "system") {
                        shellRoot.togglePasswordlessSudo()
                    }
                }
                Keys.onSpacePressed: {
                    if (shellRoot.settingsFocus === "sidebar") { shellRoot.settingsFocus = "content"; return }
                    if (shellRoot.settingsSection === "network") { shellRoot.wifiEnabled = !shellRoot.wifiEnabled; shellRoot.runCmd("nmcli radio wifi " + (shellRoot.wifiEnabled ? "on" : "off")); wifiRefreshTimer.restart() }
                    else if (shellRoot.settingsSection === "bluetooth") { shellRoot.btEnabled = !shellRoot.btEnabled; shellRoot.runCmd("bluetoothctl power " + (shellRoot.btEnabled ? "on" : "off")); btRefreshTimer.restart() }
                    else if (shellRoot.settingsSection === "defaults") { shellRoot.applyDefault() }
                    else if (shellRoot.settingsSection === "appearance") { shellRoot.applyAccent() }
                    else if (shellRoot.settingsSection === "system") { shellRoot.togglePasswordlessSudo() }
                }
                onVisibleChanged: {
                    if (visible) { forceActiveFocus(); settingsShowTimer.restart() }
                    else { settingsShown = false; settingsShowTimer.stop() }
                }
                Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                Timer { id: settingsShowTimer; interval: 160; repeat: false; onTriggered: settingsCol.settingsShown = true }

                // Sidebar
                ColumnLayout {
                    Layout.preferredWidth: 170
                    Layout.fillHeight: true
                    spacing: 8

                    Text { text: "Settings"; color: "#f5f5f7"; font.pixelSize: 20; font.family: "JetBrainsMono Nerd Font"; font.bold: true; Layout.leftMargin: 6; Layout.bottomMargin: 2 }
                    Text { text: "System & appearance"; color: "#8a8a92"; font.pixelSize: 10; font.family: "JetBrainsMono Nerd Font"; Layout.leftMargin: 6; Layout.bottomMargin: 10 }

                    Repeater {
                        model: [
                            { id: "network", icon: "󰤨", label: "Network" },
                            { id: "bluetooth", icon: "󰂯", label: "Bluetooth" },
                            { id: "appearance", icon: "󰏘", label: "Appearance" },
                            { id: "defaults", icon: "󰅴", label: "Default Apps" },
                            { id: "system", icon: "󰒓", label: "System" }
                        ]
                        Rectangle {
                            required property var modelData
                            required property int index
                            Layout.fillWidth: true
                            implicitHeight: 38
                            radius: 10
                            color: shellRoot.settingsSection === modelData.id ? (shellRoot.settingsFocus === "sidebar" ? "#2a3430" : "#24282a") : (sideArea.containsMouse ? "#202024" : "transparent")
                            border.width: shellRoot.settingsSection === modelData.id ? 1 : 0
                            border.color: (shellRoot.settingsSection === modelData.id && shellRoot.settingsFocus === "sidebar") ? shellRoot.accentColor : "#2f3a35"
                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; spacing: 10
                                Rectangle { width: 3; height: 16; radius: 2; color: shellRoot.settingsSection === modelData.id ? shellRoot.accentColor : "transparent" }
                                Text { text: modelData.icon; color: shellRoot.settingsSection === modelData.id ? shellRoot.accentColor : "#d6d6db"; font.pixelSize: 14; font.family: "JetBrainsMono Nerd Font" }
                                Text { text: modelData.label; color: shellRoot.settingsSection === modelData.id ? "#ffffff" : "#d6d6db"; font.pixelSize: 13; font.family: "JetBrainsMono Nerd Font" }
                            }
                            MouseArea { id: sideArea; anchors.fill: parent; hoverEnabled: true; onClicked: { shellRoot.settingsSection = modelData.id; shellRoot.settingsSideIndex = index; shellRoot.settingsFocus = "content"; shellRoot.refreshQuickSettings() } }
                        }
                    }

                    Item { Layout.fillHeight: true }
                    Text { text: shellRoot.settingsFocus === "content" ? "Esc back · Tab switch" : "Enter select · Esc close"; color: "#66666e"; font.pixelSize: 10; font.family: "JetBrainsMono Nerd Font"; Layout.leftMargin: 6 }
                }

                Rectangle { Layout.fillHeight: true; width: 1; color: "#33333a" }

                // Content
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 520
                    Layout.alignment: Qt.AlignTop
                    spacing: 14

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        Text { text: shellRoot.settingsSection.charAt(0).toUpperCase() + shellRoot.settingsSection.slice(1); color: "#f5f5f7"; font.pixelSize: 22; font.family: "JetBrainsMono Nerd Font"; font.bold: true }
                        Text {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 16
                            text: shellRoot.settingsSection === "network" ? "Manage Wi-Fi and connections"
                                  : shellRoot.settingsSection === "bluetooth" ? "Pair and manage devices"

                                  : shellRoot.settingsSection === "defaults" ? "Choose default applications"
                                  : shellRoot.settingsSection === "system" ? "System controls and permissions"
                                  : "Wallpaper and theme"
                            color: "#8a8a92"
                            font.pixelSize: 11
                            font.family: "JetBrainsMono Nerd Font"
                            elide: Text.ElideRight
                        }
                    }

                    // Network
                    ColumnLayout {
                        visible: shellRoot.settingsSection === "network"
                        Layout.fillWidth: true
                        Layout.preferredHeight: visible ? implicitHeight : 0
                        spacing: 8
                        Rectangle {
                            Layout.fillWidth: true; implicitHeight: 42; radius: 10; color: netToggle.containsMouse ? "#26262c" : "transparent"
                            RowLayout { anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
                                Text { Layout.fillWidth: true; text: "Wi-Fi"; color: "#e6e6ea"; font.pixelSize: 13; font.family: "JetBrainsMono Nerd Font" }
                                Rectangle {
                                    width: 40; height: 22; radius: 11
                                    color: shellRoot.wifiEnabled ? shellRoot.accentColor : "#3a3a42"
                                    Rectangle { width: 16; height: 16; radius: 8; color: shellRoot.wifiEnabled ? "#111116" : "#d6d6db"; anchors.verticalCenter: parent.verticalCenter; x: shellRoot.wifiEnabled ? parent.width - width - 3 : 3; Behavior on x { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } } }
                                }
                            }
                            MouseArea { id: netToggle; anchors.fill: parent; hoverEnabled: true; onClicked: { shellRoot.wifiEnabled = !shellRoot.wifiEnabled; shellRoot.runCmd("nmcli radio wifi " + (shellRoot.wifiEnabled ? "on" : "off")); wifiRefreshTimer.restart() } }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            Text { Layout.fillWidth: true; text: "Current: " + shellRoot.wifiSsid; color: "#8a8a90"; font.pixelSize: 11; font.family: "JetBrainsMono Nerd Font"; elide: Text.ElideRight }
                            Rectangle {
                                visible: shellRoot.wifiSsid !== "Not connected" && shellRoot.wifiSsid !== "Wi-Fi off"
                                radius: 8; color: discArea.containsMouse ? "#4a4a52" : "#33333a"
                                implicitWidth: discTxt.implicitWidth + 14; implicitHeight: 24
                                Text { id: discTxt; anchors.centerIn: parent; text: "Disconnect"; color: "#d6d6db"; font.pixelSize: 10; font.family: "JetBrainsMono Nerd Font" }
                                MouseArea {
                                    id: discArea; anchors.fill: parent; hoverEnabled: true
                                    onClicked: {
                                        shellRoot.runCmd("nmcli -t -f DEVICE,TYPE dev status | awk -F: '$2==\"wifi\"{print $1; exit}' | xargs -r nmcli device disconnect")
                                        shellRoot.wifiSsid = "Not connected"
                                        shellRoot.wifiPasswordSsid = ""
                                        shellRoot.wifiPassword = ""
                                        wifiRefreshTimer.restart()
                                        wifiRefreshTimer2.restart()
                                    }
                                }
                            }
                        }

                        Rectangle {
                            visible: shellRoot.wifiPasswordSsid !== ""
                            Layout.fillWidth: true
                            implicitHeight: 38
                            radius: 10
                            color: "#232328"
                            border.color: "#4a4a52"
                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; spacing: 8
                                Text { text: shellRoot.wifiPasswordSsid; color: "#d6d6db"; font.pixelSize: 11; font.family: "JetBrainsMono Nerd Font"; elide: Text.ElideRight; Layout.preferredWidth: 120 }
                                TextInput {
                                    id: wifiPassInput
                                    Layout.fillWidth: true
                                    text: shellRoot.wifiPassword
                                    color: "#f5f5f7"
                                    font.pixelSize: 12
                                    font.family: "JetBrainsMono Nerd Font"
                                    echoMode: TextInput.Password
                                    focus: shellRoot.wifiPasswordSsid !== ""
                                    onTextChanged: shellRoot.wifiPassword = text
                                    Keys.onReturnPressed: {
                                        shellRoot.runCmd("nmcli dev wifi connect '" + shellRoot.wifiPasswordSsid.replace(/'/g, "") + "' password '" + shellRoot.wifiPassword.replace(/'/g, "") + "'")
                                        shellRoot.wifiPassword = ""; shellRoot.wifiPasswordSsid = ""; wifiRefreshTimer.restart(); wifiRefreshTimer2.restart()
                                    }
                                    Keys.onEscapePressed: { shellRoot.wifiPassword = ""; shellRoot.wifiPasswordSsid = ""; settingsCol.forceActiveFocus() }
                                }
                                Rectangle {
                                    radius: 8; color: "#3a3a42"; implicitWidth: 62; implicitHeight: 24
                                    Text { anchors.centerIn: parent; text: "Connect"; color: "#f5f5f7"; font.pixelSize: 10; font.family: "JetBrainsMono Nerd Font" }
                                    MouseArea { anchors.fill: parent; onClicked: { shellRoot.runCmd("nmcli dev wifi connect '" + shellRoot.wifiPasswordSsid.replace(/'/g, "") + "' password '" + shellRoot.wifiPassword.replace(/'/g, "") + "'"); shellRoot.wifiPassword = ""; shellRoot.wifiPasswordSsid = ""; wifiRefreshTimer.restart(); wifiRefreshTimer2.restart() } }
                                }
                            }
                        }

                        Rectangle { Layout.fillWidth: true; height: 1; color: "#33333a" }
                        ListView {
                            id: wifiList
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.preferredHeight: 180
                            clip: true
                            spacing: 4
                            boundsBehavior: Flickable.StopAtBounds
                            model: shellRoot.wifiNetworks
                            currentIndex: shellRoot.settingsNetIndex
                            highlightFollowsCurrentItem: true
                            onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)

                            delegate: Rectangle {
                                required property var modelData
                                required property int index
                                width: wifiList.width
                                implicitHeight: 36
                                radius: 8
                                color: modelData.active ? "#232a27" : (shellRoot.settingsNetIndex === index ? "#2a2a30" : (wnArea.containsMouse ? "#202024" : "transparent"))
                                border.width: (modelData.active || shellRoot.settingsNetIndex === index) ? 1 : 0
                                border.color: modelData.active ? "#2f3a35" : "#3a3a42"
                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; spacing: 8
                                    Rectangle { width: 3; height: 14; radius: 2; color: modelData.active ? shellRoot.accentColor : "transparent" }
                                    Text { Layout.fillWidth: true; text: modelData.ssid; color: modelData.active ? "#f0f0f2" : "#d6d6db"; font.pixelSize: 12; font.family: "JetBrainsMono Nerd Font"; elide: Text.ElideRight }
                                    Text { text: modelData.active ? "Connected" : (modelData.security !== "" && modelData.security !== "--" ? " " : "") + modelData.signal + "%"; color: modelData.active ? shellRoot.accentColor : "#8a8a90"; font.pixelSize: 11; font.family: "JetBrainsMono Nerd Font" }
                                }
                                MouseArea {
                                    id: wnArea; anchors.fill: parent; hoverEnabled: true
                                    onEntered: shellRoot.settingsNetIndex = index
                                    onClicked: {
                                        if (modelData.active) {
                                            shellRoot.wifiPasswordSsid = ""
                                            shellRoot.wifiPassword = ""
                                            return
                                        }
                                        if (modelData.security === "" || modelData.security === "--") {
                                            shellRoot.runCmd("nmcli dev wifi connect '" + modelData.ssid.replace(/'/g, "") + "'")
                                            shellRoot.wifiPasswordSsid = ""
                                            shellRoot.wifiPassword = ""
                                        } else {
                                            // try saved connection first; show password box for manual entry if needed
                                            shellRoot.runCmd("nmcli connection up id '" + modelData.ssid.replace(/'/g, "") + "' || nmcli dev wifi connect '" + modelData.ssid.replace(/'/g, "") + "'")
                                            shellRoot.wifiPasswordSsid = modelData.ssid
                                            shellRoot.wifiPassword = ""
                                        }
                                        wifiRefreshTimer.restart()
                                        wifiRefreshTimer2.restart()
                                    }
                                }
                            }
                        }
                        Text { visible: shellRoot.wifiNetworks.length === 0; text: shellRoot.wifiEnabled ? "No networks found" : "Wi-Fi is off"; color: "#7a7a82"; font.pixelSize: 12; font.family: "JetBrainsMono Nerd Font" }
                    }

                    // Bluetooth
                    ColumnLayout {
                        visible: shellRoot.settingsSection === "bluetooth"
                        Layout.fillWidth: true
                        Layout.preferredHeight: visible ? implicitHeight : 0
                        spacing: 8
                        Rectangle {
                            Layout.fillWidth: true; implicitHeight: 42; radius: 10; color: btToggle.containsMouse ? "#26262c" : "transparent"
                            RowLayout { anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
                                Text { Layout.fillWidth: true; text: "Bluetooth"; color: "#e6e6ea"; font.pixelSize: 13; font.family: "JetBrainsMono Nerd Font" }
                                Rectangle {
                                    width: 40; height: 22; radius: 11
                                    color: shellRoot.btEnabled ? shellRoot.accentColor : "#3a3a42"
                                    Rectangle { width: 16; height: 16; radius: 8; color: shellRoot.btEnabled ? "#111116" : "#d6d6db"; anchors.verticalCenter: parent.verticalCenter; x: shellRoot.btEnabled ? parent.width - width - 3 : 3; Behavior on x { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } } }
                                }
                            }
                            MouseArea { id: btToggle; anchors.fill: parent; hoverEnabled: true; onClicked: { shellRoot.btEnabled = !shellRoot.btEnabled; shellRoot.runCmd("bluetoothctl power " + (shellRoot.btEnabled ? "on" : "off")); btRefreshTimer.restart() } }
                        }
                        Rectangle { Layout.fillWidth: true; height: 1; color: "#33333a" }
                        ListView {
                            id: btList
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.preferredHeight: 180
                            clip: true
                            spacing: 4
                            boundsBehavior: Flickable.StopAtBounds
                            model: shellRoot.btDevices
                            currentIndex: shellRoot.settingsBtIndex
                            highlightFollowsCurrentItem: true
                            onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)

                            delegate: Rectangle {
                                required property var modelData
                                required property int index
                                width: btList.width
                                implicitHeight: 34
                                radius: 8
                                color: shellRoot.settingsBtIndex === index ? "#2a2a30" : (btDevArea.containsMouse ? "#2a2a32" : "transparent")
                                border.width: shellRoot.settingsBtIndex === index ? 1 : 0
                                border.color: "#3a3a42"
                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
                                    Text { Layout.fillWidth: true; text: modelData.name; color: "#d6d6db"; font.pixelSize: 12; font.family: "JetBrainsMono Nerd Font"; elide: Text.ElideRight }
                                    Text { text: "connect"; color: "#8a8a90"; font.pixelSize: 10; font.family: "JetBrainsMono Nerd Font" }
                                }
                                MouseArea {
                                    id: btDevArea; anchors.fill: parent; hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                    onEntered: shellRoot.settingsBtIndex = index
                                    onClicked: (mouse) => {
                                        if (mouse.button === Qt.RightButton) shellRoot.runCmd("bluetoothctl disconnect " + modelData.mac)
                                        else shellRoot.runCmd("bluetoothctl connect " + modelData.mac)
                                    }
                                }
                            }
                        }
                        Text { visible: shellRoot.btDevices.length > 0; text: "Left click connect · Right click disconnect"; color: "#66666e"; font.pixelSize: 10; font.family: "JetBrainsMono Nerd Font" }
                        Text { visible: shellRoot.btDevices.length === 0; text: shellRoot.btEnabled ? "No known devices" : "Bluetooth is off"; color: "#7a7a82"; font.pixelSize: 12; font.family: "JetBrainsMono Nerd Font" }
                    }

                    // Appearance
                    ColumnLayout {
                        visible: shellRoot.settingsSection === "appearance"
                        Layout.fillWidth: true
                        Layout.preferredHeight: visible ? implicitHeight : 0
                        spacing: 8

                        Rectangle {
                            Layout.fillWidth: true; implicitHeight: 38; radius: 10
                            color: (shellRoot.settingsFocus === "content" || accentRowMa.containsMouse) ? "#232a27" : "#00000000"
                            border.width: 1
                            border.color: (shellRoot.settingsFocus === "content") ? shellRoot.accentColor : "transparent"
                            RowLayout { anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
                                Text { Layout.fillWidth: true; text: "Accent color"; color: "#d6d6db"; font.pixelSize: 13; font.family: "JetBrainsMono Nerd Font" }
                                Rectangle { width: 22; height: 22; radius: 11; color: shellRoot.accentColor; border.width: 1; border.color: "#33333a" }
                                Text { text: shellRoot.accentColor; color: "#7a7a82"; font.pixelSize: 11; font.family: "JetBrainsMono Nerd Font" }
                            }
                            MouseArea {
                                id: accentRowMa
                                anchors.fill: parent
                                hoverEnabled: true
                                onClicked: (mouse) => {
                                    var n = shellRoot.accentOptions.length + 1
                                    if (n <= 0) return
                                    if (mouse.button === Qt.RightButton) shellRoot.accentIndex = (shellRoot.accentIndex + n - 1) % n
                                    else shellRoot.accentIndex = (shellRoot.accentIndex + 1) % n
                                }
                            }
                        }
                        Row {
                            spacing: 8
                            Repeater {
                                model: shellRoot.accentOptions
                                delegate: Rectangle {
                                    required property var modelData
                                    required property int index
                                    width: 20; height: 20; radius: 10
                                    color: modelData.value
                                    border.width: shellRoot.accentIndex === index ? 2 : 1
                                    border.color: shellRoot.accentIndex === index ? "#ffffff" : "#33333a"
                                    MouseArea {
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        onClicked: shellRoot.accentIndex = index
                                    }
                                }
                            }
                            Rectangle {
                                width: 20; height: 20; radius: 10
                                color: shellRoot.customAccent
                                border.width: shellRoot.customAccentActive ? 2 : 1
                                border.color: shellRoot.customAccentActive ? "#ffffff" : "#33333a"
                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: shellRoot.accentIndex = shellRoot.accentOptions.length
                                }
                            }
                        }
                        Rectangle {
                            Layout.fillWidth: true; implicitHeight: 38; radius: 10
                            color: "#1a1a1f"
                            border.width: 1
                            border.color: customHexInput.activeFocus ? shellRoot.accentColor : "#2f2f36"
                            RowLayout { anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; spacing: 8
                                Text { Layout.fillWidth: true; text: "Custom hex"; color: "#d6d6db"; font.pixelSize: 13; font.family: "JetBrainsMono Nerd Font" }
                                Rectangle { width: 22; height: 22; radius: 11; color: shellRoot.customAccent; border.width: 1; border.color: "#33333a" }
                                TextInput {
                                    id: customHexInput
                                    Layout.preferredWidth: 84
                                    text: shellRoot.customAccent
                                    color: "#f5f5f7"
                                    font.pixelSize: 12
                                    font.family: "JetBrainsMono Nerd Font"
                                    selectByMouse: true
                                    selectionColor: shellRoot.accentColor
                                    selectedTextColor: "#18181d"
                                    onTextChanged: {
                                        var v = text.trim()
                                        if (!/^#?[0-9a-fA-F]{6}$/.test(v)) return
                                        if (v.charAt(0) !== "#") v = "#" + v
                                        v = v.toLowerCase()
                                        if (shellRoot.customAccent !== v) shellRoot.customAccent = v
                                        if (shellRoot.accentIndex !== shellRoot.accentOptions.length) shellRoot.accentIndex = shellRoot.accentOptions.length
                                    }
                                    Keys.onReturnPressed: {
                                        if (!/^#?[0-9a-fA-F]{6}$/.test(text.trim())) text = shellRoot.customAccent
                                        settingsCol.forceActiveFocus()
                                    }
                                    Keys.onEscapePressed: { text = shellRoot.customAccent; settingsCol.forceActiveFocus() }
                                }
                            }
                            Connections {
                                target: shellRoot
                                function onCustomAccentChanged() {
                                    if (!customHexInput.activeFocus && customHexInput.text !== shellRoot.customAccent) customHexInput.text = shellRoot.customAccent
                                }
                            }
                        }
                    }

                    // Default Apps
                    ColumnLayout {
                        visible: shellRoot.settingsSection === "defaults"
                        Layout.fillWidth: true
                        Layout.preferredHeight: visible ? implicitHeight : 0
                        spacing: 10

                        Repeater {
                            model: [
                                { label: "Browser", icon: "󰈹", value: shellRoot.selectedBrowser || shellRoot.defaultBrowser, applied: shellRoot.defaultBrowser },
                                { label: "File Manager", icon: "", value: shellRoot.selectedFileManager || shellRoot.defaultFileManager, applied: shellRoot.defaultFileManager }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                required property int index
                                Layout.fillWidth: true
                                implicitHeight: 52
                                radius: 10
                                color: (shellRoot.settingsFocus === "content" && shellRoot.defaultsIndex === index) ? "#232a27" : "#1a1a1f"
                                border.width: 1
                                border.color: (shellRoot.settingsFocus === "content" && shellRoot.defaultsIndex === index) ? shellRoot.accentColor : "#2f2f36"
                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; spacing: 10
                                    Text { text: modelData.icon; color: shellRoot.accentColor; font.pixelSize: 14; font.family: "JetBrainsMono Nerd Font" }
                                    Column {
                                        Layout.fillWidth: true
                                        spacing: 2
                                        Text { text: modelData.label; color: "#e6e6ea"; font.pixelSize: 13; font.family: "JetBrainsMono Nerd Font" }
                                        Text { text: "Applied: " + modelData.applied; color: "#7a7a82"; font.pixelSize: 9; font.family: "JetBrainsMono Nerd Font"; elide: Text.ElideRight; width: parent.width }
                                    }
                                    Text { text: "‹"; color: "#8a8a92"; font.pixelSize: 14; font.family: "JetBrainsMono Nerd Font" }
                                    Text { text: modelData.value; color: "#d6d6db"; font.pixelSize: 11; font.family: "JetBrainsMono Nerd Font"; elide: Text.ElideRight; Layout.preferredWidth: 180; horizontalAlignment: Text.AlignHCenter }
                                    Text { text: "›"; color: "#8a8a92"; font.pixelSize: 14; font.family: "JetBrainsMono Nerd Font" }
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onEntered: shellRoot.defaultsIndex = index
                                    onClicked: { shellRoot.defaultsIndex = index; shellRoot.settingsFocus = "content"; shellRoot.applyDefault() }
                                }
                            }
                        }

                        Text { text: "←/→ to choose · Enter/click to apply. Browser and File Manager use xdg defaults."; color: "#7a7a82"; font.pixelSize: 11; font.family: "JetBrainsMono Nerd Font"; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                    }

                    // System
                    ColumnLayout {
                        visible: shellRoot.settingsSection === "system"
                        Layout.fillWidth: true
                        Layout.preferredHeight: visible ? implicitHeight : 0
                        spacing: 8

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 52
                            radius: 10
                            color: (shellRoot.settingsFocus === "content") ? "#232a27" : (sysSudoMa.containsMouse ? "#33333a" : "transparent")
                            border.width: 1
                            border.color: (shellRoot.settingsFocus === "content") ? shellRoot.accentColor : "transparent"
                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                spacing: 10
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Text { text: "Passwordless sudo"; color: "#d6d6db"; font.pixelSize: 13; font.family: "JetBrainsMono Nerd Font" }
                                    Text { text: "Allow your user to run sudo without a password"; color: "#7a7a82"; font.pixelSize: 10; font.family: "JetBrainsMono Nerd Font"; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                                }
                                Rectangle {
                                    width: 44
                                    height: 24
                                    radius: 12
                                    color: shellRoot.passwordlessSudo ? shellRoot.accentColor : "#3a3a42"
                                    Rectangle {
                                        width: 18; height: 18; radius: 9
                                        y: 3
                                        x: shellRoot.passwordlessSudo ? parent.width - width - 3 : 3
                                        color: "#111114"
                                        Behavior on x { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                                    }
                                }
                            }
                            MouseArea {
                                id: sysSudoMa
                                anchors.fill: parent
                                hoverEnabled: true
                                onClicked: { shellRoot.settingsFocus = "content"; shellRoot.togglePasswordlessSudo() }
                            }
                        }

                        Text { text: "Uses /etc/sudoers.d/99-nopasswd-$USER. Opens a terminal to confirm with sudo."; color: "#7a7a82"; font.pixelSize: 10; font.family: "JetBrainsMono Nerd Font"; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                    }

                    Item { Layout.fillHeight: true }
                }
            }
