import QtQuick
import QtQuick.Layouts

RowLayout {
    id: settingsCol
    required property var shellRoot
    anchors.fill: parent
    anchors.margins: shellRoot.panelMarginWide
    spacing: 14
    visible: shellRoot.settingsOpen
    opacity: settingsShown ? 1 : 0
    property bool settingsShown: false
    readonly property int desiredHeight: 2 * shellRoot.panelMarginWide + Math.max(settingsSidebar.implicitHeight, settingsContent.implicitHeight)
    function snappedListHeight(count) {
        var rows = Math.max(0, Math.min(count, shellRoot.settingsListMaxRows))
        if (rows === 0) return 0
        return rows * shellRoot.settingsListRowHeight + (rows - 1) * shellRoot.settingsListRowSpacing
    }
    focus: shellRoot.settingsOpen && !(shellRoot.settingsSection === "network" && shellRoot.wifiPasswordSsid !== "")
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
            shellRoot.wifiPasswordSsid = ""
            shellRoot.wifiPassword = ""
            shellRoot.settingsSideIndex = Math.max(0, shellRoot.settingsSideIndex - 1)
            shellRoot.settingsSection = shellRoot.settingsSections[shellRoot.settingsSideIndex]
            shellRoot.refreshQuickSettings()
            settingsCol.forceActiveFocus()
            return
        }
        if (shellRoot.settingsSection === "network") shellRoot.settingsNetIndex = Math.max(0, shellRoot.settingsNetIndex - 1)
        else if (shellRoot.settingsSection === "bluetooth") shellRoot.settingsBtIndex = Math.max(0, shellRoot.settingsBtIndex - 1)
        else if (shellRoot.settingsSection === "defaults") shellRoot.defaultsIndex = Math.max(0, shellRoot.defaultsIndex - 1)
        else if (shellRoot.settingsSection === "appearance") shellRoot.accentIndex = Math.max(0, shellRoot.accentIndex - 1)
    }
    Keys.onDownPressed: {
        if (shellRoot.settingsFocus === "sidebar") {
            shellRoot.wifiPasswordSsid = ""
            shellRoot.wifiPassword = ""
            shellRoot.settingsSideIndex = Math.min(shellRoot.settingsSections.length - 1, shellRoot.settingsSideIndex + 1)
            shellRoot.settingsSection = shellRoot.settingsSections[shellRoot.settingsSideIndex]
            shellRoot.refreshQuickSettings()
            settingsCol.forceActiveFocus()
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
                var ni = Math.max(0, Math.min(shellRoot.settingsNetIndex, shellRoot.wifiNetworks.length - 1))
                shellRoot.settingsNetIndex = ni
                shellRoot.wifiActivateNetwork(shellRoot.wifiNetworks[ni])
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
        if (shellRoot.settingsSection === "network") { shellRoot.toggleWifi() }
        else if (shellRoot.settingsSection === "bluetooth") { shellRoot.btEnabled = !shellRoot.btEnabled; shellRoot.runCmd("bluetoothctl power " + (shellRoot.btEnabled ? "on" : "off")); btRefreshTimer.restart() }
        else if (shellRoot.settingsSection === "defaults") { shellRoot.applyDefault() }
        else if (shellRoot.settingsSection === "appearance") { shellRoot.applyAccent() }
        else if (shellRoot.settingsSection === "system") { shellRoot.togglePasswordlessSudo() }
    }
    function focusPanel() {
        forceActiveFocus()
        if (shellRoot.settingsSection === "network" && shellRoot.wifiPasswordSsid === "") shellRoot.refreshQuickSettings()
    }
    property int lastSectionIdx: shellRoot.settingsSections.indexOf(shellRoot.settingsSection)
    property int slideDir: 1
    property real sectionReveal: 1
    Connections {
        target: shellRoot
        function onSettingsSectionChanged() {
            var idx = shellRoot.settingsSections.indexOf(shellRoot.settingsSection)
            settingsCol.slideDir = idx >= settingsCol.lastSectionIdx ? 1 : -1
            settingsCol.lastSectionIdx = idx
            sectionAnim.restart()
        }
    }
    SequentialAnimation {
        id: sectionAnim
        PropertyAction { target: settingsCol; property: "sectionReveal"; value: 0 }
        NumberAnimation { target: settingsCol; property: "sectionReveal"; to: 1; duration: 190; easing.type: Easing.OutCubic }
    }
    Component.onCompleted: {
        if (visible) {
            settingsShown = true
            focusPanel()
        }
    }
    onVisibleChanged: {
        if (visible) focusPanel()
        else {
            settingsShown = false
            shellRoot.wifiPasswordSsid = ""
            shellRoot.wifiPassword = ""
        }
    }
    Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

    // Sidebar
    ColumnLayout {
        id: settingsSidebar
        Layout.preferredWidth: 170
        Layout.fillHeight: true
        spacing: 6

        RowLayout {
            Layout.leftMargin: 4
            Layout.bottomMargin: 2
            spacing: 9

            Rectangle {
                width: 28
                height: 28
                radius: 9
                color: shellRoot.cAccentSoft
                border.width: 1
                border.color: shellRoot.cAccentLine
                Text {
                    anchors.centerIn: parent
                    text: "󰒓"
                    color: shellRoot.cAccent
                    font.pixelSize: 14
                    font.family: "JetBrainsMono Nerd Font"
                }
            }
            Column {
                spacing: 0
                Text { text: "Settings"; color: shellRoot.cText; font.pixelSize: 17; font.family: "JetBrainsMono Nerd Font"; font.weight: Font.DemiBold }
                Text { text: "System & appearance"; color: shellRoot.cTextFaint; font.pixelSize: 9; font.family: "JetBrainsMono Nerd Font" }
            }
        }

        Item { Layout.preferredHeight: 4 }

        Repeater {
            model: [
                { id: "network", icon: "󰖩", label: "Network" },
                { id: "bluetooth", icon: "󰂯", label: "Bluetooth" },
                { id: "appearance", icon: "󰏘", label: "Appearance" },
                { id: "defaults", icon: "󰅴", label: "Default Apps" },
                { id: "system", icon: "󰒓", label: "System" }
            ]
            delegate: Rectangle {
                required property var modelData
                required property int index
                Layout.fillWidth: true
                implicitHeight: 40
                radius: 12
                color: shellRoot.settingsSection === modelData.id
                    ? (shellRoot.settingsFocus === "sidebar" ? shellRoot.cAccentSoft : shellRoot.cSurfaceRaised)
                    : (sideArea.containsMouse ? shellRoot.cHover : "transparent")
                border.width: shellRoot.settingsSection === modelData.id ? 1 : 0
                border.color: shellRoot.settingsSection === modelData.id && shellRoot.settingsFocus === "sidebar"
                    ? shellRoot.cAccentLine : shellRoot.cBorder
                Behavior on color { ColorAnimation { duration: 120 } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 10

                    Rectangle {
                        width: 3
                        height: 18
                        radius: 1.5
                        color: shellRoot.settingsSection === modelData.id ? shellRoot.cAccent : "transparent"
                    }
                    Text {
                        text: modelData.icon
                        color: shellRoot.settingsSection === modelData.id ? shellRoot.cAccent : shellRoot.cTextDim
                        font.pixelSize: 14
                        font.family: "JetBrainsMono Nerd Font"
                    }
                    Text {
                        text: modelData.label
                        color: shellRoot.settingsSection === modelData.id ? shellRoot.cText : shellRoot.cTextDim
                        font.pixelSize: 12
                        font.family: "JetBrainsMono Nerd Font"
                        font.weight: shellRoot.settingsSection === modelData.id ? Font.DemiBold : Font.Normal
                    }
                }
                MouseArea {
                    id: sideArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        shellRoot.wifiPasswordSsid = ""
                        shellRoot.wifiPassword = ""
                        shellRoot.settingsSection = modelData.id
                        shellRoot.settingsSideIndex = index
                        shellRoot.settingsFocus = "content"
                        shellRoot.refreshQuickSettings()
                        settingsCol.forceActiveFocus()
                    }
                }
            }
        }

        Item { Layout.fillHeight: true }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 24
            radius: 8
            color: shellRoot.cSurfaceInset
            border.width: 1
            border.color: shellRoot.cBorder
            Text {
                anchors.centerIn: parent
                text: shellRoot.settingsFocus === "content" ? "Esc back · Tab switch" : "Enter select · Esc close"
                color: shellRoot.cTextFaint
                font.pixelSize: 9
                font.family: "JetBrainsMono Nerd Font"
            }
        }
    }

    Rectangle { Layout.fillHeight: true; width: 1; color: shellRoot.cBorder }

    // Content
    ColumnLayout {
        id: settingsContent
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.preferredWidth: 520
        Layout.alignment: Qt.AlignTop
        spacing: 14

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            opacity: settingsCol.sectionReveal
            transform: Translate { x: (1 - settingsCol.sectionReveal) * 18 * settingsCol.slideDir }
            Text {
                text: shellRoot.settingsSection.charAt(0).toUpperCase() + shellRoot.settingsSection.slice(1)
                color: shellRoot.cText
                font.pixelSize: 20
                font.family: "JetBrainsMono Nerd Font"
                font.weight: Font.DemiBold
            }
            Text {
                Layout.fillWidth: true
                Layout.preferredHeight: 16
                text: shellRoot.settingsSection === "network" ? "Manage Wi-Fi and connections"
                      : shellRoot.settingsSection === "bluetooth" ? "Pair and manage devices"
                      : shellRoot.settingsSection === "defaults" ? "Choose default applications"
                      : shellRoot.settingsSection === "system" ? "System controls and permissions"
                      : "Wallpaper and theme"
                color: shellRoot.cTextMuted
                font.pixelSize: 11
                font.family: "JetBrainsMono Nerd Font"
                elide: Text.ElideRight
            }
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: shellRoot.cBorder }

        // Network
        ColumnLayout {
            visible: shellRoot.settingsSection === "network"
            Layout.fillWidth: true
            Layout.preferredHeight: visible ? implicitHeight : 0
            spacing: 8
            opacity: settingsCol.sectionReveal
            transform: Translate { x: (1 - settingsCol.sectionReveal) * 18 * settingsCol.slideDir }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 42
                radius: 12
                color: netToggle.containsMouse ? shellRoot.cHover : shellRoot.cSurfaceRaised
                border.width: 1
                border.color: shellRoot.cBorder
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    Text { Layout.fillWidth: true; text: "Wi-Fi"; color: shellRoot.cText; font.pixelSize: 13; font.family: "JetBrainsMono Nerd Font" }
                    Rectangle {
                        width: 40; height: 22; radius: 11
                        color: shellRoot.wifiEnabled ? shellRoot.cAccent : shellRoot.cBorderStrong
                        Behavior on color { ColorAnimation { duration: 120 } }
                        Rectangle {
                            width: 16; height: 16; radius: 8
                            color: shellRoot.wifiEnabled ? shellRoot.cToggleKnob : shellRoot.cTextDim
                            anchors.verticalCenter: parent.verticalCenter
                            x: shellRoot.wifiEnabled ? parent.width - width - 3 : 3
                            Behavior on x { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                        }
                    }
                }
                MouseArea {
                    id: netToggle
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: shellRoot.toggleWifi()
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Text { Layout.fillWidth: true; text: "Current: " + shellRoot.wifiSsid; color: shellRoot.cTextMuted; font.pixelSize: 11; font.family: "JetBrainsMono Nerd Font"; elide: Text.ElideRight }
                Rectangle {
                    visible: shellRoot.wifiSsid !== "Not connected" && shellRoot.wifiSsid !== "Wi-Fi off"
                    radius: 8
                    color: discArea.containsMouse ? shellRoot.cHover : shellRoot.cSurfaceInset
                    border.width: 1
                    border.color: shellRoot.cBorder
                    implicitWidth: discTxt.implicitWidth + 16; implicitHeight: 24
                    Text { id: discTxt; anchors.centerIn: parent; text: "Disconnect"; color: shellRoot.cTextDim; font.pixelSize: 10; font.family: "JetBrainsMono Nerd Font" }
                    MouseArea {
                        id: discArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: shellRoot.wifiDisconnect()
                    }
                }
            }

            Rectangle {
                visible: shellRoot.wifiPasswordSsid !== ""
                Layout.fillWidth: true
                implicitHeight: 40
                radius: 12
                color: shellRoot.cSurfaceInset
                border.color: wifiPassInput.activeFocus ? shellRoot.cAccentLine : shellRoot.cBorder
                border.width: 1
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 8
                    spacing: 8
                    Text { text: shellRoot.wifiPasswordSsid; color: shellRoot.cTextDim; font.pixelSize: 11; font.family: "JetBrainsMono Nerd Font"; elide: Text.ElideRight; Layout.preferredWidth: 120 }
                    TextInput {
                        id: wifiPassInput
                        Layout.fillWidth: true
                        text: shellRoot.wifiPassword
                        color: shellRoot.cText
                        selectionColor: shellRoot.cAccent
                        selectedTextColor: shellRoot.cOnAccent
                        font.pixelSize: 12
                        font.family: "JetBrainsMono Nerd Font"
                        echoMode: TextInput.Password
                        focus: shellRoot.wifiPasswordSsid !== ""
                        onTextChanged: shellRoot.wifiPassword = text
                        Keys.onReturnPressed: {
                            shellRoot.wifiSubmitPassword()
                            settingsCol.forceActiveFocus()
                        }
                        Keys.onEscapePressed: {
                            shellRoot.wifiPassword = ""
                            shellRoot.wifiPasswordSsid = ""
                            settingsCol.forceActiveFocus()
                        }
                    }
                    Rectangle {
                        radius: 9
                        color: shellRoot.cAccent
                        implicitWidth: 68
                        implicitHeight: 28
                        Text { anchors.centerIn: parent; text: "Connect"; color: shellRoot.cOnAccentLabel; font.pixelSize: 10; font.family: "JetBrainsMono Nerd Font"; font.weight: Font.Bold }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                shellRoot.wifiSubmitPassword()
                                settingsCol.forceActiveFocus()
                            }
                        }
                    }
                }
            }

            Rectangle { Layout.fillWidth: true; height: 1; color: shellRoot.cBorder }

            ListView {
                id: wifiList
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.preferredHeight: settingsCol.snappedListHeight(shellRoot.wifiNetworks.length)
                implicitHeight: settingsCol.snappedListHeight(shellRoot.wifiNetworks.length)
                clip: true
                spacing: shellRoot.settingsListRowSpacing
                boundsBehavior: Flickable.StopAtBounds
                model: shellRoot.wifiNetworks
                currentIndex: shellRoot.settingsNetIndex
                highlightFollowsCurrentItem: true
                onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)

                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    width: wifiList.width
                    height: shellRoot.settingsListRowHeight
                    radius: 10
                    color: modelData.active
                        ? shellRoot.cAccentSoft
                        : (shellRoot.settingsNetIndex === index ? shellRoot.cSurfaceRaised : (wnArea.containsMouse ? shellRoot.cHover : "transparent"))
                    border.width: (modelData.active || shellRoot.settingsNetIndex === index) ? 1 : 0
                    border.color: modelData.active ? shellRoot.cAccentLine : shellRoot.cBorder
                    Behavior on color { ColorAnimation { duration: 100 } }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 8
                        Rectangle { width: 3; height: 16; radius: 1.5; color: modelData.active ? shellRoot.cAccent : "transparent" }
                        Text { Layout.fillWidth: true; text: modelData.ssid; color: modelData.active ? shellRoot.cText : shellRoot.cTextDim; font.pixelSize: 12; font.family: "JetBrainsMono Nerd Font"; elide: Text.ElideRight }
                        Text {
                            text: modelData.active ? "Connected" : (modelData.security !== "" && modelData.security !== "--" ? " " : "") + modelData.signal + "%"
                            color: modelData.active ? shellRoot.cAccent : shellRoot.cTextMuted
                            font.pixelSize: 11
                            font.family: "JetBrainsMono Nerd Font"
                        }
                    }
                    MouseArea {
                        id: wnArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: shellRoot.settingsNetIndex = index
                        onClicked: shellRoot.wifiActivateNetwork(modelData)
                    }
                }
            }
            Text { visible: shellRoot.wifiNetworks.length === 0; text: shellRoot.wifiEnabled ? "No networks found" : "Wi-Fi is off"; color: shellRoot.cTextFaint; font.pixelSize: 12; font.family: "JetBrainsMono Nerd Font" }
        }

        // Bluetooth
        ColumnLayout {
            visible: shellRoot.settingsSection === "bluetooth"
            Layout.fillWidth: true
            Layout.preferredHeight: visible ? implicitHeight : 0
            spacing: 8
            opacity: settingsCol.sectionReveal
            transform: Translate { x: (1 - settingsCol.sectionReveal) * 18 * settingsCol.slideDir }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 42
                radius: 12
                color: btToggle.containsMouse ? shellRoot.cHover : shellRoot.cSurfaceRaised
                border.width: 1
                border.color: shellRoot.cBorder
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    Text { Layout.fillWidth: true; text: "Bluetooth"; color: shellRoot.cText; font.pixelSize: 13; font.family: "JetBrainsMono Nerd Font" }
                    Rectangle {
                        width: 40; height: 22; radius: 11
                        color: shellRoot.btEnabled ? shellRoot.cAccent : shellRoot.cBorderStrong
                        Behavior on color { ColorAnimation { duration: 120 } }
                        Rectangle {
                            width: 16; height: 16; radius: 8
                            color: shellRoot.btEnabled ? shellRoot.cToggleKnob : shellRoot.cTextDim
                            anchors.verticalCenter: parent.verticalCenter
                            x: shellRoot.btEnabled ? parent.width - width - 3 : 3
                            Behavior on x { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                        }
                    }
                }
                MouseArea {
                    id: btToggle
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { shellRoot.btEnabled = !shellRoot.btEnabled; shellRoot.runCmd("bluetoothctl power " + (shellRoot.btEnabled ? "on" : "off")); btRefreshTimer.restart() }
                }
            }
            Rectangle { Layout.fillWidth: true; height: 1; color: shellRoot.cBorder }

            ListView {
                id: btList
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.preferredHeight: settingsCol.snappedListHeight(shellRoot.btDevices.length)
                implicitHeight: settingsCol.snappedListHeight(shellRoot.btDevices.length)
                clip: true
                spacing: shellRoot.settingsListRowSpacing
                boundsBehavior: Flickable.StopAtBounds
                model: shellRoot.btDevices
                currentIndex: shellRoot.settingsBtIndex
                highlightFollowsCurrentItem: true
                onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)

                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    width: btList.width
                    height: shellRoot.settingsListRowHeight
                    radius: 10
                    color: shellRoot.settingsBtIndex === index ? shellRoot.cSurfaceRaised : (btDevArea.containsMouse ? shellRoot.cHover : "transparent")
                    border.width: shellRoot.settingsBtIndex === index ? 1 : 0
                    border.color: shellRoot.cBorder
                    Behavior on color { ColorAnimation { duration: 100 } }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 8
                        Rectangle { width: 3; height: 16; radius: 1.5; color: shellRoot.settingsBtIndex === index ? shellRoot.cAccent : "transparent" }
                        Text { Layout.fillWidth: true; text: modelData.name; color: shellRoot.settingsBtIndex === index ? shellRoot.cText : shellRoot.cTextDim; font.pixelSize: 12; font.family: "JetBrainsMono Nerd Font"; elide: Text.ElideRight }
                        Text { text: "connect"; color: shellRoot.cTextMuted; font.pixelSize: 10; font.family: "JetBrainsMono Nerd Font" }
                    }
                    MouseArea {
                        id: btDevArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onEntered: shellRoot.settingsBtIndex = index
                        onClicked: (mouse) => {
                            if (mouse.button === Qt.RightButton) shellRoot.runCmd("bluetoothctl disconnect " + modelData.mac)
                            else shellRoot.runCmd("bluetoothctl connect " + modelData.mac)
                        }
                    }
                }
            }
            Text { visible: shellRoot.btDevices.length > 0; text: "Left click connect · Right click disconnect"; color: shellRoot.cTextFaint; font.pixelSize: 10; font.family: "JetBrainsMono Nerd Font" }
            Text { visible: shellRoot.btDevices.length === 0; text: shellRoot.btEnabled ? "No known devices" : "Bluetooth is off"; color: shellRoot.cTextFaint; font.pixelSize: 12; font.family: "JetBrainsMono Nerd Font" }
        }

        // Appearance
        ColumnLayout {
            visible: shellRoot.settingsSection === "appearance"
            Layout.fillWidth: true
            Layout.preferredHeight: visible ? implicitHeight : 0
            spacing: 10
            opacity: settingsCol.sectionReveal
            transform: Translate { x: (1 - settingsCol.sectionReveal) * 18 * settingsCol.slideDir }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 40
                radius: 12
                color: (shellRoot.settingsFocus === "content" || accentRowMa.containsMouse) ? shellRoot.cAccentSoft : shellRoot.cSurfaceInset
                border.width: 1
                border.color: shellRoot.settingsFocus === "content" ? shellRoot.cAccentLine : shellRoot.cBorder
                Behavior on color { ColorAnimation { duration: 120 } }
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 8
                    Text { Layout.fillWidth: true; text: "Accent color"; color: shellRoot.cTextDim; font.pixelSize: 13; font.family: "JetBrainsMono Nerd Font" }
                    Rectangle { width: 22; height: 22; radius: 11; color: shellRoot.cAccent; border.width: 2; border.color: shellRoot.cBorderStrong }
                    Text { text: shellRoot.accentColor; color: shellRoot.cTextMuted; font.pixelSize: 11; font.family: "JetBrainsMono Nerd Font" }
                }
                MouseArea {
                    id: accentRowMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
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
                        width: 24; height: 24; radius: 12
                        color: modelData.value
                        border.width: shellRoot.accentIndex === index ? 2 : 1
                        border.color: shellRoot.accentIndex === index ? shellRoot.cText : shellRoot.cBorderStrong
                        scale: swMa.containsMouse ? 1.12 : 1
                        Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                        MouseArea {
                            id: swMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: shellRoot.accentIndex = index
                        }
                    }
                }
                Rectangle {
                    width: 24; height: 24; radius: 12
                    color: shellRoot.customAccent
                    border.width: shellRoot.customAccentActive ? 2 : 1
                    border.color: shellRoot.customAccentActive ? shellRoot.cText : shellRoot.cBorderStrong
                    scale: customSwMa.containsMouse ? 1.12 : 1
                    Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                    MouseArea {
                        id: customSwMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: shellRoot.accentIndex = shellRoot.accentOptions.length
                    }
                }
            }
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 40
                radius: 12
                color: shellRoot.cSurfaceInset
                border.width: 1
                border.color: customHexInput.activeFocus ? shellRoot.cAccentLine : shellRoot.cBorder
                Behavior on border.color { ColorAnimation { duration: 120 } }
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 8
                    Text { Layout.fillWidth: true; text: "Custom hex"; color: shellRoot.cTextDim; font.pixelSize: 13; font.family: "JetBrainsMono Nerd Font" }
                    Rectangle { width: 22; height: 22; radius: 11; color: shellRoot.customAccent; border.width: 1; border.color: shellRoot.cBorderStrong }
                    TextInput {
                        id: customHexInput
                        Layout.preferredWidth: 84
                        text: shellRoot.customAccent
                        color: shellRoot.cText
                        font.pixelSize: 12
                        font.family: "JetBrainsMono Nerd Font"
                        selectByMouse: true
                        selectionColor: shellRoot.cAccent
                        selectedTextColor: shellRoot.cOnAccent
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
            opacity: settingsCol.sectionReveal
            transform: Translate { x: (1 - settingsCol.sectionReveal) * 18 * settingsCol.slideDir }

            Repeater {
                model: [
                    { label: "Browser", icon: "󰈹", value: shellRoot.selectedBrowser || shellRoot.defaultBrowser, applied: shellRoot.defaultBrowser },
                    { label: "File Manager", icon: "", value: shellRoot.selectedFileManager || shellRoot.defaultFileManager, applied: shellRoot.defaultFileManager }
                ]
                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    Layout.fillWidth: true
                    implicitHeight: 56
                    radius: 12
                    color: (shellRoot.settingsFocus === "content" && shellRoot.defaultsIndex === index) ? shellRoot.cAccentSoft : shellRoot.cSurfaceRaised
                    border.width: 1
                    border.color: (shellRoot.settingsFocus === "content" && shellRoot.defaultsIndex === index) ? shellRoot.cAccentLine : shellRoot.cBorder
                    Behavior on color { ColorAnimation { duration: 120 } }
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 10
                        Rectangle {
                            width: 28; height: 28; radius: 9
                            color: shellRoot.cSurfaceInset
                            border.width: 1
                            border.color: shellRoot.cBorder
                            Text { anchors.centerIn: parent; text: modelData.icon; color: shellRoot.cAccent; font.pixelSize: 14; font.family: "JetBrainsMono Nerd Font" }
                        }
                        Column {
                            Layout.fillWidth: true
                            spacing: 2
                            Text { text: modelData.label; color: shellRoot.cText; font.pixelSize: 13; font.family: "JetBrainsMono Nerd Font" }
                            Text { text: "Applied: " + modelData.applied; color: shellRoot.cTextFaint; font.pixelSize: 9; font.family: "JetBrainsMono Nerd Font"; elide: Text.ElideRight; width: parent.width }
                        }
                        Text { text: "‹"; color: shellRoot.cTextMuted; font.pixelSize: 14; font.family: "JetBrainsMono Nerd Font" }
                        Text { text: modelData.value; color: shellRoot.cTextDim; font.pixelSize: 11; font.family: "JetBrainsMono Nerd Font"; elide: Text.ElideRight; Layout.preferredWidth: 180; horizontalAlignment: Text.AlignHCenter }
                        Text { text: "›"; color: shellRoot.cTextMuted; font.pixelSize: 14; font.family: "JetBrainsMono Nerd Font" }
                    }
                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: shellRoot.defaultsIndex = index
                        onClicked: { shellRoot.defaultsIndex = index; shellRoot.settingsFocus = "content"; shellRoot.applyDefault() }
                    }
                }
            }

            Text { text: "←/→ to choose · Enter/click to apply. Browser and File Manager use xdg defaults."; color: shellRoot.cTextFaint; font.pixelSize: 11; font.family: "JetBrainsMono Nerd Font"; wrapMode: Text.WordWrap; Layout.fillWidth: true }
        }

        // System
        ColumnLayout {
            visible: shellRoot.settingsSection === "system"
            Layout.fillWidth: true
            Layout.preferredHeight: visible ? implicitHeight : 0
            spacing: 8
            opacity: settingsCol.sectionReveal
            transform: Translate { x: (1 - settingsCol.sectionReveal) * 18 * settingsCol.slideDir }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 56
                radius: 12
                color: (shellRoot.settingsFocus === "content")
                    ? shellRoot.cAccentSoft
                    : (sysSudoMa.containsMouse ? shellRoot.cHover : shellRoot.cSurfaceRaised)
                border.width: 1
                border.color: (shellRoot.settingsFocus === "content") ? shellRoot.cAccentLine : shellRoot.cBorder
                Behavior on color { ColorAnimation { duration: 120 } }
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 10
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        Text { text: "Passwordless sudo"; color: shellRoot.cText; font.pixelSize: 13; font.family: "JetBrainsMono Nerd Font" }
                        Text { text: "Allow your user to run sudo without a password"; color: shellRoot.cTextMuted; font.pixelSize: 10; font.family: "JetBrainsMono Nerd Font"; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                    }
                    Rectangle {
                        width: 44
                        height: 24
                        radius: 12
                        color: shellRoot.passwordlessSudo ? shellRoot.cAccent : shellRoot.cBorderStrong
                        Behavior on color { ColorAnimation { duration: 120 } }
                        Rectangle {
                            width: 18; height: 18; radius: 9
                            y: 3
                            x: shellRoot.passwordlessSudo ? parent.width - width - 3 : 3
                            color: shellRoot.cToggleKnobSystem
                            Behavior on x { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                        }
                    }
                }
                MouseArea {
                    id: sysSudoMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { shellRoot.settingsFocus = "content"; shellRoot.togglePasswordlessSudo() }
                }
            }

            Text { text: "Uses /etc/sudoers.d/99-nopasswd-$USER. Opens a terminal to confirm with sudo."; color: shellRoot.cTextFaint; font.pixelSize: 10; font.family: "JetBrainsMono Nerd Font"; wrapMode: Text.WordWrap; Layout.fillWidth: true }
        }

        Item { Layout.fillHeight: true }
    }
}
