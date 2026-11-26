/*
    Recondo_fnc_exitSpectatorCam
    Closes the End Game Spectator camera on the local client

    Description:
        Terminates the spectator display if it is open (guarded - respawn and
        revive both call this, whichever fires first wins). Called from the
        hooks registered in fn_initSpectatorCamClient.

    Parameters:
        None

    Returns:
        Nothing
*/

if (!hasInterface) exitWith {};
if (!RECONDO_SPECTATORCAM_ACTIVE) exitWith {};

RECONDO_SPECTATORCAM_ACTIVE = false;
["Terminate"] call BIS_fnc_EGSpectator;

// Belt-and-suspenders: ACRE hooks the EG spectator display's unload event to
// clear ACRE_IS_SPECTATOR, but the hook is guarded (skipped when the mission
// respawn menu vars are set) and it can be missed on abnormal teardown
// (respawn during camera, DC, error). A stuck ACRE_IS_SPECTATOR = true is the
// classic "can hear everyone but cannot transmit" symptom, so force it off.
if (!isNil "acre_api_fnc_setSpectator") then {
    [false] call acre_api_fnc_setSpectator;
};

private _settings = missionNamespace getVariable ["RECONDO_SPECTATORCAM_SETTINGS", createHashMap];
if (_settings getOrDefault ["debugLogging", false]) then {
    diag_log "[RECONDO_SPECTATORCAM] Spectator closed";
};
