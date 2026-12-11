import QtQuick
import QtQuick.Controls
import QtQml.Models

import QGroundControl
import QGroundControl.Controls
import QGroundControl.FlyView

// QGroundControl Pilot - Pilot (Basic) mode preflight checklist for the F960 hexacopter.
// The drone cannot be armed until every item passes (the checklist is enforced in Pilot mode).
Item {
    property var model: listModel
    PreFlightCheckModel {
        id:     listModel

        PreFlightCheckGroup {
            name: qsTr("Drone hardware")

            PreFlightCheckButton {
                name:           qsTr("Propellers")
                manualText:     qsTr("All 6 propellers undamaged, tight, on the right motors (CW/CCW) and printed side up?")
            }

            PreFlightCheckButton {
                name:           qsTr("Arms")
                manualText:     qsTr("All 6 arms unfolded and locked?")
            }

            PreFlightCheckButton {
                name:           qsTr("Battery mount")
                manualText:     qsTr("Battery charged, strapped tight and unable to slide?")
            }

            PreFlightCheckButton {
                name:           qsTr("Payload / camera")
                manualText:     qsTr("Camera or payload mounted firmly, cables clear of the propellers?")
            }
        }

        PreFlightCheckGroup {
            name: qsTr("Drone status (automatic)")

            PreFlightBatteryCheck {
                failurePercent:                 40
                allowFailurePercentOverride:    false
            }

            PreFlightSensorsHealthCheck {
            }

            PreFlightGPSCheck {
                failureSatCount:        9
                allowOverrideSatCount:  false
            }

            PreFlightRCCheck {
            }
        }

        PreFlightCheckGroup {
            name: qsTr("Before takeoff")

            PreFlightCheckButton {
                name:           qsTr("Mission")
                manualText:     qsTr("Mission uploaded and checked on the map (height, path, return point)?")
            }

            PreFlightCheckButton {
                name:           qsTr("Wind & weather")
                manualText:     qsTr("No rain and wind within the drone's limits?")
            }

            PreFlightCheckButton {
                name:           qsTr("Landing spot")
                manualText:     qsTr("Takeoff spot flat and firm for at least 3 m around? The drone lands back here at the end of the mission, sometimes a few metres off.")
            }

            PreFlightCheckButton {
                name:           qsTr("Flight area")
                manualText:     qsTr("No people or obstacles near the drone or along the flight path?")
            }

            PreFlightCheckButton {
                name:           qsTr("Takeoff")
                manualText:     qsTr("I will take off with the Takeoff button, not by pushing the throttle by hand.")
            }
        }
    }
}
