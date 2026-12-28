import QtQuick 2.15

/*
 * Orbit SDDM theme.
 *
 * Foreground lives on a fixed 1920x1080 stage that is scaled to fit the screen,
 * so the composition is identical at every greeter resolution or scale factor.
 * Live assets (background, accent, logo, glow) are served from /var/tmp by
 * sddm/update-background.sh so the login screen follows the island without root;
 * the copies bundled in this directory are the fallback.
 */
Item {
    id: root
    width: parent ? parent.width : 1920
    height: parent ? parent.height : 1080

    readonly property string mono: "JetBrainsMono Nerd Font"
    readonly property color textColor: "#f2f2f5"
    readonly property color mutedColor: "#a0a0ab"
    readonly property color faintColor: "#70707c"
    readonly property color dangerColor: "#f38ba8"
    readonly property color warnColor: "#f9e2af"

    readonly property url themeBg: Qt.resolvedUrl((config.background && String(config.background) !== "") ? config.background : "background.jpg")
    readonly property url themeLogo: Qt.resolvedUrl("logo.png")
    readonly property url themeGlow: Qt.resolvedUrl("glow.png")

    // theme.conf accent is the static fallback; /var/tmp/orbit-sddm.accent overrides it live.
    property string accentHex: normalizeHex(config.accent) !== "" ? normalizeHex(config.accent) : "#a6e3a1"
    readonly property color accent: accentHex

    property int userIndex: 0
    property int sessionIndex: sessionModel.lastIndex >= 0 ? sessionModel.lastIndex : 0
    readonly property int userCount: userModel.count
    readonly property int sessionCount: sessionModel.count

    property bool busy: false
    property bool showPassword: false
    property bool sessionMenuOpen: false
    property real intro: 0
    property string errorText: ""
    property string infoText: ""

    property string currentTime: Qt.formatDateTime(new Date(), "HH:mm")
    property string currentDate: Qt.formatDateTime(new Date(), "dddd, MMMM d").toUpperCase()

    readonly property bool capsOn: keyboard ? keyboard.capsLock : false
    readonly property bool multiLayout: keyboard && keyboard.enabled && keyboard.layouts && keyboard.layouts.length > 1

    function normalizeHex(value) {
        var s = String(value || "").trim()
        return /^#[0-9a-fA-F]{6}$/.test(s) ? s.toLowerCase() : ""
    }

    function updateClock() {
        currentTime = Qt.formatDateTime(new Date(), "HH:mm")
        currentDate = Qt.formatDateTime(new Date(), "dddd, MMMM d").toUpperCase()
    }

    function userNameAt(i) {
        if (i < 0 || i >= userModel.count) return ""
        var n = userModel.data(userModel.index(i, 0), 257)
        return n ? String(n) : ""
    }

    function initUser() {
        var count = userModel.count
        var idx = 0
        for (var i = 0; i < count; i++) {
            if (userNameAt(i) === userModel.lastUser) { idx = i; break }
        }
        userIndex = idx
        var name = userNameAt(idx)
        if (name === "") name = userModel.lastUser ? String(userModel.lastUser) : ""
        userField.text = name
    }

    function switchUser(dir) {
        if (userCount < 2) return
        userIndex = (userIndex + dir + userCount) % userCount
        userField.text = userNameAt(userIndex)
        passInput.text = ""
        showPassword = false
        clearFeedback()
        passInput.forceActiveFocus()
    }

    function sessionName(i) {
        if (i < 0 || i >= sessionModel.count) return "Hyprland"
        var n = sessionModel.data(sessionModel.index(i, 0), 260)
        if (!n) n = sessionModel.data(sessionModel.index(i, 0), 0)
        return (n && String(n) !== "") ? String(n) : "Hyprland"
    }

    function clearFeedback() {
        errorText = ""
        infoText = ""
    }

    function submit() {
        if (busy) return
        var user = userField.text.trim()
        if (user === "") {
            errorText = "Enter a username"
            userField.forceActiveFocus()
            return
        }
        userField.text = user
        var idx = Math.max(0, Math.min(Math.max(0, sessionCount - 1), sessionIndex))
        sessionIndex = idx
        errorText = ""
        infoText = ""
        busy = true
        busyWatchdog.restart()
        sddm.login(user, passInput.text, idx)
    }

    function openSessionMenu() {
        sessionMenuOpen = true
    }

    function closeSessionMenu() {
        if (!sessionMenuOpen) return
        sessionMenuOpen = false
        passInput.forceActiveFocus()
    }

    function placeSessionMenu() {
        var p = sessionPill.mapToItem(stage, 0, 0)
        sessionMenu.x = Math.round((stage.width - sessionMenu.width) / 2)
        sessionMenu.y = Math.round(p.y - 8 - sessionMenu.height)
        if (sessionCount > 0) sessionList.positionViewAtIndex(Math.max(0, Math.min(sessionCount - 1, sessionIndex)), ListView.Contain)
    }

    function messageText() {
        if (errorText !== "") return "\uf06a  " + errorText
        if (infoText !== "") return "\uf05a  " + infoText
        if (capsOn && passInput.activeFocus) return "\uf071  Caps Lock is on"
        return ""
    }

    function messageColor() {
        if (errorText !== "") return dangerColor
        if (infoText !== "") return accent
        return warnColor
    }

    function layoutLabel() {
        if (!keyboard || !keyboard.layouts || keyboard.layouts.length === 0) return "??"
        var i = Math.max(0, Math.min(keyboard.layouts.length - 1, keyboard.currentLayout))
        var l = keyboard.layouts[i]
        return (l && l.shortName) ? l.shortName : "??"
    }

    Component.onCompleted: {
        intro = 1
        initUser()
        clockTimer.restart()
        focusTimer.restart()
    }

    // The live accent is a tiny QML file written next to the other /var/tmp assets;
    // XHR file reads are blocked in Qt 6 by default, so a Loader is the file reader.
    Loader {
        id: accentLoader
        active: glowImage.status === Image.Ready && String(glowImage.source).indexOf("file:///var/tmp/") === 0
        source: "file:///var/tmp/orbit-sddm-accent.qml"
        onStatusChanged: {
            if (status !== Loader.Ready || !item) return
            var hex = root.normalizeHex(item.hex)
            if (hex !== "") root.accentHex = hex
        }
    }

    // ------------------------------------------------------------------ layers

    Rectangle {
        anchors.fill: parent
        color: "#07070b"
    }

    Image {
        id: bgImage
        anchors.fill: parent
        source: "file:///var/tmp/orbit-sddm-background.jpg"
        property url fallbackSource: root.themeBg
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
        smooth: true
        opacity: status === Image.Ready ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 280 } }
        onStatusChanged: {
            if (status !== Image.Error) return
            if (String(source) !== String(fallbackSource)) source = fallbackSource
            else source = ""
        }
    }

    Image {
        anchors.fill: parent
        source: Qt.resolvedUrl("vignette.png")
        fillMode: Image.Stretch
        smooth: true
    }

    // ------------------------------------------------------------------- stage

    Item {
        id: stage
        width: 1920
        height: 1080
        anchors.centerIn: parent
        scale: Math.min(root.width / width, root.height / height)
        transformOrigin: Item.Center
        opacity: root.intro
        Behavior on opacity { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }

        Image {
            id: glowImage
            width: 1280
            height: 1280
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: 60
            source: "file:///var/tmp/orbit-sddm-glow.png"
            property url fallbackSource: root.themeGlow
            fillMode: Image.PreserveAspectFit
            smooth: true
            opacity: status === Image.Ready ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 400 } }
            onStatusChanged: {
                if (status !== Image.Error) return
                if (String(source) !== String(fallbackSource)) source = fallbackSource
                else source = ""
            }
        }

        Rectangle {
            width: 880
            height: 880
            radius: 440
            color: "transparent"
            border.width: 1
            border.color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.07)
            anchors.centerIn: parent
            anchors.verticalCenterOffset: 90
        }

        Rectangle {
            width: 1160
            height: 1160
            radius: 580
            color: "transparent"
            border.width: 1
            border.color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.035)
            anchors.centerIn: parent
            anchors.verticalCenterOffset: 90
        }

        // ------------------------------------------------------------- top bar

        Row {
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.leftMargin: 52
            anchors.topMargin: 40
            spacing: 12

            Image {
                width: 24
                height: 24
                source: "file:///var/tmp/orbit-sddm-logo.png"
                property url fallbackSource: root.themeLogo
                fillMode: Image.PreserveAspectFit
                sourceSize.width: 48
                sourceSize.height: 48
                smooth: true
                onStatusChanged: {
                    if (status !== Image.Error) return
                    if (String(source) !== String(fallbackSource)) source = fallbackSource
                    else source = ""
                }
            }

            Text {
                text: "ORBIT"
                color: "#e8e8ee"
                font.family: root.mono
                font.pixelSize: 13
                font.weight: Font.DemiBold
                font.letterSpacing: 6
                height: 24
                verticalAlignment: Text.AlignVCenter
            }
        }

        Row {
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.rightMargin: 52
            anchors.topMargin: 40
            spacing: 14

            Rectangle {
                id: layoutPill
                visible: root.multiLayout
                width: layoutText.implicitWidth + 22
                height: 26
                radius: 13
                color: layoutMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.09) : Qt.rgba(1, 1, 1, 0.045)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.08)
                Behavior on color { ColorAnimation { duration: 120 } }

                Text {
                    id: layoutText
                    anchors.centerIn: parent
                    text: root.layoutLabel()
                    color: root.mutedColor
                    font.family: root.mono
                    font.pixelSize: 11
                    font.letterSpacing: 1
                }

                MouseArea {
                    id: layoutMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (!keyboard || !keyboard.layouts || keyboard.layouts.length < 2) return
                        keyboard.currentLayout = (keyboard.currentLayout + 1) % keyboard.layouts.length
                    }
                }
            }

            Item {
                width: 6
                height: 24

                Rectangle {
                    width: 6
                    height: 6
                    radius: 3
                    color: root.accent
                    opacity: 0.9
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            Text {
                text: sddm.hostName ? sddm.hostName : ""
                color: root.mutedColor
                font.family: root.mono
                font.pixelSize: 12
                font.letterSpacing: 1.4
                height: 24
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
                width: Math.min(implicitWidth, 320)
            }
        }

        // ------------------------------------------------------ clock + card

        Column {
            id: centerCol
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: -26
            spacing: 44

            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 0

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.currentTime
                    color: "#f4f4f7"
                    font.family: root.mono
                    font.pixelSize: 108
                    font.weight: Font.Light
                    font.letterSpacing: -2
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.currentDate
                    color: root.mutedColor
                    font.family: root.mono
                    font.pixelSize: 14
                    font.letterSpacing: 4.5
                }

                Item {
                    width: 1
                    height: 18
                    anchors.horizontalCenter: parent.horizontalCenter

                    Rectangle {
                        anchors.centerIn: parent
                        width: 26
                        height: 2
                        radius: 1
                        color: root.accent
                        opacity: 0.85
                    }
                }
            }

            Item {
                id: cardWrap
                anchors.horizontalCenter: parent.horizontalCenter
                width: 420
                height: card.height

                Rectangle {
                    id: card
                    width: 420
                    height: cardCol.implicitHeight + 56
                    radius: 30
                    color: Qt.rgba(0.07, 0.073, 0.095, 0.80)
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.09)
                    x: 0
                    y: 0

                    Rectangle {
                        anchors.fill: parent
                        radius: 30
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.05) }
                            GradientStop { position: 0.34; color: Qt.rgba(1, 1, 1, 0.0) }
                            GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.0) }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: passInput.forceActiveFocus()
                    }

                    Column {
                        id: cardCol
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        anchors.topMargin: 28
                        width: parent.width - 56
                        spacing: 0

                        // header: badge + greeting
                        Item {
                            width: parent.width
                            height: 56

                            Rectangle {
                                id: badge
                                width: 56
                                height: 56
                                radius: 28
                                anchors.verticalCenter: parent.verticalCenter
                                color: Qt.rgba(1, 1, 1, 0.055)
                                border.width: 1
                                border.color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.28)

                                Image {
                                    id: badgeLogo
                                    anchors.centerIn: parent
                                    width: 36
                                    height: 36
                                    source: "file:///var/tmp/orbit-sddm-logo.png"
                                    property url fallbackSource: root.themeLogo
                                    fillMode: Image.PreserveAspectFit
                                    sourceSize.width: 72
                                    sourceSize.height: 72
                                    smooth: true
                                    onStatusChanged: {
                                        if (status !== Image.Error) return
                                        if (String(source) !== String(fallbackSource)) source = fallbackSource
                                        else source = ""
                                    }
                                }

                                Text {
                                    anchors.centerIn: parent
                                    visible: badgeLogo.status !== Image.Ready
                                    text: "\u25c9"
                                    color: root.accent
                                    font.family: root.mono
                                    font.pixelSize: 24
                                }
                            }

                            Column {
                                anchors.left: badge.right
                                anchors.leftMargin: 16
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 3

                                Text {
                                    text: "Welcome back"
                                    color: root.textColor
                                    font.family: root.mono
                                    font.pixelSize: 21
                                    font.weight: Font.DemiBold
                                    font.letterSpacing: -0.4
                                }

                                Text {
                                    text: "Sign in to continue"
                                    color: root.mutedColor
                                    font.family: root.mono
                                    font.pixelSize: 12
                                    font.letterSpacing: 0.4
                                }
                            }
                        }

                        Item { width: 1; height: 20 }

                        // user row: chevrons + avatar glyph + editable username
                        Rectangle {
                            width: parent.width
                            height: 46
                            radius: 14
                            color: Qt.rgba(1, 1, 1, 0.045)
                            border.width: 1
                            border.color: userField.activeFocus ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.6) : Qt.rgba(1, 1, 1, 0.08)
                            Behavior on border.color { ColorAnimation { duration: 120 } }

                            Rectangle {
                                id: prevUser
                                anchors.left: parent.left
                                anchors.leftMargin: 5
                                anchors.verticalCenter: parent.verticalCenter
                                width: 36
                                height: 36
                                radius: 11
                                color: prevUserMouse.containsMouse && root.userCount > 1 ? Qt.rgba(1, 1, 1, 0.07) : "transparent"
                                opacity: root.userCount > 1 ? 1 : 0
                                Behavior on color { ColorAnimation { duration: 120 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: "\uf053"
                                    color: root.mutedColor
                                    font.family: root.mono
                                    font.pixelSize: 11
                                }

                                MouseArea {
                                    id: prevUserMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: root.userCount > 1
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.switchUser(-1)
                                }
                            }

                            Rectangle {
                                id: nextUser
                                anchors.right: parent.right
                                anchors.rightMargin: 5
                                anchors.verticalCenter: parent.verticalCenter
                                width: 36
                                height: 36
                                radius: 11
                                color: nextUserMouse.containsMouse && root.userCount > 1 ? Qt.rgba(1, 1, 1, 0.07) : "transparent"
                                opacity: root.userCount > 1 ? 1 : 0
                                Behavior on color { ColorAnimation { duration: 120 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: "\uf054"
                                    color: root.mutedColor
                                    font.family: root.mono
                                    font.pixelSize: 11
                                }

                                MouseArea {
                                    id: nextUserMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: root.userCount > 1
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.switchUser(1)
                                }
                            }

                            Row {
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 9

                                Text {
                                    text: "\uf007"
                                    color: root.faintColor
                                    font.family: root.mono
                                    font.pixelSize: 12
                                    height: 22
                                    verticalAlignment: Text.AlignVCenter
                                }

                                TextInput {
                                    id: userField
                                    width: Math.max(60, Math.min(220, contentWidth + 8))
                                    height: 22
                                    verticalAlignment: TextInput.AlignVCenter
                                    horizontalAlignment: TextInput.AlignHCenter
                                    color: root.textColor
                                    selectionColor: root.accent
                                    selectedTextColor: "#18181d"
                                    font.family: root.mono
                                    font.pixelSize: 15
                                    font.weight: Font.Medium
                                    selectByMouse: true
                                    clip: true
                                    inputMethodHints: Qt.ImhNoPredictiveText
                                    onTextChanged: if (root.errorText !== "") root.errorText = ""
                                    onEditingFinished: {
                                        userField.text = userField.text.trim()
                                        userField.focus = false
                                        passInput.forceActiveFocus()
                                    }
                                    Keys.onReturnPressed: passInput.forceActiveFocus()
                                    Keys.onEnterPressed: passInput.forceActiveFocus()
                                }
                            }
                        }

                        Item { width: 1; height: 14 }

                        // password field
                        Rectangle {
                            id: passBox
                            width: parent.width
                            height: 54
                            radius: 14
                            color: Qt.rgba(1, 1, 1, 0.045)
                            border.width: 1
                            border.color: root.errorText !== "" ? Qt.rgba(0.953, 0.545, 0.659, 0.75)
                                : (passInput.activeFocus ? root.accent : Qt.rgba(1, 1, 1, 0.09))
                            Behavior on border.color { ColorAnimation { duration: 130 } }

                            Text {
                                id: lockGlyph
                                anchors.left: parent.left
                                anchors.leftMargin: 18
                                anchors.verticalCenter: parent.verticalCenter
                                text: "\uf023"
                                color: passInput.activeFocus ? root.accent : root.faintColor
                                font.family: root.mono
                                font.pixelSize: 16
                                Behavior on color { ColorAnimation { duration: 130 } }
                            }

                            TextInput {
                                id: passInput
                                anchors.left: lockGlyph.right
                                anchors.leftMargin: 13
                                anchors.right: eyeButton.left
                                anchors.rightMargin: 2
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                verticalAlignment: TextInput.AlignVCenter
                                color: root.textColor
                                selectionColor: root.accent
                                selectedTextColor: "#18181d"
                                font.family: root.mono
                                font.pixelSize: 15
                                echoMode: root.showPassword ? TextInput.Normal : TextInput.Password
                                passwordCharacter: "\u25cf"
                                passwordMaskDelay: 0
                                selectByMouse: true
                                clip: true
                                readOnly: root.busy
                                inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                                onTextChanged: {
                                    if (root.errorText !== "") root.errorText = ""
                                    if (root.infoText !== "") root.infoText = ""
                                }
                                Keys.onReturnPressed: root.submit()
                                Keys.onEnterPressed: root.submit()
                                Keys.onEscapePressed: {
                                    if (root.sessionMenuOpen) root.closeSessionMenu()
                                }
                            }

                            Item {
                                id: eyeButton
                                anchors.right: parent.right
                                anchors.rightMargin: 5
                                anchors.verticalCenter: parent.verticalCenter
                                width: 38
                                height: 38

                                Text {
                                    anchors.centerIn: parent
                                    text: root.showPassword ? "\uf070" : "\uf06e"
                                    color: eyeMouse.containsMouse ? root.textColor : root.mutedColor
                                    font.family: root.mono
                                    font.pixelSize: 14
                                    Behavior on color { ColorAnimation { duration: 120 } }
                                }

                                MouseArea {
                                    id: eyeMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.showPassword = !root.showPassword
                                        passInput.forceActiveFocus()
                                        passInput.cursorPosition = passInput.text.length
                                    }
                                }
                            }
                        }

                        Item { width: 1; height: 8 }

                        // message line (reserved height so the card never jumps)
                        Item {
                            width: parent.width
                            height: 20

                            Text {
                                anchors.fill: parent
                                text: root.messageText()
                                color: root.messageColor()
                                font.family: root.mono
                                font.pixelSize: 12
                                font.letterSpacing: 0.3
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                elide: Text.ElideRight
                                opacity: text !== "" ? 1 : 0
                                Behavior on opacity { NumberAnimation { duration: 140 } }
                            }
                        }

                        Item { width: 1; height: 6 }

                        // sign in button
                        Rectangle {
                            id: signInButton
                            width: parent.width
                            height: 50
                            radius: 14
                            color: root.busy ? Qt.darker(root.accent, 1.12)
                                : (signInMouse.containsMouse ? Qt.lighter(root.accent, 1.07) : root.accent)
                            opacity: root.busy ? 0.88 : 1
                            scale: signInMouse.pressed && !root.busy ? 0.985 : 1
                            Behavior on color { ColorAnimation { duration: 130 } }
                            Behavior on scale { NumberAnimation { duration: 90 } }

                            Row {
                                anchors.centerIn: parent
                                spacing: 9

                                Text {
                                    text: root.busy ? "Signing in" : "Sign in"
                                    color: "#15151b"
                                    font.family: root.mono
                                    font.pixelSize: 14
                                    font.weight: Font.Bold
                                    font.letterSpacing: 0.4
                                    height: 20
                                    verticalAlignment: Text.AlignVCenter
                                }

                                Item {
                                    width: 16
                                    height: 20
                                    visible: root.busy

                                    Item {
                                        width: 16
                                        height: 16
                                        anchors.centerIn: parent

                                        RotationAnimation on rotation {
                                            running: root.busy
                                            loops: Animation.Infinite
                                            from: 0
                                            to: 360
                                            duration: 800
                                        }

                                        Repeater {
                                            model: 8

                                            Rectangle {
                                                width: 2.5
                                                height: 2.5
                                                radius: 1.25
                                                color: "#15151b"
                                                opacity: 0.2 + (index / 8) * 0.8
                                                x: 8 + 5.6 * Math.cos(index * Math.PI / 4) - 1.25
                                                y: 8 + 5.6 * Math.sin(index * Math.PI / 4) - 1.25
                                            }
                                        }
                                    }
                                }

                                Text {
                                    visible: !root.busy
                                    text: "\uf061"
                                    color: "#15151b"
                                    font.family: root.mono
                                    font.pixelSize: 11
                                    height: 20
                                    verticalAlignment: Text.AlignVCenter
                                }
                            }

                            MouseArea {
                                id: signInMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: !root.busy
                                cursorShape: root.busy ? Qt.ArrowCursor : Qt.PointingHandCursor
                                onClicked: root.submit()
                            }
                        }

                        Item { width: 1; height: 16 }

                        Rectangle {
                            width: parent.width
                            height: 1
                            color: Qt.rgba(1, 1, 1, 0.07)
                        }

                        Item { width: 1; height: 12 }

                        // session pill
                        Rectangle {
                            id: sessionPill
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: sessionRow.implicitWidth + 36
                            height: 34
                            radius: 17
                            color: (sessionPillMouse.containsMouse || root.sessionMenuOpen) ? Qt.rgba(1, 1, 1, 0.085) : Qt.rgba(1, 1, 1, 0.045)
                            border.width: 1
                            border.color: root.sessionMenuOpen ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.45) : Qt.rgba(1, 1, 1, 0.08)
                            Behavior on color { ColorAnimation { duration: 120 } }
                            Behavior on border.color { ColorAnimation { duration: 120 } }

                            Row {
                                id: sessionRow
                                anchors.centerIn: parent
                                spacing: 8

                                Text {
                                    text: "\uf108"
                                    color: root.mutedColor
                                    font.family: root.mono
                                    font.pixelSize: 11
                                    height: 18
                                    verticalAlignment: Text.AlignVCenter
                                }

                                Text {
                                    text: root.sessionName(root.sessionIndex)
                                    color: "#d8d8e0"
                                    font.family: root.mono
                                    font.pixelSize: 12
                                    font.weight: Font.Medium
                                    font.letterSpacing: 0.2
                                    height: 18
                                    verticalAlignment: Text.AlignVCenter
                                    width: Math.min(implicitWidth, 240)
                                    elide: Text.ElideRight
                                }

                                Text {
                                    text: "\uf078"
                                    color: root.mutedColor
                                    font.family: root.mono
                                    font.pixelSize: 9
                                    height: 18
                                    verticalAlignment: Text.AlignVCenter
                                    rotation: root.sessionMenuOpen ? 180 : 0
                                    Behavior on rotation { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                }
                            }

                            MouseArea {
                                id: sessionPillMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (root.sessionMenuOpen) root.closeSessionMenu()
                                    else root.openSessionMenu()
                                }
                            }
                        }
                    }
                }
            }
        }

        // ------------------------------------------------------- power pills

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 42
            spacing: 12

            PowerButton {
                visible: sddm.canSuspend === true
                glyph: "\uf186"
                label: "Sleep"
                highlight: root.warnColor
                onActivated: sddm.suspend()
            }

            PowerButton {
                visible: sddm.canReboot === true
                glyph: "\uf021"
                label: "Restart"
                highlight: root.warnColor
                onActivated: sddm.reboot()
            }

            PowerButton {
                visible: sddm.canPowerOff === true
                glyph: "\uf011"
                label: "Shut down"
                highlight: root.dangerColor
                onActivated: sddm.powerOff()
            }
        }

        // --------------------------------------------- session menu overlay

        MouseArea {
            id: menuMask
            z: 49
            anchors.fill: parent
            visible: root.sessionMenuOpen
            hoverEnabled: true
            onClicked: root.closeSessionMenu()
            onVisibleChanged: if (visible) forceActiveFocus()
            Keys.onEscapePressed: root.closeSessionMenu()
        }

        Rectangle {
            id: sessionMenu
            z: 50
            visible: root.sessionMenuOpen
            width: 320
            height: sessionList.height + 12
            radius: 16
            color: Qt.rgba(0.085, 0.088, 0.112, 0.985)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.12)

            onVisibleChanged: if (visible) Qt.callLater(root.placeSessionMenu)

            ListView {
                id: sessionList
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
                anchors.topMargin: 6
                width: parent.width - 12
                height: Math.min(224, Math.max(38, root.sessionCount * 38))
                clip: true
                interactive: contentHeight > height
                boundsBehavior: Flickable.StopAtBounds
                model: root.sessionCount

                delegate: Rectangle {
                    width: sessionList.width
                    height: 38
                    radius: 10
                    color: index === root.sessionIndex
                        ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.16)
                        : (sessionItemMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.06) : "transparent")
                    Behavior on color { ColorAnimation { duration: 100 } }

                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: 12
                        anchors.right: selectedMark.left
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.sessionName(index)
                        color: index === root.sessionIndex ? root.accent : "#dcdce4"
                        font.family: root.mono
                        font.pixelSize: 13
                        elide: Text.ElideRight
                    }

                    Text {
                        id: selectedMark
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        visible: index === root.sessionIndex
                        text: "\uf00c"
                        color: root.accent
                        font.family: root.mono
                        font.pixelSize: 11
                    }

                    MouseArea {
                        id: sessionItemMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.sessionIndex = index
                            root.closeSessionMenu()
                        }
                    }
                }
            }
        }
    }

    // ------------------------------------------------------------- timers

    Timer {
        id: clockTimer
        interval: 1000
        repeat: true
        running: true
        onTriggered: root.updateClock()
    }

    Timer {
        id: focusTimer
        interval: 160
        repeat: false
        onTriggered: passInput.forceActiveFocus()
    }

    // Clears a stuck busy state if the greeter never answers the login request.
    Timer {
        id: busyWatchdog
        interval: 12000
        repeat: false
        onTriggered: {
            if (root.busy) {
                root.busy = false
                root.errorText = "Authentication timed out. Try again."
                passInput.forceActiveFocus()
            }
        }
    }

    SequentialAnimation {
        id: shakeAnim

        NumberAnimation { target: card; property: "x"; to: -13; duration: 55; easing.type: Easing.OutQuad }
        NumberAnimation { target: card; property: "x"; to: 11; duration: 55; easing.type: Easing.InOutQuad }
        NumberAnimation { target: card; property: "x"; to: -8; duration: 50; easing.type: Easing.InOutQuad }
        NumberAnimation { target: card; property: "x"; to: 5; duration: 50; easing.type: Easing.InOutQuad }
        NumberAnimation { target: card; property: "x"; to: 0; duration: 60; easing.type: Easing.OutQuad }
    }

    Connections {
        target: sddm

        function onLoginFailed() {
            root.busy = false
            passInput.text = ""
            root.showPassword = false
            root.infoText = ""
            root.errorText = "Incorrect password. Try again."
            shakeAnim.restart()
            passInput.forceActiveFocus()
        }

        function onLoginSucceeded() {
            root.busy = false
            root.errorText = ""
            root.infoText = "Signed in"
        }

        function onInformationMessage(message) {
            root.busy = false
            root.errorText = ""
            root.infoText = message ? String(message) : ""
        }
    }

    // --------------------------------------------------- inline components

    component PowerButton: Rectangle {
        id: pill
        property string glyph
        property string label
        property color highlight: "#a6e3a1"
        signal activated()

        width: pillRow.implicitWidth + 40
        height: 44
        radius: 22
        color: pillMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.09) : Qt.rgba(1, 1, 1, 0.045)
        border.width: 1
        border.color: pillMouse.containsMouse ? highlight : Qt.rgba(1, 1, 1, 0.08)
        scale: pillMouse.pressed ? 0.97 : 1

        Behavior on color { ColorAnimation { duration: 130 } }
        Behavior on border.color { ColorAnimation { duration: 130 } }
        Behavior on scale { NumberAnimation { duration: 90 } }

        Row {
            id: pillRow
            anchors.centerIn: parent
            spacing: 8

            Text {
                text: pill.glyph
                color: pillMouse.containsMouse ? pill.highlight : "#b9b9c4"
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 13
                height: 18
                verticalAlignment: Text.AlignVCenter
                Behavior on color { ColorAnimation { duration: 130 } }
            }

            Text {
                text: pill.label
                color: pillMouse.containsMouse ? "#f2f2f5" : "#b9b9c4"
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 13
                font.letterSpacing: 0.3
                height: 18
                verticalAlignment: Text.AlignVCenter
                Behavior on color { ColorAnimation { duration: 130 } }
            }
        }

        MouseArea {
            id: pillMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: pill.activated()
        }
    }
}
