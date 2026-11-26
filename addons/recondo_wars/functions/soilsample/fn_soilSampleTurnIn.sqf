/*
    Recondo_fnc_soilSampleTurnIn
    Server-side: Processes a soil sample turn-in at an Intel turn-in object

    Description:
        Consumes the reward item from the player, credits the appropriate
        marker objective, and broadcasts updated tracking data.

    Parameters:
        _player - OBJECT - The player turning in the sample
*/

if (!isServer) exitWith {};

params [["_player", objNull, [objNull]]];

if (isNull _player || !alive _player) exitWith {};

private _settings = missionNamespace getVariable ["RECONDO_SOIL_SETTINGS", nil];
if (isNil "_settings") exitWith {};

private _rewardItem = _settings get "rewardItem";
private _samplesRequired = _settings get "samplesRequired";
private _debugLogging = _settings getOrDefault ["debugLogging", false];

// Validate player has the item
if !([_player, _rewardItem] call BIS_fnc_hasItem) exitWith {
    if (_debugLogging) then {
        diag_log format ["[RECONDO_SOIL] Turn-in failed: %1 does not have %2", name _player, _rewardItem];
    };
};

// Get pending samples
private _uid = getPlayerUID _player;
private _pending = RECONDO_SOIL_PENDING getOrDefault [_uid, []];
if (count _pending == 0) exitWith {
    if (_debugLogging) then {
        diag_log format ["[RECONDO_SOIL] Turn-in failed: %1 has no pending samples", name _player];
    };
};

// Entries with no matching objective are dropped before anything is consumed,
// so they can neither cost the player their sample nor block later turn-ins
private _turnedIn = missionNamespace getVariable ["RECONDO_SOIL_TURNED_IN", createHashMap];
private _invalid = _pending select { !(_x in _turnedIn) };
if (count _invalid > 0) then {
    _pending = _pending - _invalid;
    if (_debugLogging) then {
        diag_log format ["[RECONDO_SOIL] Dropped pending samples with no objective data: %1", _invalid];
    };
};

if (count _pending == 0) exitWith {
    RECONDO_SOIL_PENDING deleteAt _uid;
    publicVariable "RECONDO_SOIL_PENDING";
    if (_debugLogging) then {
        diag_log format ["[RECONDO_SOIL] Turn-in failed: %1 has no valid pending samples", name _player];
    };
};

private _markerName = _pending deleteAt 0;
private _objData = _turnedIn get _markerName;

if (count _pending == 0) then {
    RECONDO_SOIL_PENDING deleteAt _uid;
} else {
    RECONDO_SOIL_PENDING set [_uid, _pending];
};
publicVariable "RECONDO_SOIL_PENDING";

// Consume the reward item from the player
private _isMag = isClass (configFile >> "CfgMagazines" >> _rewardItem);
if (_isMag) then {
    [_player, _rewardItem] remoteExecCall ["removeMagazine", _player];
} else {
    [_player, _rewardItem] remoteExecCall ["removeItem", _player];
};

// Credit the marker objective

private _currentCount = _objData get "turnedIn";
_currentCount = _currentCount + 1;
_objData set ["turnedIn", _currentCount];

if (_currentCount >= _samplesRequired) then {
    _objData set ["complete", true];
};

_turnedIn set [_markerName, _objData];
RECONDO_SOIL_TURNED_IN = _turnedIn;
publicVariable "RECONDO_SOIL_TURNED_IN";

if (!isNil "RECONDO_PERSISTENCE_SETTINGS") then {
    private _saveData = [];
    {
        _saveData pushBack [_x, _y get "turnedIn", _y get "complete"];
    } forEach _turnedIn;
    [_settings get "persistenceKey", _saveData] call Recondo_fnc_setSaveData;

    private _pendingData = [];
    { _pendingData pushBack [_x, _y]; } forEach RECONDO_SOIL_PENDING;
    [_settings get "pendingKey", _pendingData] call Recondo_fnc_setSaveData;

    call Recondo_fnc_queueSave;
};

// Notify the player
private _grid = _objData get "grid";
private _completeText = if (_objData get "complete") then {
    format ["Soil sample turned in. Objective COMPLETE! (%1/%1)", _samplesRequired]
} else {
    format ["Soil sample turned in. (%1/%2)", _currentCount, _samplesRequired]
};

if (_grid != "") then {
    _completeText = _completeText + format [" [GRID %1]", _grid];
};

[[_completeText], { hint (_this select 0); }] remoteExec ["call", _player];

if (_debugLogging) then {
    diag_log format ["[RECONDO_SOIL] %1 turned in sample for '%2' (%3/%4)%5",
        name _player, _markerName, _currentCount, _samplesRequired,
        if (_objData get "complete") then { " - COMPLETE" } else { "" }];
};

// Check if ALL objectives are complete
private _allComplete = true;
{
    if !(_y get "complete") exitWith { _allComplete = false; };
} forEach _turnedIn;

if (_allComplete) then {
    diag_log "[RECONDO_SOIL] All soil sample objectives COMPLETE!";
};
