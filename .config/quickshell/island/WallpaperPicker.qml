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
    Keys.onUpPressed: { if (confirmDeletePath === "" && !shellRoot.wallpaperDownloadMode) shellRoot.wallpaperIndex = Math.max(0, shellRoot.wallpaperIndex - 3) }
    Keys.onDownPressed: { if (confirmDeletePath === "" && !shellRoot.wallpaperDownloadMode) shellRoot.wallpaperIndex = Math.min(shellRoot.wallpaperFiles.length - 1, shellRoot.wallpaperIndex + 3) }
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
    onVisibleChanged: {
        if (visible) { forceActiveFocus(); pickerShowTimer.restart(); shellRoot.wallpaperIndex = Math.max(0, shellRoot.wallpaperFiles.indexOf(shellRoot.wallpaperPath)) }
        else { pickerShown = false; pickerShowTimer.stop(); confirmDeletePath = ""; deleteConfirmYes = false }
    }
    Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
    Timer { id: pickerShowTimer; interval: 150; repeat: false; onTriggered: pickerRoot.pickerShown = true }

    ColumnLayout {
        id: pickerCol
        anchors.fill: parent
        anchors.margins: 14
        spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    Text { text: shellRoot.wallpaperDownloadMode ? "󰇚" : "󰸉"; color: "#a0a0a8"; font.pixelSize: 16; font.family: "JetBrainsMono Nerd Font" }
                    Text { Layout.fillWidth: true; text: shellRoot.wallpaperDownloadMode ? "Wallhaven" : "Wallpapers"; color: "#f5f5f7"; font.pixelSize: 14; font.family: "JetBrainsMono Nerd Font"; font.bold: true }
                    Text { visible: !shellRoot.wallpaperDownloadMode; text: shellRoot.wallpaperFiles.length + " images"; color: "#7a7a82"; font.pixelSize: 11; font.family: "JetBrainsMono Nerd Font" }
                    Rectangle {
                        width: dlLabel.implicitWidth + 16
                        height: 24
                        radius: 8
                        color: dlBtnMa.containsMouse ? "#2a2a30" : "#1d1d22"
                        border.color: shellRoot.wallpaperDownloadMode ? shellRoot.accentColor : "#3a3a42"
                        border.width: 1
                        Text { id: dlLabel; anchors.centerIn: parent; text: shellRoot.wallpaperDownloadMode ? "Local" : "Download"; color: "#d6d6db"; font.pixelSize: 10; font.family: "JetBrainsMono Nerd Font" }
                        MouseArea { id: dlBtnMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: shellRoot.wallpaperDownloadMode ? shellRoot.closeWallpaperDownload() : shellRoot.openWallpaperDownload() }
                    }
                    Text { text: shellRoot.clockText; color: "#8a8a90"; font.pixelSize: 12; font.family: "JetBrainsMono Nerd Font" }
                }

                Rectangle { Layout.fillWidth: true; height: 1; color: "#33333a" }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    visible: shellRoot.wallpaperDownloadMode
                    Layout.preferredHeight: visible ? implicitHeight : 0
                    Rectangle {
                        Layout.fillWidth: true
                        height: 34
                        radius: 10
                        color: "#17171b"
                        border.color: "#33333a"
                        border.width: 1
                        TextInput {
                            id: wallhavenInput
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            verticalAlignment: TextInput.AlignVCenter
                            color: "#f0f0f2"
                            font.pixelSize: 12
                            font.family: "JetBrainsMono Nerd Font"
                            clip: true
                            text: shellRoot.wallhavenQuery
                            onTextChanged: shellRoot.wallhavenQuery = text
                            onVisibleChanged: if (visible) forceActiveFocus()
                            Keys.onTabPressed: shellRoot.closeWallpaperDownload()
                            Keys.onEscapePressed: shellRoot.closeWallpaperDownload()
                            Keys.onDownPressed: shellRoot.wallhavenIndex = Math.min(shellRoot.wallhavenResults.length - 1, shellRoot.wallhavenIndex + 3)
                            Keys.onUpPressed: shellRoot.wallhavenIndex = Math.max(0, shellRoot.wallhavenIndex - 3)
                            Keys.onLeftPressed: shellRoot.wallhavenIndex = Math.max(0, shellRoot.wallhavenIndex - 1)
                            Keys.onRightPressed: shellRoot.wallhavenIndex = Math.min(shellRoot.wallhavenResults.length - 1, shellRoot.wallhavenIndex + 1)
                            Keys.onReturnPressed: function(event) { if (event.modifiers & Qt.ControlModifier) { shellRoot.searchWallhaven() } else if (shellRoot.wallhavenResults.length > 0) { shellRoot.downloadWallhaven(shellRoot.wallhavenResults[Math.max(0, Math.min(shellRoot.wallhavenIndex, shellRoot.wallhavenResults.length - 1))]) } else { shellRoot.searchWallhaven() } }
                            Keys.onEnterPressed: function(event) { if (event.modifiers & Qt.ControlModifier) { shellRoot.searchWallhaven() } else if (shellRoot.wallhavenResults.length > 0) { shellRoot.downloadWallhaven(shellRoot.wallhavenResults[Math.max(0, Math.min(shellRoot.wallhavenIndex, shellRoot.wallhavenResults.length - 1))]) } else { shellRoot.searchWallhaven() } }
                        }
                        Text {
                            anchors.fill: wallhavenInput
                            anchors.leftMargin: 10
                            verticalAlignment: Text.AlignVCenter
                            text: "Search Wallhaven..."
                            color: "#66666e"
                            font.pixelSize: 12
                            font.family: "JetBrainsMono Nerd Font"
                            visible: !wallhavenInput.text && !wallhavenInput.activeFocus
                        }
                    }
                    Rectangle {
                        width: 70
                        height: 34
                        radius: 10
                        color: whSearchMa.containsMouse ? "#2a2a30" : "#1d1d22"
                        border.color: "#3a3a42"
                        border.width: 1
                        Text { anchors.centerIn: parent; text: shellRoot.wallhavenLoading ? "..." : "Search"; color: "#e6e6ea"; font.pixelSize: 11; font.family: "JetBrainsMono Nerd Font" }
                        MouseArea { id: whSearchMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: shellRoot.searchWallhaven() }
                    }
                }

                Text {
                    visible: shellRoot.wallpaperDownloadMode && shellRoot.wallhavenStatus !== ""
                    Layout.preferredHeight: visible ? implicitHeight : 0
                    text: shellRoot.wallhavenStatus
                    color: "#8a8a90"
                    font.pixelSize: 10
                    font.family: "JetBrainsMono Nerd Font"
                }

                GridView {
                    id: wallhavenGrid
                    Layout.fillWidth: true
                    visible: shellRoot.wallpaperDownloadMode
                    enabled: visible
                    Layout.preferredHeight: visible ? Math.min(contentHeight, 320) : 0
                    implicitHeight: visible ? Math.min(contentHeight, 320) : 0
                    cellWidth: Math.floor(width / 3)
                    cellHeight: 150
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

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 5
                            radius: 12
                            color: "#16161b"
                            border.color: (shellRoot.wallhavenIndex === index) ? shellRoot.accentColor : (whHover.containsMouse ? "#5a5a62" : "#33333a")
                            border.width: (shellRoot.wallhavenIndex === index) ? 2 : 1
                            clip: true

                            Image {
                                anchors.fill: parent
                                anchors.margins: 2
                                source: thumbUrl
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                cache: true
                                sourceSize.width: 320
                                sourceSize.height: 180
                            }

                            Rectangle {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                height: 28
                                color: "#A0101014"
                            }

                            Text {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                anchors.margins: 8
                                text: "Download " + wallId
                                color: "#f0f0f2"
                                font.pixelSize: 10
                                font.family: "JetBrainsMono Nerd Font"
                                elide: Text.ElideRight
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

                GridView {
                    id: wallGrid
                    Layout.fillWidth: true
                    visible: !shellRoot.wallpaperDownloadMode
                    enabled: visible
                    Layout.preferredHeight: visible ? Math.min(contentHeight, 320) : 0
                    implicitHeight: visible ? Math.min(contentHeight, 320) : 0
                    cellWidth: Math.floor(width / 3)
                    cellHeight: 150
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

                        Rectangle {
                            id: wallCard
                            anchors.fill: parent
                            anchors.margins: 5
                            radius: 12
                            color: "#16161b"
                            border.color: (shellRoot.wallpaperIndex === index) ? shellRoot.accentColor : (shellRoot.wallpaperPath === modelData ? "#7fd88a" : (wallHover.containsMouse ? "#5a5a62" : "#33333a"))
                            border.width: (shellRoot.wallpaperIndex === index) ? 3 : (shellRoot.wallpaperPath === modelData ? 2 : 1)
                            clip: true

                            Image {
                                anchors.fill: parent
                                anchors.margins: 2
                                source: "file://" + modelData
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                cache: true
                                sourceSize.width: 320
                                sourceSize.height: 180
                            }

                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: 2
                                color: (shellRoot.wallpaperIndex === index) ? "#22a6e3a1" : "transparent"
                                border.width: 0
                            }

                            Rectangle {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                height: 28
                                color: "#A0101014"
                            }

                            Text {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                anchors.margins: 8
                                anchors.rightMargin: 28
                                text: (modelData + "").split("/").pop()
                                color: "#f0f0f2"
                                font.pixelSize: 10
                                font.family: "JetBrainsMono Nerd Font"
                                elide: Text.ElideMiddle
                            }

                            Rectangle {
                                visible: shellRoot.wallpaperPath === modelData
                                width: 18; height: 18; radius: 9
                                color: shellRoot.accentColor
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                anchors.margins: 8
                                Text { anchors.centerIn: parent; text: "󰄬"; color: "#111116"; font.pixelSize: 10; font.family: "JetBrainsMono Nerd Font"; font.bold: true }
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

                Text {
                    visible: shellRoot.wallpaperPickerOpen && !shellRoot.wallpaperDownloadMode && shellRoot.wallpaperFiles.length === 0
                    text: "No wallpapers yet — drop images into ~/Pictures/Wallpapers"
                    color: "#7a7a82"
                    font.pixelSize: 12
                    font.family: "JetBrainsMono Nerd Font"
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                }

                Text {
                    visible: shellRoot.wallpaperPickerOpen
                    text: shellRoot.wallpaperDownloadMode ? "Enter: Download · Arrows: Select · Ctrl+Enter: Search · Tab: Local" : "Tab: Wallhaven · Ctrl+D: Delete · Esc: Close"
                    color: "#66666e"
                    font.pixelSize: 10
                    font.family: "JetBrainsMono Nerd Font"
                    Layout.alignment: Qt.AlignHCenter
                }
            }
    Rectangle {
        id: deleteOverlay
        anchors.fill: parent
        z: 50
        radius: 20
        color: "#b0101014"
        visible: pickerRoot.confirmDeletePath !== ""
        opacity: visible ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }
        MouseArea { anchors.fill: parent; onClicked: pickerRoot.cancelDelete() }

        Rectangle {
            id: deleteConfirmDialog
            anchors.centerIn: parent
            width: Math.min(parent.width - 40, 380)
            height: deleteDialogCol.implicitHeight + 28
            radius: 14
            color: "#1c1c22"
            border.width: 1
            border.color: "#3a3a42"
            MouseArea { anchors.fill: parent }
            ColumnLayout {
                id: deleteDialogCol
                anchors.fill: parent
                anchors.margins: 14
                spacing: 10
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Text { text: "󰆴"; color: "#f38ba8"; font.pixelSize: 16; font.family: "JetBrainsMono Nerd Font" }
                    Text { Layout.fillWidth: true; text: "Delete wallpaper?"; color: "#f5f5f7"; font.pixelSize: 14; font.family: "JetBrainsMono Nerd Font"; font.bold: true }
                }
                Text {
                    Layout.fillWidth: true
                    text: pickerRoot.confirmDeletePath.split("/").pop()
                    color: "#a0a0a8"
                    font.pixelSize: 11
                    font.family: "JetBrainsMono Nerd Font"
                    elide: Text.ElideMiddle
                }
                Text {
                    Layout.fillWidth: true
                    text: "This removes the file from disk."
                    color: "#7a7a82"
                    font.pixelSize: 10
                    font.family: "JetBrainsMono Nerd Font"
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Item { Layout.fillWidth: true }
                    Rectangle {
                        width: 82; height: 30; radius: 9
                        color: !pickerRoot.deleteConfirmYes ? "#2a3430" : (cancelMa.containsMouse ? "#24242a" : "#1d1d22")
                        border.width: 1
                        border.color: !pickerRoot.deleteConfirmYes ? shellRoot.accentColor : "#3a3a42"
                        Text { anchors.centerIn: parent; text: "Cancel"; color: "#e6e6ea"; font.pixelSize: 11; font.family: "JetBrainsMono Nerd Font" }
                        MouseArea { id: cancelMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pickerRoot.cancelDelete() }
                    }
                    Rectangle {
                        width: 82; height: 30; radius: 9
                        color: pickerRoot.deleteConfirmYes ? "#3a1f26" : (deleteMa.containsMouse ? "#2a1a20" : "#1d1d22")
                        border.width: 1
                        border.color: pickerRoot.deleteConfirmYes ? "#f38ba8" : "#4a2a32"
                        Text { anchors.centerIn: parent; text: "Delete"; color: "#f38ba8"; font.pixelSize: 11; font.family: "JetBrainsMono Nerd Font"; font.bold: true }
                        MouseArea { id: deleteMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pickerRoot.confirmDelete() }
                    }
                }
            }
        }
    }
}
