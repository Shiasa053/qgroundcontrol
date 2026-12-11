import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import QGroundControl
import QGroundControl.Controls

// QGroundControl Pilot - Pilot (Basic) mode status card.
// Sits at the bottom centre of the Fly view:
//   - one big status line (Ready / Not ready / Flying ...) with the reason in plain words
//   - battery, GPS, remote control and drone-link tiles (green / orange / red)
//   - big buttons for the actions that make sense right now (take off, start mission, pause, return home, land).
//     Every button opens QGC's normal slide-to-confirm.
Item {
    id: _root

    property var parentToolInsets               // Screen space already used by the standard Fly view widgets
    property var totalToolInsets:   _toolInsets // Screen space used after adding this card
    property var mapControl

    readonly property real _margin:     ScreenTools.defaultFontPixelWidth

    property var    _vehicle:       QGroundControl.multiVehicleManager.activeVehicle
    property var    _guided:        globals.guidedControllerFlyView
    property bool   _commLost:      _vehicle ? _vehicle.vehicleLinkManager.communicationLost : false
    property bool   _armed:         _vehicle ? _vehicle.armed : false
    property bool   _flying:        _vehicle ? _vehicle.flying : false
    property bool   _ready:         _vehicle ? (_vehicle.readyToFlyAvailable ? _vehicle.readyToFly : _vehicle.allSensorsHealthy) : false
    property bool   _checklistDone: _vehicle ? _vehicle.checkListState === Vehicle.CheckListPassed : false

    property var    _battery:       _vehicle && _vehicle.batteries.count > 0 ? _vehicle.batteries.get(0) : null
    property real   _batteryPct:    _battery ? _battery.percentRemaining.rawValue : NaN
    property bool   _batteryLow:    !isNaN(_batteryPct) && _batteryPct < 30
    property int    _gpsSats:       _vehicle ? _vehicle.gps.count.rawValue : 0
    property bool   _gpsFix:        _vehicle ? _vehicle.gps.lock.rawValue >= 3 : false
    property real   _rcRssi:        _vehicle ? _vehicle.rcRSSI.rawValue : 0
    property bool   _rcRssiKnown:   _rcRssi > 0 && _rcRssi <= 100

    // ---- Status line ------------------------------------------------------------------------

    property string _statusText: {
        if (!_vehicle)                      return qsTr("DRONE NOT CONNECTED")
        if (_commLost)                      return qsTr("CONNECTION LOST")
        if (_flying)                        return qsTr("FLYING") + " · " + _vehicle.flightMode
        if (_armed)                         return qsTr("ARMED - MOTORS CAN SPIN")
        if (_ready && !_checklistDone)      return qsTr("DO THE CHECKLIST")
        if (_ready)                         return qsTr("READY TO FLY")
        return qsTr("NOT READY")
    }

    property color _statusColor: {
        if (!_vehicle)                      return qgcPal.colorGrey
        if (_commLost)                      return qgcPal.colorRed
        if (_flying)                        return _batteryLow ? qgcPal.colorOrange : qgcPal.colorBlue
        if (_armed)                         return qgcPal.colorOrange
        if (_ready && !_checklistDone)      return qgcPal.colorOrange
        if (_ready)                         return qgcPal.colorGreen
        return qgcPal.colorRed
    }

    property string _reasonText: {
        if (!_vehicle)                      return qsTr("Turn on the drone and the remote control. The program connects by itself.")
        if (_commLost)                      return qsTr("The telemetry link to the drone is lost. Keep watching the drone and use the remote control.")
        if (_flying)                        return _batteryLow ? qsTr("Battery low - bring the drone home now.") : ""
        if (_armed)                         return qsTr("Take off now, or disarm if you are not going to fly.")
        if (_ready && !_checklistDone)      return qsTr("Open the checklist (top of the left toolbar) and tick every item.")
        if (_ready)                         return ""
        return _vehicle.prearmError !== "" ? _vehicle.prearmError : qsTr("Waiting for the drone's safety checks (GPS, sensors, remote control).")
    }

    // ---- Insets: tell the Fly view the bottom centre is taken by the card ----------------------

    QGCToolInsets {
        id:                     _toolInsets
        leftEdgeTopInset:       parentToolInsets.leftEdgeTopInset
        leftEdgeCenterInset:    parentToolInsets.leftEdgeCenterInset
        leftEdgeBottomInset:    parentToolInsets.leftEdgeBottomInset
        rightEdgeTopInset:      parentToolInsets.rightEdgeTopInset
        rightEdgeCenterInset:   parentToolInsets.rightEdgeCenterInset
        rightEdgeBottomInset:   parentToolInsets.rightEdgeBottomInset
        topEdgeLeftInset:       parentToolInsets.topEdgeLeftInset
        topEdgeCenterInset:     parentToolInsets.topEdgeCenterInset
        topEdgeRightInset:      parentToolInsets.topEdgeRightInset
        bottomEdgeLeftInset:    parentToolInsets.bottomEdgeLeftInset
        bottomEdgeCenterInset:  _root.height - statusCard.y
        bottomEdgeRightInset:   parentToolInsets.bottomEdgeRightInset
    }

    // ---- Tile ---------------------------------------------------------------------------------

    // Note: inline components cannot see ids of this file, so they only use ScreenTools and their own properties
    component StatusTile: Rectangle {
        property string title
        property string value
        property string detail
        property color  stateColor: "grey"

        implicitWidth:  ScreenTools.defaultFontPixelWidth * 13
        implicitHeight: tileColumn.implicitHeight + ScreenTools.defaultFontPixelWidth
        radius:         ScreenTools.defaultFontPixelHeight / 4
        color:          "transparent"
        border.color:   stateColor
        border.width:   2

        ColumnLayout {
            id:                 tileColumn
            anchors.centerIn:   parent
            spacing:            0

            QGCLabel {
                Layout.alignment:   Qt.AlignHCenter
                text:               title
                font.pointSize:     ScreenTools.smallFontPointSize
            }
            QGCLabel {
                Layout.alignment:   Qt.AlignHCenter
                text:               value
                color:              stateColor
                font.pointSize:     ScreenTools.mediumFontPointSize
                font.bold:          true
            }
            QGCLabel {
                Layout.alignment:   Qt.AlignHCenter
                text:               detail
                visible:            detail !== ""
                font.pointSize:     ScreenTools.smallFontPointSize
            }
        }
    }

    component BigButton: QGCButton {
        Layout.preferredWidth:  ScreenTools.defaultFontPixelWidth * 15.6
        heightFactor:           1
        pointSize:              ScreenTools.mediumFontPointSize
        fontWeight:             Font.Bold
    }

    // ---- Card ---------------------------------------------------------------------------------

    Rectangle {
        id:                         statusCard
        anchors.horizontalCenter:   parent.horizontalCenter
        anchors.bottom:             parent.bottom
        anchors.bottomMargin:       parentToolInsets.bottomEdgeCenterInset + _margin
        width:                      cardLayout.implicitWidth + _margin * 2
        height:                     cardLayout.implicitHeight + _margin * 2
        radius:                     ScreenTools.defaultFontPixelHeight / 2
        color:                      Qt.rgba(qgcPal.window.r, qgcPal.window.g, qgcPal.window.b, 0.88)
        border.color:               _statusColor
        border.width:               2

        // Keep map clicks from going through the card
        MouseArea {
            anchors.fill:   parent
            onClicked:      (mouse) => { mouse.accepted = true }
        }

        ColumnLayout {
            id:                 cardLayout
            anchors.centerIn:   parent
            spacing:            _margin

            Rectangle {
                Layout.fillWidth:       true
                Layout.preferredHeight: statusLabel.implicitHeight + _margin
                radius:                 ScreenTools.defaultFontPixelHeight / 4
                color:                  _statusColor

                QGCLabel {
                    id:                 statusLabel
                    anchors.centerIn:   parent
                    text:               _statusText
                    color:              "white"
                    font.pointSize:     ScreenTools.largeFontPointSize
                    font.bold:          true
                }
            }

            QGCLabel {
                Layout.fillWidth:       true
                Layout.maximumWidth:    tilesRow.implicitWidth
                visible:                text !== ""
                text:                   _reasonText
                wrapMode:               Text.WordWrap
                horizontalAlignment:    Text.AlignHCenter
            }

            RowLayout {
                id:         tilesRow
                spacing:    _margin
                visible:    !!_vehicle

                StatusTile {
                    title:      qsTr("Battery")
                    value:      isNaN(_batteryPct) ? "--" : Math.round(_batteryPct) + "%"
                    detail:     _battery && _battery.timeRemainingStr.value !== "" && _battery.timeRemainingStr.value !== "--:--:--" ?
                                    _battery.timeRemainingStr.value : ""
                    stateColor: isNaN(_batteryPct) ? qgcPal.colorGrey :
                                    (_batteryPct < 30 ? qgcPal.colorRed : (_batteryPct < 50 ? qgcPal.colorOrange : qgcPal.colorGreen))
                }

                StatusTile {
                    title:      qsTr("GPS")
                    value:      _gpsFix ? qsTr("OK") : qsTr("No fix")
                    detail:     _gpsSats + " " + qsTr("satellites")
                    stateColor: !_gpsFix ? qgcPal.colorRed : (_gpsSats < 9 ? qgcPal.colorOrange : qgcPal.colorGreen)
                }

                StatusTile {
                    title:      qsTr("Remote control")
                    value:      _rcRssiKnown ? Math.round(_rcRssi) + "%" : "--"
                    detail:     _rcRssiKnown ? qsTr("signal") : ""
                    stateColor: !_rcRssiKnown ? qgcPal.colorGrey : (_rcRssi < 30 ? qgcPal.colorRed : (_rcRssi < 60 ? qgcPal.colorOrange : qgcPal.colorGreen))
                }

                StatusTile {
                    title:      qsTr("Drone link")
                    value:      _commLost ? qsTr("Lost") : qsTr("OK")
                    stateColor: _commLost ? qgcPal.colorRed : qgcPal.colorGreen
                }
            }

            RowLayout {
                Layout.alignment:   Qt.AlignHCenter
                spacing:            _margin
                visible:            !!_guided && (takeoffButton.visible || startMissionButton.visible || pauseButton.visible || rtlButton.visible || landButton.visible)

                BigButton {
                    id:         takeoffButton
                    text:       qsTr("Take off")
                    primary:    true
                    visible:    _guided ? _guided.showTakeoff : false
                    onClicked:  _guided.confirmAction(_guided.actionTakeoff)
                }

                BigButton {
                    id:         startMissionButton
                    text:       qsTr("Start mission")
                    primary:    true
                    visible:    _guided ? _guided.showStartMission : false
                    onClicked:  _guided.confirmAction(_guided.actionStartMission)
                }

                BigButton {
                    id:         pauseButton
                    text:       qsTr("Pause")
                    visible:    _guided ? _guided.showPause : false
                    onClicked:  _guided.confirmAction(_guided.actionPause)
                }

                BigButton {
                    id:         rtlButton
                    text:       qsTr("Return home")
                    primary:    true
                    visible:    _guided ? _guided.showRTL : false
                    onClicked:  _guided.confirmAction(_guided.actionRTL)
                }

                BigButton {
                    id:         landButton
                    text:       qsTr("Land here")
                    visible:    _guided ? _guided.showLand : false
                    onClicked:  _guided.confirmAction(_guided.actionLand)
                }
            }
        }
    }
}
