/*
    Recondo_fnc_deleteSave
    Delete all persistence data for current campaign
    
    Description:
        Clears all saved data from missionProfileNamespace for the current
        campaign ID. Use with caution - this cannot be undone.
    
    Parameters:
        0: BOOL - Confirm deletion (must be true to proceed)
        
    Returns:
        BOOL - True if deletion successful
        
    Example:
        [true] call Recondo_fnc_deleteSave;
*/

params [["_confirm", false, [true]]];

if (!isServer) exitWith {
    diag_log "[RECONDO_PERSISTENCE] deleteSave called on non-server.";
    false
};

if (!_confirm) exitWith {
    diag_log "[RECONDO_PERSISTENCE] deleteSave: Confirmation required. Pass true to confirm deletion.";
    false
};

if (isNil "RECONDO_PERSISTENCE_SETTINGS") exitWith {
    diag_log "[RECONDO_PERSISTENCE] deleteSave: Persistence not initialized.";
    false
};

private _settings = RECONDO_PERSISTENCE_SETTINGS;
private _campaignID = _settings get "campaignID";
private _debug = _settings get "enableDebug";

diag_log format ["[RECONDO_PERSISTENCE] Deleting all save data for campaign: %1", _campaignID];

private _deleted = [_campaignID] call Recondo_fnc_deleteCampaignKeys;

if (_debug) then {
    { diag_log format ["[RECONDO_PERSISTENCE] Deleted: %1", _x]; } forEach _deleted;
};

// ========================================
// FINALIZE
// ========================================

// Blocks setSaveData until restart so the old session can't re-create the deleted keys
RECONDO_PERSISTENCE_RESET_LOCK = true;

saveMissionProfileNamespace;

RECONDO_PERSISTENCE_PLAYER_STATS = createHashMap;
publicVariable "RECONDO_PERSISTENCE_PLAYER_STATS";

diag_log format ["[RECONDO_PERSISTENCE] All save data deleted for campaign: %1 (%2 keys)", _campaignID, count _deleted];

format ["Save data deleted for campaign: %1. Restart the mission to begin a new campaign.", _campaignID] remoteExec ["systemChat", 0, false];

true
