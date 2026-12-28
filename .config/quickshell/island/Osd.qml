import Quickshell
import QtQuick
import QtQuick.Layouts

PanelWindow {
    id: osdWin
    required property var shellRoot
    anchors { bottom: true; left: true; right: true }
    margins.bottom: 60
    exclusiveZone: 0
    color: "transparent"
    implicitHeight: 64
    visible: shellRoot.osdVisible
    mask: Region { item: osdPill }

    // Soft accent glow under the pill.
    Rectangle {
        anchors.centerIn: osdPill
        width: osdPill.width + 12
        height: osdPill.height + 8
        radius: height / 2
        color: "transparent"
        border.width: 4
        border.color: shellRoot.cAccent
        opacity: 0.16
    }

    Rectangle {
        id: osdPill
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        width: 300
        height: 48
        radius: 24
        color: shellRoot.cSurface
        border.color: shellRoot.cBorderStrong
        border.width: 1
        clip: true

        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.07) }
                GradientStop { position: 0.4; color: Qt.rgba(1, 1, 1, 0) }
                GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.1) }
            }
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 16
            anchors.rightMargin: 16
            spacing: 10

            Text {
                text: shellRoot.osdIcon
                color: shellRoot.cAccent
                font.pixelSize: 17
                font.family: "JetBrainsMono Nerd Font"
            }
            Text {
                text: shellRoot.osdLabel
                color: shellRoot.cTextDim
                font.pixelSize: 12
                font.family: "JetBrainsMono Nerd Font"
                Layout.preferredWidth: 78
                elide: Text.ElideRight
            }
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 6
                radius: 3
                color: shellRoot.cSurfaceInset
                border.width: 1
                border.color: shellRoot.cBorder

                Rectangle {
                    width: Math.max(0, (parent.width - 2) * Math.max(0, Math.min(1, shellRoot.osdValue / (shellRoot.osdLabel.indexOf("Volume") !== -1 ? 150 : 100))))
                    height: parent.height - 2
                    anchors.left: parent.left
                    anchors.leftMargin: 1
                    anchors.verticalCenter: parent.verticalCenter
                    radius: 3
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: Qt.darker(shellRoot.cAccent, 1.12) }
                        GradientStop { position: 1.0; color: shellRoot.cAccent }
                    }
                    Behavior on width { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                }
            }
            Text {
                text: shellRoot.osdValue + "%"
                color: shellRoot.cText
                font.pixelSize: 11
                font.family: "JetBrainsMono Nerd Font"
                font.weight: Font.DemiBold
                Layout.preferredWidth: 34
                horizontalAlignment: Text.AlignRight
            }
        }
    }
}
