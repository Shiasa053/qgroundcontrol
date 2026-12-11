import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import QGroundControl
import QGroundControl.Controls

// QGroundControl Pilot: stock v5.1.5 SelectViewDropdown.qml with these changes
//  - Configure (vehicle setup) only in Advanced mode
//  - Pilot / Technician mode button (Technician needs the PIN)
//  - Hidden "advanced mode" click on the version label removed
ToolIndicatorPage {
    id: root

    property real _toolButtonHeight: ScreenTools.defaultFontPixelHeight * 3
    property var  _corePlugin:       QGroundControl.corePlugin
    property var  _vehicle:          QGroundControl.multiVehicleManager.activeVehicle

    function startModeChange() {
        if (_vehicle && _vehicle.armed) {
            QGroundControl.showMessageDialog(mainWindow, qsTr("Change mode"), qsTr("Land and disarm the drone before changing mode."))
            return
        }
        if (_corePlugin.basicMode) {
            technicianDialogFactory.open()
        } else {
            pilotDialogFactory.open()
        }
    }

    function _restartInMode(advanced) {
        _corePlugin.requestModeChange(advanced)
        mainWindow.closeIndicatorDrawer()
        Qt.callLater(function() { mainWindow.close() })
    }

    QGCPopupDialogFactory {
        id:                 technicianDialogFactory
        dialogComponent:    technicianDialogComponent
    }

    Component {
        id: technicianDialogComponent

        QGCPopupDialog {
            id:         technicianDialog
            title:      qsTr("Technician mode")
            buttons:    Dialog.Ok | Dialog.Cancel

            property bool _createPin: !root._corePlugin.pinIsSet

            onAccepted: {
                if (_createPin) {
                    if (!/^[0-9]{4,8}$/.test(pinField.text)) {
                        errorLabel.text = qsTr("The PIN must be 4 to 8 digits.")
                        technicianDialog.preventClose = true
                        return
                    }
                    if (pinField.text !== pinConfirmField.text) {
                        errorLabel.text = qsTr("The two PINs are not the same.")
                        technicianDialog.preventClose = true
                        return
                    }
                    if (!root._corePlugin.setPin(pinField.text)) {
                        errorLabel.text = qsTr("Could not save the PIN.")
                        technicianDialog.preventClose = true
                        return
                    }
                } else if (!root._corePlugin.checkPin(pinField.text)) {
                    errorLabel.text = qsTr("Wrong PIN.")
                    pinField.text = ""
                    technicianDialog.preventClose = true
                    return
                }
                root._restartInMode(true)
            }

            ColumnLayout {
                spacing: ScreenTools.defaultFontPixelHeight / 2

                QGCLabel {
                    Layout.preferredWidth:  ScreenTools.defaultFontPixelWidth * 40
                    wrapMode:               Text.WordWrap
                    text: technicianDialog._createPin ?
                              qsTr("Technician mode shows the full QGroundControl: vehicle setup, parameters and analyze tools.\n\nNo PIN is set yet. Create one now (4 to 8 digits). Keep it for technicians only.") :
                              qsTr("Technician mode shows the full QGroundControl: vehicle setup, parameters and analyze tools.\n\nEnter the technician PIN. The program will restart.")
                }

                QGCTextField {
                    id:                     pinField
                    Layout.fillWidth:       true
                    placeholderText:        technicianDialog._createPin ? qsTr("New PIN") : qsTr("PIN")
                    echoMode:               TextInput.Password
                    numericValuesOnly:      true
                    maximumLength:          8
                    focus:                  true
                }

                QGCTextField {
                    id:                     pinConfirmField
                    Layout.fillWidth:       true
                    visible:                technicianDialog._createPin
                    placeholderText:        qsTr("Repeat the new PIN")
                    echoMode:               TextInput.Password
                    numericValuesOnly:      true
                    maximumLength:          8
                }

                QGCLabel {
                    id:         errorLabel
                    visible:    text !== ""
                    color:      qgcPal.warningText
                }
            }
        }
    }

    QGCPopupDialogFactory {
        id:                 limitsDialogFactory
        dialogComponent:    limitsDialogComponent
    }

    Component {
        id: limitsDialogComponent

        QGCPopupDialog {
            id:         limitsDialog
            title:      qsTr("Pilot mode limits")
            buttons:    Dialog.Ok | Dialog.Cancel

            function _toInt(text) {
                const value = parseInt(text, 10)
                return isNaN(value) || value < 0 ? 0 : value
            }

            onAccepted: {
                root._corePlugin.batteryFlightMinutes = _toInt(batteryField.text)
                root._corePlugin.maxMissionAltitude   = _toInt(altitudeField.text)
                root._corePlugin.maxMissionDistance   = _toInt(distanceField.text)
            }

            GridLayout {
                columns:        2
                columnSpacing:  ScreenTools.defaultFontPixelWidth
                rowSpacing:     ScreenTools.defaultFontPixelHeight / 2

                QGCLabel {
                    Layout.columnSpan:      2
                    Layout.preferredWidth:  ScreenTools.defaultFontPixelWidth * 44
                    wrapMode:               Text.WordWrap
                    text:                   qsTr("Pilot mode checks every plan against these limits before upload. 0 means no limit.\n\nFlight time: how many minutes the drone can fly on a full battery, measured on test flights. The check keeps 25% in reserve.")
                }

                QGCLabel { text: qsTr("Flight time on a full battery (min)") }
                QGCTextField {
                    id:                 batteryField
                    text:               root._corePlugin.batteryFlightMinutes
                    numericValuesOnly:  true
                    maximumLength:      4
                }

                QGCLabel { text: qsTr("Maximum height above takeoff (m)") }
                QGCTextField {
                    id:                 altitudeField
                    text:               root._corePlugin.maxMissionAltitude
                    numericValuesOnly:  true
                    maximumLength:      5
                }

                QGCLabel { text: qsTr("Maximum distance from takeoff (m)") }
                QGCTextField {
                    id:                 distanceField
                    text:               root._corePlugin.maxMissionDistance
                    numericValuesOnly:  true
                    maximumLength:      6
                }
            }
        }
    }

    QGCPopupDialogFactory {
        id:                 pilotDialogFactory
        dialogComponent:    pilotDialogComponent
    }

    Component {
        id: pilotDialogComponent

        QGCPopupDialog {
            title:      qsTr("Pilot mode")
            buttons:    Dialog.Ok | Dialog.Cancel

            onAccepted: root._restartInMode(false)

            QGCLabel {
                width:      ScreenTools.defaultFontPixelWidth * 40
                wrapMode:   Text.WordWrap
                text:       qsTr("Switch to Pilot mode? The program will restart with the simple screens.")
            }
        }
    }

    contentComponent: Component {
        GridLayout {
            columns: 2
            columnSpacing: ScreenTools.defaultFontPixelWidth
            rowSpacing: columnSpacing

            SubMenuButton {
                objectName: "toolbar_viewFly"
                implicitHeight: root._toolButtonHeight
                Layout.fillWidth: true
                text: qsTr("Fly")
                imageResource: "/res/FlyingPaperPlane.svg"
                onClicked: {
                    if (mainWindow.allowViewSwitch()) {
                        mainWindow.closeIndicatorDrawer()
                        mainWindow.showFlyView()
                    }
                }
            }

            SubMenuButton {
                objectName: "toolbar_viewPlan"
                implicitHeight: root._toolButtonHeight
                Layout.fillWidth: true
                text: qsTr("Plan")
                imageResource: "/qmlimages/Plan.svg"
                onClicked: {
                    if (mainWindow.allowViewSwitch()) {
                        mainWindow.closeIndicatorDrawer()
                        mainWindow.showPlanView()
                    }
                }
            }

            SubMenuButton {
                objectName: "toolbar_viewAnalyze"
                implicitHeight: root._toolButtonHeight
                Layout.fillWidth: true
                text: qsTr("Analyze")
                imageResource: "/qmlimages/Analyze.svg"
                visible: QGroundControl.corePlugin.showAdvancedUI
                onClicked: {
                    if (mainWindow.allowViewSwitch()) {
                        mainWindow.closeIndicatorDrawer()
                        mainWindow.showAnalyzeTool()
                    }
                }
            }

            SubMenuButton {
                id: setupButton
                objectName: "toolbar_viewConfigure"
                implicitHeight: root._toolButtonHeight
                Layout.fillWidth: true
                text: qsTr("Configure")
                imageResource: "/res/GearWithPaperPlane.svg"
                visible: QGroundControl.corePlugin.showAdvancedUI
                onClicked: {
                    if (mainWindow.allowViewSwitch()) {
                        mainWindow.closeIndicatorDrawer()
                        mainWindow.showVehicleConfig()
                    }
                }
            }

            SubMenuButton {
                id: settingsButton
                objectName: "toolbar_viewSettings"
                implicitHeight: root._toolButtonHeight
                Layout.fillWidth: true
                text: qsTr("Settings")
                imageResource: "/res/QGCLogoWhite.svg"
                visible: !QGroundControl.corePlugin.options.combineSettingsAndSetup
                onClicked: {
                    if (mainWindow.allowViewSwitch()) {
                        mainWindow.closeIndicatorDrawer()
                        mainWindow.showSettingsTool()
                    }
                }
            }

            SubMenuButton {
                id: closeButton
                objectName: "toolbar_viewClose"
                implicitHeight: root._toolButtonHeight
                Layout.fillWidth: true
                text: qsTr("Close")
                imageResource: "/res/OpenDoor.svg"
                onClicked: {
                    if (mainWindow.allowViewSwitch()) {
                        mainWindow.closeIndicatorDrawer()
                        // Route through the window close handler so the unsaved
                        // mission / pending parameter / active connection checks
                        // run, matching the desktop window-close behavior.
                        mainWindow.close()
                    }
                }
            }

            SubMenuButton {
                id: modeButton
                objectName: "toolbar_viewMode"
                implicitHeight: root._toolButtonHeight
                Layout.fillWidth: true
                Layout.columnSpan: 2
                text: root._corePlugin.basicMode ? qsTr("Technician mode") : qsTr("Pilot mode")
                imageResource: "/res/GearWithPaperPlane.svg"
                onClicked: root.startModeChange()
            }

            SubMenuButton {
                id: limitsButton
                objectName: "toolbar_viewPilotLimits"
                implicitHeight: root._toolButtonHeight
                Layout.fillWidth: true
                Layout.columnSpan: 2
                visible: !root._corePlugin.basicMode
                text: qsTr("Pilot mode limits")
                imageResource: "/qmlimages/Plan.svg"
                onClicked: limitsDialogFactory.open()
            }

            ColumnLayout {
                id: versionColumnLayout
                Layout.fillWidth: true
                Layout.columnSpan: 2
                spacing: 0

                QGCLabel {
                    id: versionLabel
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: qsTr("%1 Version").arg(QGroundControl.appName)
                    font.pointSize: ScreenTools.smallFontPointSize
                    wrapMode: QGCLabel.WordWrap
                }

                QGCLabel {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: QGroundControl.qgcVersion
                    font.pointSize: ScreenTools.smallFontPointSize
                    wrapMode: QGCLabel.WrapAnywhere
                }

                QGCLabel {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: QGroundControl.qgcAppDate
                    font.pointSize: ScreenTools.smallFontPointSize
                    wrapMode: QGCLabel.WrapAnywhere
                    visible: QGroundControl.qgcDailyBuild

                }
            }
        }
    }
}
