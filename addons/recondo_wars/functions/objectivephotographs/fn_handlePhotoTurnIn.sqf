/*
    Recondo_fnc_handlePhotoTurnIn
    Server-side handler for when a player turns in a photo at the Intel object
    
    Parameters:
        _instanceId - STRING - Instance ID
        _rewardItemClassname - STRING - Item classname to remove from player
        _player - OBJECT - Player turning in
    
    Returns:
        Nothing
*/

if (!isServer) exitWith {};

params [
    ["_instanceId", "", [""]],
    ["_rewardItemClassname", "", [""]],
    ["_player", objNull, [objNull]]
];

if (_instanceId == "" || isNull _player) exitWith {};

// Find instance settings
private _settings = nil;
{
    if ((_x get "instanceId") == _instanceId) exitWith { _settings = _x };
} forEach RECONDO_PHOTO_INSTANCES;

if (isNil "_settings") exitWith {};

private _objectiveName = _settings get "objectiveName";
private _debugLogging = _settings getOrDefault ["debugLogging", false];
private _persistenceKey = format ["OBJPHOTO_%1", _objectiveName];

// Find a photographed marker that isn't completed yet.
// PHOTOGRAPHED is shared by all photo modules, so restrict to this instance's
// markers or the completion is saved under another module's persistence key.
if (isNil "RECONDO_PHOTO_PHOTOGRAPHED") exitWith {};

private _instanceMarkers = (RECONDO_PHOTO_ACTIVE select { (_x select 0) == _instanceId }) apply { _x select 1 };

private _markerToComplete = "";
{
    if (_x in _instanceMarkers && {!(_x in RECONDO_PHOTO_COMPLETED)}) exitWith {
        _markerToComplete = _x;
    };
} forEach RECONDO_PHOTO_PHOTOGRAPHED;

if (_markerToComplete == "") exitWith {
    ["No photo targets available to turn in."] remoteExec ["hint", _player];
};

// Remove item from player
if (_rewardItemClassname != "") then {
    // Film roll (rw_inv_film_roll) is a CfgMagazines class
    [_player, _rewardItemClassname] remoteExec [["removeItem", "removeMagazine"] select (isClass (configFile >> "CfgMagazines" >> _rewardItemClassname)), _player];
};

// Mark as completed
RECONDO_PHOTO_COMPLETED pushBack _markerToComplete;
publicVariable "RECONDO_PHOTO_COMPLETED";

// Update active status
{
    _x params ["_iId", "_mId", "_cData", "_status"];
    if (_mId == _markerToComplete) then {
        _x set [3, "completed"];
    };
} forEach RECONDO_PHOTO_ACTIVE;
publicVariable "RECONDO_PHOTO_ACTIVE";

// Save persistence
private _savedCompleted = [_persistenceKey + "_COMPLETED"] call Recondo_fnc_getSaveData;
if (isNil "_savedCompleted") then { _savedCompleted = [] };
_savedCompleted pushBack _markerToComplete;
[_persistenceKey + "_COMPLETED", _savedCompleted] call Recondo_fnc_setSaveData;
call Recondo_fnc_queueSave;

// Stops the Intel module revealing this site for the rest of the session
if (!isNil "RECONDO_INTEL_COMPLETED") then {
    [format ["%1_%2", _instanceId, _markerToComplete]] call Recondo_fnc_completeIntelTarget;
};

// Build turn-in entry. Completion is surfaced via the Intel Board rather
// than a mission-wide broadcast; _msg is still consumed by the intel log.
private _grid = mapGridPosition (getMarkerPos _markerToComplete);
private _msg = format ["%1 turned in reconnaissance photo. Grid: %2", name _player, _grid];

// Update debug markers
private _dbgMarkerName = format ["RECONDO_PHOTO_DEBUG_%1", _markerToComplete];
if (getMarkerType _dbgMarkerName != "") then {
    _dbgMarkerName setMarkerColor "ColorGrey";
    _dbgMarkerName setMarkerText format ["%1 - COMPLETE", _objectiveName];
};

// Intel log entry
if (!isNil "RECONDO_INTEL_LOG") then {
    private _timeArray = systemTimeUTC;
    private _timestamp = format ["%1-%2-%3 %4:%5",
        _timeArray select 0,
        ([_timeArray select 1] call {
            params ["_n"];
            if (_n < 10) then { format ["0%1", _n] } else { str _n }
        }),
        ([_timeArray select 2] call {
            params ["_n"];
            if (_n < 10) then { format ["0%1", _n] } else { str _n }
        }),
        ([_timeArray select 3] call {
            params ["_n"];
            if (_n < 10) then { format ["0%1", _n] } else { str _n }
        }),
        ([_timeArray select 4] call {
            params ["_n"];
            if (_n < 10) then { format ["0%1", _n] } else { str _n }
        })
    ];

    private _logEntry = createHashMapFromArray [
        ["message", _msg],
        ["timestamp", _timestamp],
        ["targetType", "photograph"],
        ["targetName", _objectiveName],
        ["grid", _grid],
        ["source", "turn_in"]
    ];
    RECONDO_INTEL_LOG insert [0, [_logEntry]];   // newest first, matching processTurnIn
    // Broadcast only the new entry; clients append locally via event handler
    RECONDO_INTEL_LOG_LATEST = _logEntry;
    publicVariable "RECONDO_INTEL_LOG_LATEST";
};

// Intel Board reflects remaining/total counts; no mission-wide broadcast here.
private _counts = [_objectiveName] call Recondo_fnc_getPhotoObjectiveCount;
_counts params ["_remaining", "_total"];

if (_debugLogging) then {
    diag_log format ["[RECONDO_PHOTO] %1 turned in photo for %2 at %3. Remaining: %4/%5", 
        name _player, _objectiveName, _markerToComplete, _remaining, _total];
};
