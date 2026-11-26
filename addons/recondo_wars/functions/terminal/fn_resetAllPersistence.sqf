/*
    Recondo_fnc_resetAllPersistence
    Resets all persistence data
    
    Description:
        Server-side function that clears all persistence data
        from missionProfileNamespace. Changes take effect on
        next mission restart.
    
    Parameters:
        None (called via remoteExec from client)
    
    Returns:
        Nothing
*/

if (!isServer) exitWith {};

private _caller = remoteExecutedOwner;
private _callerName = "Unknown";

{
    if (owner _x == _caller) exitWith {
        _callerName = name _x;
    };
} forEach allPlayers;

diag_log format ["[RECONDO_TERMINAL] Reset persistence requested by: %1 (owner: %2)", _callerName, _caller];

// ========================================
// GET PERSISTENCE SETTINGS
// ========================================

private _campaignName = "Unknown";
private _campaignID = format ["%1_%2", missionName, worldName];
_campaignID = _campaignID regexReplace ["[^a-zA-Z0-9_]", "_"];
private _debug = false;

if (!isNil "RECONDO_PERSISTENCE_SETTINGS") then {
    _campaignName = RECONDO_PERSISTENCE_SETTINGS getOrDefault ["campaignName", _campaignName];
    _campaignID = RECONDO_PERSISTENCE_SETTINGS getOrDefault ["campaignID", _campaignID];
    _debug = RECONDO_PERSISTENCE_SETTINGS getOrDefault ["enableDebug", false];
};

// ========================================
// CLEAR ALL CAMPAIGN KEYS
// ========================================

private _deleted = [_campaignID] call Recondo_fnc_deleteCampaignKeys;

if (_debug) then {
    { diag_log format ["[RECONDO_TERMINAL] Cleared: %1", _x]; } forEach _deleted;
};
diag_log format ["[RECONDO_TERMINAL] Cleared %1 persistence keys for campaign '%2'", count _deleted, _campaignID];

// ========================================
// FINALIZE
// ========================================

missionProfileNamespace setVariable [format ["RECONDO_%1_RESET_PENDING", _campaignID], true];
// Blocks setSaveData until restart so the old session can't re-create the deleted keys
RECONDO_PERSISTENCE_RESET_LOCK = true;

call Recondo_fnc_queueSave;

diag_log "[RECONDO_TERMINAL] All persistence data cleared. Changes will take effect on next mission restart.";

// ========================================
// NOTIFY CALLER
// ========================================

private _message = format ["All mission persistence data has been reset.<br/><br/>Campaign: %1<br/><br/>Restart the mission for changes to take effect.", _campaignName];

["DATA CLEARED", _message, 0, 30, "", 2] remoteExec ["Recondo_fnc_showIntelCard", _caller];

private _chatMsg = format ["[TERMINAL] %1 has reset all mission persistence data.", _callerName];
_chatMsg remoteExec ["systemChat", 0];
