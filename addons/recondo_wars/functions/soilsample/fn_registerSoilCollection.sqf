/*
    Recondo_fnc_registerSoilCollection
    Server-side: Records a pending soil sample collection for a player

    Description:
        Called via remoteExec from client after successful collection.
        Adds the marker name to the player's pending samples list
        (RECONDO_SOIL_PENDING, keyed by UID) and persists it.

    Parameters:
        _playerUID - STRING - Player UID
        _markerName - STRING - Marker area name or "__GLOBAL__"
*/

if (!isServer) exitWith {};

params [["_playerUID", "", [""]], ["_markerName", "", [""]]];

if (_playerUID == "" || _markerName == "") exitWith {};

private _settings = missionNamespace getVariable ["RECONDO_SOIL_SETTINGS", nil];
if (isNil "_settings") exitWith {};
private _debugLogging = _settings getOrDefault ["debugLogging", false];

// Broadcast so the client turn-in action condition can check it
private _pending = RECONDO_SOIL_PENDING getOrDefault [_playerUID, []];
_pending pushBack _markerName;
RECONDO_SOIL_PENDING set [_playerUID, _pending];
publicVariable "RECONDO_SOIL_PENDING";

if (!isNil "RECONDO_PERSISTENCE_SETTINGS") then {
    private _saveData = [];
    { _saveData pushBack [_x, _y]; } forEach RECONDO_SOIL_PENDING;
    [_settings get "pendingKey", _saveData] call Recondo_fnc_setSaveData;
    call Recondo_fnc_queueSave;
};

if (_debugLogging) then {
    diag_log format ["[RECONDO_SOIL] Registered pending sample for UID %1 from marker: %2 (total pending: %3)",
        _playerUID, _markerName, count _pending];
};
