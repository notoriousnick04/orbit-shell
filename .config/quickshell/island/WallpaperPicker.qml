import QtQuick
import QtQuick.Layouts

Item {
    id: pickerRoot
    required property var shellRoot
    anchors.fill: parent
    implicitWidth: pickerCol.implicitWidth
    implicitHeight: pickerCol.implicitHeight
    visible: shellRoot.wallpaperPickerOpen
    opacity: pickerShown ? 1 : 0
    property bool pickerShown: false
    property string confirmDeletePath: ""
    property bool deleteConfirmYes: false
    focus: shellRoot.wallpaperPickerOpen && !shellRoot.wallpaperDownloadMode

    function requestDelete(path) {
        if (!path) return
        confirmDeletePath = path
        deleteConfirmYes = false
    }
    function cancelDelete() {
        confirmDeletePath = ""
        deleteConfirmYes = false
        forceActiveFocus()
    }
    function confirmDelete() {
        var p = confirmDeletePath
        confirmDeletePath = ""
        deleteConfirmYes = false
        if (p !== "") shellRoot.deleteWallpaper(p)
        forceActiveFocus()
    }
    function activateConfirm() {
        if (deleteConfirmYes) confirmDelete()
        else cancelDelete()
    }
    function localColumns() { return Math.max(1, Math.floor(wallGrid.width / wallGrid.cellWidth)) }
    function wallhavenColumns() { return Math.max(1, Math.floor(wallhavenGrid.width / wallhavenGrid.cellWidth)) }

    Keys.onEscapePressed: {
        if (confirmDeletePath !== "") { cancelDelete(); return }
        if (shellRoot.wallpaperDownloadMode) shellRoot.closeWallpaperDownload()
        else shellRoot.closeWallpaperPicker()
    }
    Keys.onTabPressed: {
        if (confirmDeletePath !== "") { deleteConfirmYes = !deleteConfirmYes; return }
        if (shellRoot.wallpaperDownloadMode) shellRoot.closeWallpaperDownload()
        else shellRoot.openWallpaperDownload()
    }
    Keys.onLeftPressed: {
        if (confirmDeletePath !== "") { deleteConfirmYes = false; return }
        if (!shellRoot.wallpaperDownloadMode) shellRoot.wallpaperIndex = Math.max(0, shellRoot.wallpaperIndex - 1)
    }
    Keys.onRightPressed: {
        if (confirmDeletePath !== "") { deleteConfirmYes = true; return }
        if (!shellRoot.wallpaperDownloadMode) shellRoot.wallpaperIndex = Math.min(shellRoot.wallpaperFiles.length - 1, shellRoot.wallpaperIndex + 1)
    }
    Keys.onUpPressed: { if (confirmDeletePath === "" && !shellRoot.wallpaperDownloadMode) shellRoot.wallpaperIndex = Math.max(0, shellRoot.wallpaperIndex - localColumns()) }
    Keys.onDownPressed: { if (confirmDeletePath === "" && !shellRoot.wallpaperDownloadMode) shellRoot.wallpaperIndex = Math.min(shellRoot.wallpaperFiles.length - 1, shellRoot.wallpaperIndex + localColumns()) }
    Keys.onReturnPressed: {
        if (confirmDeletePath !== "") { activateConfirm(); return }
        if (!shellRoot.wallpaperDownloadMode && shellRoot.wallpaperFiles.length > 0) shellRoot.setWallpaper(shellRoot.wallpaperFiles[Math.max(0, Math.min(shellRoot.wallpaperIndex, shellRoot.wallpaperFiles.length - 1))])
    }
    Keys.onSpacePressed: if (confirmDeletePath !== "") activateConfirm()
    Keys.onPressed: (event) => {
        if (confirmDeletePath !== "") {
            if (event.key === Qt.Key_Y) { confirmDelete(); event.accepted = true }
            else if (event.key === Qt.Key_N) { cancelDelete(); event.accepted = true }
            return
        }
        if (!shellRoot.wallpaperDownloadMode && (event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_D && shellRoot.wallpaperFiles.length > 0) {
            var p = shellRoot.wallpaperFiles[Math.max(0, Math.min(shellRoot.wallpaperIndex, shellRoot.wallpaperFiles.length - 1))]
            requestDelete(p)
            event.accepted = true
        }
    }
    function focusPanel() { forceActiveFocus() }
    Component.onCompleted: {
        if (visible) {
            pickerShown = true
            shellRoot.wallpaperIndex = Math.max(0, shellRoot.wallpaperFiles.indexOf(shellRoot.wallpaperPath))
            focusPanel()
        }
    }
    onVisibleChanged: {
        if (visible) {
            shellRoot.wallpaperIndex = Math.max(0, shellRoot.wallpaperFiles.indexOf(shellRoot.wallpaperPath))
            focusPanel()
        } else {
            pickerShown = false
            confirmDeletePath = ""
            deleteConfirmYes = false
        }
    }
    Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

    ColumnLayout {
        id: pickerCol
        anchors.fill: parent
        anchors.margins: shellRoot.panelMargin
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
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
                    text: shellRoot.wallpaperDownloadMode ? "󰇚" : "󰸉"
                    color: shellRoot.cAccent
                    font.pixelSize: 14
                    font.family: "JetBrainsMono Nerd Font"
                }
            }
            Text {
                Layout.fillWidth: true
                text: shellRoot.wallpaperDownloadMode ? "Wallhaven" : "Wallpapers"
                color: shellRoot.cText
                font.pixelSize: 15
                font.family: "JetBrainsMono Nerd Font"
                font.weight: Font.DemiBold
            }
            Text {
                visible: !shellRoot.wallpaperDownloadMode
                text: shellRoot.wallpaperFiles.length + " images"
                color: shellRoot.cTextMuted
                font.pixelSize: 11
                font.family: "JetBrainsMono Nerd Font"
            }
            Rectangle {
                width: dlLabel.implicitWidth + 20
                height: 26
                radius: 9
                color: shellRoot.wallpaperDownloadMode ? shellRoot.cAccentSoft
                     : (dlBtnMa.containsMouse ? shellRoot.cHover : shellRoot.cSurfaceInset)
                border.color: shellRoot.wallpaperDownloadMode ? shellRoot.cAccentLine
                            : (dlBtnMa.containsMouse ? shellRoot.cBorderStrong : shellRoot.cBorder)
                border.width: 1
                Behavior on color { ColorAnimation { duration: 120 } }
                Text {
                    id: dlLabel
                    anchors.centerIn: parent
                    text: shellRoot.wallpaperDownloadMode ? "󰋁 Local" : "󰇚 Download"
                    color: shellRoot.wallpaperDownloadMode ? shellRoot.cAccent : shellRoot.cTextDim
                    font.pixelSize: 10
                    font.family: "JetBrainsMono Nerd Font"
                }
                MouseArea {
                    id: dlBtnMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: shellRoot.wallpaperDownloadMode ? shellRoot.closeWallpaperDownload() : shellRoot.openWallpaperDownload()
                }
            }
            Text {
                text: shellRoot.clockText
                color: shellRoot.cTextMuted
                font.pixelSize: 12
                font.family: "JetBrainsMono Nerd Font"
            }
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: shellRoot.cBorder }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            visible: shellRoot.wallpaperDownloadMode
            Layout.preferredHeight: visible ? implicitHeight : 0
            Rectangle {
                Layout.fillWidth: true
                height: 36
                radius: 12
                color: shellRoot.cSurfaceInset
                border.color: wallhavenInput.activeFocus ? shellRoot.cAccentLine : shellRoot.cBorder
                border.width: 1
                Behavior on border.color { ColorAnimation { duration: 120 } }
                TextInput {
                    id: wallhavenInput
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    verticalAlignment: TextInput.AlignVCenter
                    color: shellRoot.cText
                    selectionColor: shellRoot.cAccent
                    selectedTextColor: shellRoot.cOnAccent
                    font.pixelSize: 12
                    font.family: "JetBrainsMono Nerd Font"
                    clip: true
                    text: shellRoot.wallhavenQuery
                    onTextChanged: shellRoot.wallhavenQuery = text
                    onVisibleChanged: if (visible) forceActiveFocus()
                    Keys.onTabPressed: shellRoot.closeWallpaperDownload()
                    Keys.onEscapePressed: shellRoot.closeWallpaperDownload()
                    Keys.onDownPressed: shellRoot.wallhavenIndex = Math.min(shellRoot.wallhavenResults.length - 1, shellRoot.wallhavenIndex + pickerRoot.wallhavenColumns())
                    Keys.onUpPressed: shellRoot.wallhavenIndex = Math.max(0, shellRoot.wallhavenIndex - pickerRoot.wallhavenColumns())
                    Keys.onLeftPressed: shellRoot.wallhavenIndex = Math.max(0, shellRoot.wallhavenIndex - 1)
                    Keys.onRightPressed: shellRoot.wallhavenIndex = Math.min(shellRoot.wallhavenResults.length - 1, shellRoot.wallhavenIndex + 1)
                    Keys.onReturnPressed: function(event) { if (event.modifiers & Qt.ControlModifier) { shellRoot.searchWallhaven() } else if (shellRoot.wallhavenResults.length > 0) { shellRoot.downloadWallhaven(shellRoot.wallhavenResults[Math.max(0, Math.min(shellRoot.wallhavenIndex, shellRoot.wallhavenResults.length - 1))]) } else { shellRoot.searchWallhaven() } }
                    Keys.onEnterPressed: function(event) { if (event.modifiers & Qt.ControlModifier) { shellRoot.searchWallhaven() } else if (shellRoot.wallhavenResults.length > 0) { shellRoot.downloadWallhaven(shellRoot.wallhavenResults[Math.max(0, Math.min(shellRoot.wallhavenIndex, shellRoot.wallhavenResults.length - 1))]) } else { shellRoot.searchWallhaven() } }
                }
                Text {
                    anchors.fill: wallhavenInput
                    anchors.leftMargin: 12
                    verticalAlignment: Text.AlignVCenter
                    text: "Search Wallhaven..."
                    color: shellRoot.cTextFaint
                    font.pixelSize: 12
                    font.family: "JetBrainsMono Nerd Font"
                    visible: !wallhavenInput.text && !wallhavenInput.activeFocus
                }
            }
            Rectangle {
                width: 78
                height: 36
                radius: 12
                color: whSearchMa.containsMouse ? Qt.lighter(shellRoot.cAccent, 1.08) : shellRoot.cAccent
                scale: whSearchMa.pressed ? 0.97 : 1
                Behavior on scale { NumberAnimation { duration: 90 } }
                Text {
                    anchors.centerIn: parent
                    text: shellRoot.wallhavenLoading ? "…" : "Search"
                    color: shellRoot.cOnAccentLabel
                    font.pixelSize: 11
                    font.family: "JetBrainsMono Nerd Font"
                    font.weight: Font.Bold
                }
                MouseArea {
                    id: whSearchMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: shellRoot.searchWallhaven()
                }
            }
        }

        Text {
            visible: shellRoot.wallpaperDownloadMode && shellRoot.wallhavenStatus !== ""
            Layout.preferredHeight: visible ? implicitHeight : 0
            text: shellRoot.wallhavenStatus
            color: shellRoot.cTextMuted
            font.pixelSize: 10
            font.family: "JetBrainsMono Nerd Font"
        }

        Item {
            id: wallhavenWrap
            Layout.fillWidth: true
            visible: shellRoot.wallpaperDownloadMode && shellRoot.wallhavenResults.length > 0
            enabled: visible
            Layout.preferredHeight: visible ? Math.min(wallhavenGrid.contentHeight, shellRoot.wallpaperGridMaxHeight) : 0
            implicitHeight: visible ? Math.min(wallhavenGrid.contentHeight, shellRoot.wallpaperGridMaxHeight) : 0

        GridView {
            id: wallhavenGrid
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: parent.width - 12
            cellWidth: Math.floor(width / shellRoot.wallpaperGridColumns)
            cellHeight: shellRoot.wallpaperGridCellHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: shellRoot.wallhavenResults
            interactive: contentHeight > height
            currentIndex: shellRoot.wallhavenIndex
            onCurrentIndexChanged: positionViewAtIndex(currentIndex, GridView.Contain)

            delegate: Item {
                required property var modelData
                required property int index
                width: wallhavenGrid.cellWidth
                height: wallhavenGrid.cellHeight
                property var parts: String(modelData).split("|")
                property string thumbUrl: parts[0] || ""
                property string fullUrl: parts[1] || ""
                property string wallId: parts[2] || ""
                property bool selected: shellRoot.wallhavenIndex === index

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 5
                    radius: 15
                    color: shellRoot.cSurfaceRaised
                    border.color: selected ? shellRoot.cAccent : (whHover.containsMouse ? shellRoot.cBorderStrong : shellRoot.cBorder)
                    border.width: selected ? 2 : 1
                    Behavior on border.color { ColorAnimation { duration: 120 } }

                    Item {
                        anchors.fill: parent
                        anchors.margins: 3
                        clip: true

                        Rectangle {
                            anchors.fill: parent
                            radius: 12
                            color: shellRoot.cSurfaceInset
                            visible: whImg.status !== Image.Ready
                            Text {
                                anchors.centerIn: parent
                                text: whImg.status === Image.Error ? "󰋩" : "󰉏"
                                color: whImg.status === Image.Error ? shellRoot.cTextMuted : shellRoot.cTextFaint
                                font.pixelSize: whImg.status === Image.Error ? 22 : 16
                                font.family: "JetBrainsMono Nerd Font"
                            }
                        }

                        Image {
                            id: whImg
                            anchors.fill: parent
                            source: thumbUrl
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: true
                            sourceSize.width: 320
                            sourceSize.height: 180
                            opacity: status === Image.Ready ? 1 : 0
                            scale: whHover.containsMouse ? 1.045 : 1
                            Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        }

                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            height: 46
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: shellRoot.cScrimClear }
                                GradientStop { position: 1.0; color: shellRoot.cScrimFade }
                            }
                        }

                        Text {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.margins: 9
                            text: "Download " + wallId
                            color: shellRoot.cText
                            font.pixelSize: 10
                            font.family: "JetBrainsMono Nerd Font"
                            elide: Text.ElideRight
                        }
                    }

                    Rectangle {
                        visible: whHover.containsMouse || selected
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 8
                        width: setLabel.implicitWidth + 18
                        height: 24
                        radius: 8
                        color: whSetMa.containsMouse ? shellRoot.cAccent : shellRoot.cScrimStrong
                        border.width: 1
                        border.color: whSetMa.containsMouse ? shellRoot.cAccent : shellRoot.cBorderStrong
                        z: 5
                        Text {
                            id: setLabel
                            anchors.centerIn: parent
                            text: "󰸉 Set"
                            color: whSetMa.containsMouse ? shellRoot.cOnAccentLabel : shellRoot.cText
                            font.pixelSize: 10
                            font.family: "JetBrainsMono Nerd Font"
                            font.weight: Font.DemiBold
                        }
                        MouseArea {
                            id: whSetMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: shellRoot.downloadWallhaven(modelData, true)
                        }
                    }

                    MouseArea {
                        id: whHover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: shellRoot.wallhavenIndex = index
                        onClicked: shellRoot.downloadWallhaven(modelData)
                    }
                }
            }
        }

            OrbitScrollBar {
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: 5
                flick: wallhavenGrid
                theme: shellRoot
            }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 124
            radius: 16
            color: shellRoot.cSurfaceInset
            border.width: 1
            border.color: shellRoot.cBorder
            visible: shellRoot.wallpaperDownloadMode && shellRoot.wallhavenResults.length === 0
            Layout.preferredHeight: visible ? 124 : 0
            Column {
                anchors.centerIn: parent
                spacing: 8
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: shellRoot.wallhavenLoading ? "󰉏" : (shellRoot.wallhavenQuery.trim() === "" ? "󰇚" : "󰋩")
                    color: shellRoot.cTextFaint
                    font.pixelSize: 26
                    font.family: "JetBrainsMono Nerd Font"
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: shellRoot.wallhavenLoading ? "Searching Wallhaven..." : (shellRoot.wallhavenStatus !== "" ? shellRoot.wallhavenStatus : "Search Wallhaven to browse wallpapers")
                    color: shellRoot.cTextMuted
                    font.pixelSize: 11
                    font.family: "JetBrainsMono Nerd Font"
                }
                Text {
                    visible: !shellRoot.wallhavenLoading
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: shellRoot.wallhavenQuery.trim() === "" ? "Type a query above and press Enter" : "Try a broader query"
                    color: shellRoot.cTextFaint
                    font.pixelSize: 10
                    font.family: "JetBrainsMono Nerd Font"
                }
            }
        }

        Item {
            id: wallWrap
            Layout.fillWidth: true
            visible: !shellRoot.wallpaperDownloadMode && shellRoot.wallpaperFiles.length > 0
            enabled: visible
            Layout.preferredHeight: visible ? Math.min(wallGrid.contentHeight, shellRoot.wallpaperGridMaxHeight) : 0
            implicitHeight: visible ? Math.min(wallGrid.contentHeight, shellRoot.wallpaperGridMaxHeight) : 0

        GridView {
            id: wallGrid
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: parent.width - 12
            cellWidth: Math.floor(width / shellRoot.wallpaperGridColumns)
            cellHeight: shellRoot.wallpaperGridCellHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: shellRoot.wallpaperFiles
            interactive: contentHeight > height
            currentIndex: shellRoot.wallpaperIndex
            highlightFollowsCurrentItem: true
            onCurrentIndexChanged: positionViewAtIndex(currentIndex, GridView.Contain)

            delegate: Item {
                required property var modelData
                required property int index
                width: wallGrid.cellWidth
                height: wallGrid.cellHeight
                property bool focused: shellRoot.wallpaperIndex === index
                property bool active: shellRoot.wallpaperPath === modelData

                Rectangle {
                    id: wallCard
                    anchors.fill: parent
                    anchors.margins: 5
                    radius: 15
                    color: shellRoot.cSurfaceRaised
                    border.color: focused ? shellRoot.cAccent : (active ? shellRoot.cAccentLine : (wallHover.containsMouse ? shellRoot.cBorderStrong : shellRoot.cBorder))
                    border.width: focused ? 2 : 1
                    Behavior on border.color { ColorAnimation { duration: 120 } }
                    Behavior on border.width { NumberAnimation { duration: 120 } }

                    Item {
                        anchors.fill: parent
                        anchors.margins: 3
                        clip: true

                        Rectangle {
                            anchors.fill: parent
                            radius: 12
                            color: shellRoot.cSurfaceInset
                            visible: wallImg.status !== Image.Ready
                            Column {
                                anchors.centerIn: parent
                                spacing: 6
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: wallImg.status === Image.Error ? "󰋩" : "󰉏"
                                    color: wallImg.status === Image.Error ? shellRoot.cTextMuted : shellRoot.cTextFaint
                                    font.pixelSize: wallImg.status === Image.Error ? 22 : 16
                                    font.family: "JetBrainsMono Nerd Font"
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    visible: wallImg.status === Image.Error
                                    text: "Broken image"
                                    color: shellRoot.cTextFaint
                                    font.pixelSize: 9
                                    font.family: "JetBrainsMono Nerd Font"
                                }
                            }
                        }

                        Image {
                            id: wallImg
                            anchors.fill: parent
                            source: "file://" + modelData
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: true
                            sourceSize.width: 320
                            sourceSize.height: 180
                            opacity: status === Image.Ready ? 1 : 0
                            scale: wallHover.containsMouse ? 1.045 : 1
                            Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: 12
                            color: shellRoot.cAccent
                            opacity: focused ? 0.12 : 0
                            Behavior on opacity { NumberAnimation { duration: 120 } }
                        }

                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            height: 46
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: shellRoot.cScrimClear }
                                GradientStop { position: 1.0; color: shellRoot.cScrimFade }
                            }
                        }

                        Text {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.margins: 9
                            anchors.rightMargin: 30
                            text: (modelData + "").split("/").pop()
                            color: shellRoot.cText
                            font.pixelSize: 10
                            font.family: "JetBrainsMono Nerd Font"
                            elide: Text.ElideMiddle
                        }
                    }

                    Rectangle {
                        visible: active
                        width: 20
                        height: 20
                        radius: 10
                        color: shellRoot.cAccent
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: 8
                        Text {
                            anchors.centerIn: parent
                            text: "󰄬"
                            color: shellRoot.cOnAccentLabel
                            font.pixelSize: 11
                            font.family: "JetBrainsMono Nerd Font"
                            font.weight: Font.Bold
                        }
                    }

                    Rectangle {
                        visible: wallHover.containsMouse || focused
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 8
                        width: 26
                        height: 26
                        radius: 9
                        color: trashMa.containsMouse ? shellRoot.cDangerBright : shellRoot.cScrimStrong
                        border.width: 1
                        border.color: trashMa.containsMouse ? shellRoot.cDanger : shellRoot.cBorderStrong
                        z: 5
                        Text {
                            anchors.centerIn: parent
                            text: "󰆴"
                            color: trashMa.containsMouse ? shellRoot.cDangerInkHover : shellRoot.cTextDim
                            font.pixelSize: 12
                            font.family: "JetBrainsMono Nerd Font"
                        }
                        MouseArea {
                            id: trashMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: pickerRoot.requestDelete(modelData)
                        }
                    }

                    MouseArea {
                        id: wallHover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: shellRoot.wallpaperIndex = index
                        onClicked: shellRoot.setWallpaper(modelData)
                    }
                }
            }
        }

            OrbitScrollBar {
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: 5
                flick: wallGrid
                theme: shellRoot
            }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 132
            radius: 16
            color: shellRoot.cSurfaceInset
            border.width: 1
            border.color: shellRoot.cBorder
            visible: !shellRoot.wallpaperDownloadMode && shellRoot.wallpaperFiles.length === 0
            Layout.preferredHeight: visible ? 132 : 0
            Column {
                anchors.centerIn: parent
                spacing: 8
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "󰸉"
                    color: shellRoot.cTextFaint
                    font.pixelSize: 28
                    font.family: "JetBrainsMono Nerd Font"
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "No wallpapers yet"
                    color: shellRoot.cTextDim
                    font.pixelSize: 12
                    font.family: "JetBrainsMono Nerd Font"
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Drop images into ~/Pictures/Wallpapers or grab some from Wallhaven"
                    color: shellRoot.cTextFaint
                    font.pixelSize: 10
                    font.family: "JetBrainsMono Nerd Font"
                }
            }
        }

        Text {
            visible: shellRoot.wallpaperPickerOpen
            text: shellRoot.wallpaperDownloadMode ? "Enter: Download · Set: Download + Apply · Arrows: Select · Ctrl+Enter: Search · Tab: Local" : "Enter: Set · Trash/Ctrl+D: Delete · Tab: Wallhaven · Esc: Close"
            color: shellRoot.cTextFaint
            font.pixelSize: 10
            font.family: "JetBrainsMono Nerd Font"
            Layout.alignment: Qt.AlignHCenter
        }
    }

    Rectangle {
        id: deleteOverlay
        anchors.fill: parent
        z: 50
        radius: shellRoot.pillRadiusExpanded
        color: shellRoot.cScrimOverlay
        visible: pickerRoot.confirmDeletePath !== ""
        opacity: visible ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
        MouseArea { anchors.fill: parent; onClicked: pickerRoot.cancelDelete() }

        Rectangle {
            id: deleteConfirmDialog
            anchors.centerIn: parent
            width: Math.min(parent.width - 40, 380)
            height: deleteDialogCol.implicitHeight + 32
            radius: 18
            color: shellRoot.cSurfaceRaised
            border.width: 1
            border.color: shellRoot.cBorderStrong
            MouseArea { anchors.fill: parent }

            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.05) }
                    GradientStop { position: 0.45; color: Qt.rgba(1, 1, 1, 0) }
                }
            }

            ColumnLayout {
                id: deleteDialogCol
                anchors.fill: parent
                anchors.margins: 16
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    Rectangle {
                        width: 28
                        height: 28
                        radius: 9
                        color: shellRoot.cDangerSoft
                        border.width: 1
                        border.color: shellRoot.cDanger
                        Text {
                            anchors.centerIn: parent
                            text: "󰆴"
                            color: shellRoot.cDanger
                            font.pixelSize: 13
                            font.family: "JetBrainsMono Nerd Font"
                        }
                    }
                    Text {
                        Layout.fillWidth: true
                        text: "Delete wallpaper?"
                        color: shellRoot.cText
                        font.pixelSize: 14
                        font.family: "JetBrainsMono Nerd Font"
                        font.weight: Font.DemiBold
                    }
                }
                Text {
                    Layout.fillWidth: true
                    text: pickerRoot.confirmDeletePath.split("/").pop()
                    color: shellRoot.cTextDim
                    font.pixelSize: 11
                    font.family: "JetBrainsMono Nerd Font"
                    elide: Text.ElideMiddle
                }
                Text {
                    Layout.fillWidth: true
                    text: "This removes the file from disk."
                    color: shellRoot.cTextMuted
                    font.pixelSize: 10
                    font.family: "JetBrainsMono Nerd Font"
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Item { Layout.fillWidth: true }
                    Rectangle {
                        width: 86
                        height: 32
                        radius: 10
                        color: !pickerRoot.deleteConfirmYes ? shellRoot.cAccentSoft
                             : (cancelMa.containsMouse ? shellRoot.cHover : shellRoot.cSurfaceInset)
                        border.width: 1
                        border.color: !pickerRoot.deleteConfirmYes ? shellRoot.cAccentLine : shellRoot.cBorder
                        Text {
                            anchors.centerIn: parent
                            text: "Cancel"
                            color: shellRoot.cText
                            font.pixelSize: 11
                            font.family: "JetBrainsMono Nerd Font"
                        }
                        MouseArea {
                            id: cancelMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: pickerRoot.cancelDelete()
                        }
                    }
                    Rectangle {
                        width: 86
                        height: 32
                        radius: 10
                        color: pickerRoot.deleteConfirmYes ? shellRoot.cDanger : (deleteMa.containsMouse ? shellRoot.cDangerHover : shellRoot.cDangerFaint)
                        border.width: 1
                        border.color: pickerRoot.deleteConfirmYes ? shellRoot.cDanger : shellRoot.cDangerLine
                        Text {
                            anchors.centerIn: parent
                            text: "Delete"
                            color: pickerRoot.deleteConfirmYes ? shellRoot.cDangerInk : shellRoot.cDanger
                            font.pixelSize: 11
                            font.family: "JetBrainsMono Nerd Font"
                            font.weight: Font.Bold
                        }
                        MouseArea {
                            id: deleteMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: pickerRoot.confirmDelete()
                        }
                    }
                }
            }
        }
    }
}
