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
    property bool nightLightFocused: false
    readonly property int desiredHeight: 2 * shellRoot.panelMarginWide + Math.max(settingsSidebar.implicitHeight, settingsContent.implicitHeight)
    function snappedListHeight(count) {
        var rows = Math.max(0, Math.min(count, shellRoot.settingsListMaxRows))
        if (rows === 0) return 0
        return rows * shellRoot.settingsListRowHeight + (rows - 1) * shellRoot.settingsListRowSpacing
    }
    function fmtTimeout(sec) {
        var s = Math.max(0, Math.round(Number(sec) || 0))
        var m = Math.floor(s / 60)
        var r = s % 60
        return m + ":" + (r < 10 ? "0" : "") + r
    }
    function activateSystemCard() {
        var i = shellRoot.settingsSystemIndex
        if (i === 0) shellRoot.cycleBatteryLimit(1)
        else if (i === 1) shellRoot.cyclePowerProfile()
        else if (i === 2) shellRoot.toggleTouchpadField("enabled")
        else if (i === 3) shellRoot.toggleTouchpadField("tap_to_click")
        else if (i === 4) shellRoot.toggleTouchpadField("natural_scroll")
        else if (i === 5) shellRoot.toggleTouchpadField("auto_disable")
        else if (i === 7) shellRoot.toggleCaffeine()
        else if (i === 8) shellRoot.togglePasswordlessSudo()
    }
    focus: shellRoot.settingsOpen && !(shellRoot.settingsSection === "network" && shellRoot.wifiPasswordSsid !== "")
    Keys.onEscapePressed: {
        if (shellRoot.settingsFocus === "content") shellRoot.settingsFocus = "sidebar"
        else shellRoot.closeSettings()
    }
    Keys.onLeftPressed: {
        if (shellRoot.settingsFocus === "sidebar") return
        if (shellRoot.settingsSection === "defaults") { shellRoot.cycleDefault(-1); return }
        if (shellRoot.settingsSection === "appearance") {
            if (settingsCol.nightLightFocused) return
            shellRoot.accentIndex = Math.max(0, shellRoot.accentIndex - 1)
            return
        }
        if (shellRoot.settingsSection === "system") {
            if (shellRoot.settingsSystemIndex === 0) shellRoot.cycleBatteryLimit(-1)
            return
        }
        shellRoot.settingsFocus = "sidebar"
    }
    Keys.onRightPressed: {
        if (shellRoot.settingsFocus === "sidebar") { shellRoot.settingsFocus = "content"; return }
        if (shellRoot.settingsSection === "defaults") { shellRoot.cycleDefault(1); return }
        if (shellRoot.settingsSection === "appearance") {
            if (settingsCol.nightLightFocused) return
            shellRoot.accentIndex = Math.min(shellRoot.accentOptions.length, shellRoot.accentIndex + 1)
            return
        }
        if (shellRoot.settingsSection === "system") {
            if (shellRoot.settingsSystemIndex === 0) shellRoot.cycleBatteryLimit(1)
            else if (shellRoot.settingsSystemIndex === 1) shellRoot.cyclePowerProfile()
            return
        }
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
        else if (shellRoot.settingsSection === "appearance") {
            if (settingsCol.nightLightFocused) settingsCol.nightLightFocused = false
            else shellRoot.accentIndex = Math.max(0, shellRoot.accentIndex - 1)
        }
        else if (shellRoot.settingsSection === "system") shellRoot.settingsSystemIndex = Math.max(0, shellRoot.settingsSystemIndex - 1)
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
        else if (shellRoot.settingsSection === "appearance") {
            if (!settingsCol.nightLightFocused) {
                if (shellRoot.accentIndex < shellRoot.accentOptions.length) shellRoot.accentIndex = shellRoot.accentIndex + 1
                else settingsCol.nightLightFocused = true
            }
        }
        else if (shellRoot.settingsSection === "system") shellRoot.settingsSystemIndex = Math.min(shellRoot.systemCardCount - 1, shellRoot.settingsSystemIndex + 1)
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
            if (settingsCol.nightLightFocused) shellRoot.toggleNightLight()
            else shellRoot.applyAccent()
        } else if (shellRoot.settingsSection === "defaults") {
            shellRoot.applyDefault()
        } else if (shellRoot.settingsSection === "system") {
            settingsCol.activateSystemCard()
        }
    }
    Keys.onSpacePressed: {
        if (shellRoot.settingsFocus === "sidebar") { shellRoot.settingsFocus = "content"; return }
        if (shellRoot.settingsSection === "network") { shellRoot.toggleWifi() }
        else if (shellRoot.settingsSection === "bluetooth") { shellRoot.btEnabled = !shellRoot.btEnabled; shellRoot.runCmd("bluetoothctl power " + (shellRoot.btEnabled ? "on" : "off")); btRefreshTimer.restart() }
        else if (shellRoot.settingsSection === "defaults") { shellRoot.applyDefault() }
        else if (shellRoot.settingsSection === "appearance") {
            if (settingsCol.nightLightFocused) shellRoot.toggleNightLight()
            else shellRoot.applyAccent()
        }
        else if (shellRoot.settingsSection === "system") { settingsCol.activateSystemCard() }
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
            settingsCol.nightLightFocused = false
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
                        shellRoot.settingsSystemIndex = 0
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

            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: settingsCol.snappedListHeight(shellRoot.wifiNetworks.length)
                implicitHeight: settingsCol.snappedListHeight(shellRoot.wifiNetworks.length)
                spacing: 7

                ListView {
                    id: wifiList
                    Layout.fillWidth: true
                    Layout.fillHeight: true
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

                OrbitScrollBar {
                    Layout.preferredWidth: 5
                    Layout.fillHeight: true
                    flick: wifiList
                    theme: shellRoot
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

            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: settingsCol.snappedListHeight(shellRoot.btDevices.length)
                implicitHeight: settingsCol.snappedListHeight(shellRoot.btDevices.length)
                spacing: 7

                ListView {
                    id: btList
                    Layout.fillWidth: true
                    Layout.fillHeight: true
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

                OrbitScrollBar {
                    Layout.preferredWidth: 5
                    Layout.fillHeight: true
                    flick: btList
                    theme: shellRoot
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
                color: ((shellRoot.settingsFocus === "content" && !settingsCol.nightLightFocused) || accentRowMa.containsMouse) ? shellRoot.cAccentSoft : shellRoot.cSurfaceInset
                border.width: 1
                border.color: (shellRoot.settingsFocus === "content" && !settingsCol.nightLightFocused) ? shellRoot.cAccentLine : shellRoot.cBorder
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
                        settingsCol.nightLightFocused = false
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
                            onClicked: { settingsCol.nightLightFocused = false; shellRoot.accentIndex = index }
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
                        onClicked: { settingsCol.nightLightFocused = false; shellRoot.accentIndex = shellRoot.accentOptions.length }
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

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 48
                radius: 12
                color: settingsCol.nightLightFocused
                    ? shellRoot.cAccentSoft
                    : (nightLightMa.containsMouse ? shellRoot.cHover : shellRoot.cSurfaceRaised)
                border.width: 1
                border.color: settingsCol.nightLightFocused ? shellRoot.cAccentLine : shellRoot.cBorder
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
                        Text {
                            anchors.centerIn: parent
                            text: "󰖔"
                            color: shellRoot.nightLightEnabled ? shellRoot.cAccent : shellRoot.cTextMuted
                            font.pixelSize: 14
                            font.family: "JetBrainsMono Nerd Font"
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Text { text: "Night light"; color: shellRoot.cText; font.pixelSize: 13; font.family: "JetBrainsMono Nerd Font" }
                        Text {
                            text: (shellRoot.nightLightEnabled ? (shellRoot.nightLightActive ? "Active" : "Scheduled") : "Off")
                                  + " · warm filter " + shellRoot.nightLightStart + "–" + shellRoot.nightLightEnd
                            color: shellRoot.cTextMuted
                            font.pixelSize: 10
                            font.family: "JetBrainsMono Nerd Font"
                        }
                    }
                    Rectangle {
                        width: 44
                        height: 24
                        radius: 12
                        color: shellRoot.nightLightEnabled ? shellRoot.cAccent : shellRoot.cBorderStrong
                        Behavior on color { ColorAnimation { duration: 120 } }
                        Rectangle {
                            width: 18; height: 18; radius: 9
                            y: 3
                            x: shellRoot.nightLightEnabled ? parent.width - width - 3 : 3
                            color: shellRoot.cToggleKnobSystem
                            Behavior on x { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                        }
                    }
                }
                MouseArea {
                    id: nightLightMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        shellRoot.settingsFocus = "content"
                        settingsCol.nightLightFocused = true
                        shellRoot.toggleNightLight()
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

            // 0 — Battery care
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 66
                radius: 12
                color: (shellRoot.settingsFocus === "content" && shellRoot.settingsSystemIndex === 0)
                    ? shellRoot.cAccentSoft
                    : (batCareMa.containsMouse ? shellRoot.cHover : shellRoot.cSurfaceRaised)
                border.width: 1
                border.color: (shellRoot.settingsFocus === "content" && shellRoot.settingsSystemIndex === 0) ? shellRoot.cAccentLine : shellRoot.cBorder
                Behavior on color { ColorAnimation { duration: 120 } }

                MouseArea {
                    id: batCareMa
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: { shellRoot.settingsFocus = "content"; shellRoot.settingsSystemIndex = 0 }
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 10
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        Text { text: "Battery charge limit"; color: shellRoot.cText; font.pixelSize: 13; font.family: "JetBrainsMono Nerd Font" }
                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: (shellRoot.batteryHealth > 0 ? shellRoot.batteryHealth.toFixed(1) + "% health" : "Health --")
                                  + " · " + shellRoot.batteryCycles + " cycles"
                                  + (shellRoot.batteryApplied > 0 ? " · active " + shellRoot.batteryApplied + "%" : "")
                            color: shellRoot.cTextMuted
                            font.pixelSize: 10
                            font.family: "JetBrainsMono Nerd Font"
                        }
                    }
                    Row {
                        spacing: 6
                        Repeater {
                            model: shellRoot.batteryLimitOptions
                            delegate: Rectangle {
                                required property var modelData
                                width: 40
                                height: 26
                                radius: 8
                                color: shellRoot.batteryLimit === modelData ? shellRoot.cAccent : shellRoot.cSurfaceInset
                                border.width: 1
                                border.color: shellRoot.batteryLimit === modelData ? shellRoot.cAccent : shellRoot.cBorderStrong
                                Behavior on color { ColorAnimation { duration: 120 } }
                                Text {
                                    anchors.centerIn: parent
                                    text: modelData + "%"
                                    color: shellRoot.batteryLimit === modelData ? shellRoot.cOnAccentLabel : shellRoot.cTextDim
                                    font.pixelSize: 10
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.weight: Font.DemiBold
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: (mouse) => {
                                        mouse.accepted = true
                                        shellRoot.settingsFocus = "content"
                                        shellRoot.settingsSystemIndex = 0
                                        shellRoot.setBatteryLimit(modelData)
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // 1 — Power profile
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 56
                radius: 12
                color: (shellRoot.settingsFocus === "content" && shellRoot.settingsSystemIndex === 1)
                    ? shellRoot.cAccentSoft
                    : (powerCardMa.containsMouse ? shellRoot.cHover : shellRoot.cSurfaceRaised)
                border.width: 1
                border.color: (shellRoot.settingsFocus === "content" && shellRoot.settingsSystemIndex === 1) ? shellRoot.cAccentLine : shellRoot.cBorder
                Behavior on color { ColorAnimation { duration: 120 } }

                MouseArea {
                    id: powerCardMa
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: { shellRoot.settingsFocus = "content"; shellRoot.settingsSystemIndex = 1 }
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 10
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        Text { text: "Power profile"; color: shellRoot.cText; font.pixelSize: 13; font.family: "JetBrainsMono Nerd Font" }
                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: shellRoot.powerProfileLabel
                                  + " · " + (shellRoot.powerAc ? "AC" : "battery")
                                  + " · " + shellRoot.powerWatts.toFixed(1) + " W"
                                  + (shellRoot.powerOverride ? " · manual override" : "")
                            color: shellRoot.cTextMuted
                            font.pixelSize: 10
                            font.family: "JetBrainsMono Nerd Font"
                        }
                    }
                    Rectangle {
                        implicitWidth: powerChipText.implicitWidth + 20
                        implicitHeight: 26
                        radius: 9
                        color: shellRoot.cAccentSoft
                        border.width: 1
                        border.color: shellRoot.cAccentLine
                        Text {
                            id: powerChipText
                            anchors.centerIn: parent
                            text: "󰓅 " + shellRoot.powerProfileLabel
                            color: shellRoot.cAccent
                            font.pixelSize: 10
                            font.family: "JetBrainsMono Nerd Font"
                            font.weight: Font.DemiBold
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: (mouse) => {
                                mouse.accepted = true
                                shellRoot.settingsFocus = "content"
                                shellRoot.settingsSystemIndex = 1
                                shellRoot.cyclePowerProfile()
                            }
                        }
                    }
                }
            }

            // 2 — Touchpad master
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 56
                radius: 12
                color: (shellRoot.settingsFocus === "content" && shellRoot.settingsSystemIndex === 2)
                    ? shellRoot.cAccentSoft
                    : (tpCardMa.containsMouse ? shellRoot.cHover : shellRoot.cSurfaceRaised)
                border.width: 1
                border.color: (shellRoot.settingsFocus === "content" && shellRoot.settingsSystemIndex === 2) ? shellRoot.cAccentLine : shellRoot.cBorder
                Behavior on color { ColorAnimation { duration: 120 } }

                MouseArea {
                    id: tpCardMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        shellRoot.settingsFocus = "content"
                        shellRoot.settingsSystemIndex = 2
                        shellRoot.toggleTouchpadField("enabled")
                    }
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 10
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        Text { text: "Touchpad"; color: shellRoot.cText; font.pixelSize: 13; font.family: "JetBrainsMono Nerd Font" }
                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: (!shellRoot.touchpadEnabled
                                ? "Off"
                                : ((shellRoot.touchpadAutoDisable && shellRoot.touchpadMousePresent) ? "Paused · mouse connected" : "On"))
                                  + (shellRoot.touchpadDevice !== "" ? " · " + shellRoot.touchpadDevice : "")
                            color: shellRoot.cTextMuted
                            font.pixelSize: 10
                            font.family: "JetBrainsMono Nerd Font"
                        }
                    }
                    Rectangle {
                        width: 44
                        height: 24
                        radius: 12
                        color: shellRoot.touchpadEnabled ? shellRoot.cAccent : shellRoot.cBorderStrong
                        Behavior on color { ColorAnimation { duration: 120 } }
                        Rectangle {
                            width: 18; height: 18; radius: 9
                            y: 3
                            x: shellRoot.touchpadEnabled ? parent.width - width - 3 : 3
                            color: shellRoot.cToggleKnobSystem
                            Behavior on x { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                        }
                    }
                }
            }

            // 3 — Tap to click
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 42
                radius: 12
                color: (shellRoot.settingsFocus === "content" && shellRoot.settingsSystemIndex === 3)
                    ? shellRoot.cAccentSoft
                    : (tapCardMa.containsMouse ? shellRoot.cHover : shellRoot.cSurfaceRaised)
                border.width: 1
                border.color: (shellRoot.settingsFocus === "content" && shellRoot.settingsSystemIndex === 3) ? shellRoot.cAccentLine : shellRoot.cBorder
                Behavior on color { ColorAnimation { duration: 120 } }
                MouseArea {
                    id: tapCardMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { shellRoot.settingsFocus = "content"; shellRoot.settingsSystemIndex = 3; shellRoot.toggleTouchpadField("tap_to_click") }
                }
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 10
                    Text { Layout.fillWidth: true; text: "Tap to click"; color: shellRoot.cText; font.pixelSize: 12; font.family: "JetBrainsMono Nerd Font" }
                    Rectangle {
                        width: 44; height: 24; radius: 12
                        color: shellRoot.touchpadTap ? shellRoot.cAccent : shellRoot.cBorderStrong
                        Behavior on color { ColorAnimation { duration: 120 } }
                        Rectangle {
                            width: 18; height: 18; radius: 9; y: 3
                            x: shellRoot.touchpadTap ? parent.width - width - 3 : 3
                            color: shellRoot.cToggleKnobSystem
                            Behavior on x { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                        }
                    }
                }
            }

            // 4 — Natural scroll
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 42
                radius: 12
                color: (shellRoot.settingsFocus === "content" && shellRoot.settingsSystemIndex === 4)
                    ? shellRoot.cAccentSoft
                    : (natCardMa.containsMouse ? shellRoot.cHover : shellRoot.cSurfaceRaised)
                border.width: 1
                border.color: (shellRoot.settingsFocus === "content" && shellRoot.settingsSystemIndex === 4) ? shellRoot.cAccentLine : shellRoot.cBorder
                Behavior on color { ColorAnimation { duration: 120 } }
                MouseArea {
                    id: natCardMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { shellRoot.settingsFocus = "content"; shellRoot.settingsSystemIndex = 4; shellRoot.toggleTouchpadField("natural_scroll") }
                }
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 10
                    Text { Layout.fillWidth: true; text: "Natural scroll"; color: shellRoot.cText; font.pixelSize: 12; font.family: "JetBrainsMono Nerd Font" }
                    Rectangle {
                        width: 44; height: 24; radius: 12
                        color: shellRoot.touchpadNatural ? shellRoot.cAccent : shellRoot.cBorderStrong
                        Behavior on color { ColorAnimation { duration: 120 } }
                        Rectangle {
                            width: 18; height: 18; radius: 9; y: 3
                            x: shellRoot.touchpadNatural ? parent.width - width - 3 : 3
                            color: shellRoot.cToggleKnobSystem
                            Behavior on x { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                        }
                    }
                }
            }

            // 5 — Auto-disable with mouse
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 42
                radius: 12
                color: (shellRoot.settingsFocus === "content" && shellRoot.settingsSystemIndex === 5)
                    ? shellRoot.cAccentSoft
                    : (autoCardMa.containsMouse ? shellRoot.cHover : shellRoot.cSurfaceRaised)
                border.width: 1
                border.color: (shellRoot.settingsFocus === "content" && shellRoot.settingsSystemIndex === 5) ? shellRoot.cAccentLine : shellRoot.cBorder
                Behavior on color { ColorAnimation { duration: 120 } }
                MouseArea {
                    id: autoCardMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { shellRoot.settingsFocus = "content"; shellRoot.settingsSystemIndex = 5; shellRoot.toggleTouchpadField("auto_disable") }
                }
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 10
                    Text { Layout.fillWidth: true; text: "Auto-disable with mouse"; color: shellRoot.cText; font.pixelSize: 12; font.family: "JetBrainsMono Nerd Font" }
                    Rectangle {
                        width: 44; height: 24; radius: 12
                        color: shellRoot.touchpadAutoDisable ? shellRoot.cAccent : shellRoot.cBorderStrong
                        Behavior on color { ColorAnimation { duration: 120 } }
                        Rectangle {
                            width: 18; height: 18; radius: 9; y: 3
                            x: shellRoot.touchpadAutoDisable ? parent.width - width - 3 : 3
                            color: shellRoot.cToggleKnobSystem
                            Behavior on x { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                        }
                    }
                }
            }

            // 6 — Thermals
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 56
                radius: 12
                color: (shellRoot.settingsFocus === "content" && shellRoot.settingsSystemIndex === 6)
                    ? shellRoot.cAccentSoft
                    : shellRoot.cSurfaceRaised
                border.width: 1
                border.color: (shellRoot.settingsFocus === "content" && shellRoot.settingsSystemIndex === 6) ? shellRoot.cAccentLine : shellRoot.cBorder
                Behavior on color { ColorAnimation { duration: 120 } }
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: { shellRoot.settingsFocus = "content"; shellRoot.settingsSystemIndex = 6 }
                }
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 10
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        Text { text: "Thermals"; color: shellRoot.cText; font.pixelSize: 13; font.family: "JetBrainsMono Nerd Font" }
                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: "CPU " + (shellRoot.cpuTempC > 0 ? Math.round(shellRoot.cpuTempC) + " °C" : "-- °C")
                                  + " · fan " + (shellRoot.fanPath !== "" ? shellRoot.fanRpm + " rpm" : "-- rpm")
                            color: shellRoot.cTextMuted
                            font.pixelSize: 10
                            font.family: "JetBrainsMono Nerd Font"
                        }
                    }
                    Rectangle {
                        implicitWidth: thermTxt.implicitWidth + 18
                        implicitHeight: 24
                        radius: 8
                        color: shellRoot.cpuTempC >= 90 ? shellRoot.cDangerSoft : shellRoot.cAccentSoft
                        border.width: 1
                        border.color: shellRoot.cpuTempC >= 90 ? shellRoot.cDangerLine : shellRoot.cAccentLine
                        Text {
                            id: thermTxt
                            anchors.centerIn: parent
                            text: shellRoot.cpuTempC >= 90 ? "Hot" : "OK"
                            color: shellRoot.cpuTempC >= 90 ? shellRoot.cDangerBright : shellRoot.cAccent
                            font.pixelSize: 10
                            font.family: "JetBrainsMono Nerd Font"
                            font.weight: Font.DemiBold
                        }
                    }
                }
            }

            // 7 — Idle, lid & caffeine
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 76
                radius: 12
                color: (shellRoot.settingsFocus === "content" && shellRoot.settingsSystemIndex === 7)
                    ? shellRoot.cAccentSoft
                    : (idleCardMa.containsMouse ? shellRoot.cHover : shellRoot.cSurfaceRaised)
                border.width: 1
                border.color: (shellRoot.settingsFocus === "content" && shellRoot.settingsSystemIndex === 7) ? shellRoot.cAccentLine : shellRoot.cBorder
                Behavior on color { ColorAnimation { duration: 120 } }
                MouseArea {
                    id: idleCardMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { shellRoot.settingsFocus = "content"; shellRoot.settingsSystemIndex = 7; shellRoot.toggleCaffeine() }
                }
                ColumnLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    anchors.topMargin: 8
                    anchors.bottomMargin: 8
                    spacing: 2
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Text { text: "Idle & lid"; color: shellRoot.cText; font.pixelSize: 13; font.family: "JetBrainsMono Nerd Font" }
                        Item { Layout.fillWidth: true }
                        Text {
                            text: shellRoot.caffeineActive ? "Caffeine on" : "Caffeine off"
                            color: shellRoot.caffeineActive ? shellRoot.cAccent : shellRoot.cTextMuted
                            font.pixelSize: 9
                            font.family: "JetBrainsMono Nerd Font"
                        }
                        Rectangle {
                            width: 34
                            height: 20
                            radius: 10
                            color: shellRoot.caffeineActive ? shellRoot.cAccent : shellRoot.cBorderStrong
                            Behavior on color { ColorAnimation { duration: 120 } }
                            Rectangle {
                                width: 14; height: 14; radius: 7
                                y: 3
                                x: shellRoot.caffeineActive ? parent.width - width - 3 : 3
                                color: shellRoot.cToggleKnobSystem
                                Behavior on x { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                            }
                        }
                    }
                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: "Idle (" + (shellRoot.powerAc ? "AC" : "battery") + "): dim " + settingsCol.fmtTimeout(shellRoot.idleDimTimeout)
                              + " · DPMS " + settingsCol.fmtTimeout(shellRoot.idleDpmsTimeout)
                              + " · lock " + settingsCol.fmtTimeout(shellRoot.idleLockTimeout)
                              + " · suspend " + settingsCol.fmtTimeout(shellRoot.idleSuspendTimeout)
                        color: shellRoot.cTextMuted
                        font.pixelSize: 10
                        font.family: "JetBrainsMono Nerd Font"
                    }
                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: "Lid: lock; suspend on battery, stay locked on AC · paused during media"
                        color: shellRoot.cTextMuted
                        font.pixelSize: 10
                        font.family: "JetBrainsMono Nerd Font"
                    }
                }
            }

            // 8 — Passwordless sudo
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 56
                radius: 12
                color: (shellRoot.settingsFocus === "content" && shellRoot.settingsSystemIndex === 8)
                    ? shellRoot.cAccentSoft
                    : (sysSudoMa.containsMouse ? shellRoot.cHover : shellRoot.cSurfaceRaised)
                border.width: 1
                border.color: (shellRoot.settingsFocus === "content" && shellRoot.settingsSystemIndex === 8) ? shellRoot.cAccentLine : shellRoot.cBorder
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
                    onClicked: { shellRoot.settingsFocus = "content"; shellRoot.settingsSystemIndex = 8; shellRoot.togglePasswordlessSudo() }
                }
            }
        }

        Item { Layout.fillHeight: true }
    }
}
