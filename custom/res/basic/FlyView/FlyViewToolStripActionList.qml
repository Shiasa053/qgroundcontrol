import QtQml.Models

import QGroundControl
import QGroundControl.Controls
import QGroundControl.FlyView

// QGroundControl Pilot - Pilot (Basic) mode tool strip:
// checklist, takeoff, land, return home, pause and the "more actions" button (start mission etc.).
// 3D view and gripper are left out.
ToolStripActionList {
    id: _root

    signal displayPreFlightChecklist

    model: [
        PreFlightCheckListShowAction { onTriggered: displayPreFlightChecklist() },
        GuidedActionTakeoff { },
        GuidedActionLand { },
        GuidedActionRTL { },
        GuidedActionPause { },
        FlyViewAdditionalActionsButton { }
    ]
}
