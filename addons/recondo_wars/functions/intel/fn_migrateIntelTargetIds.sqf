/*
    Recondo_fnc_migrateIntelTargetIds
    Rewrites legacy intel target IDs to an objective's current instance ID

    Description:
        Objective instance IDs used to include a load-order index
        (e.g. "objdestroy_Weapons Cache_0"), so saved intel target IDs
        ("<instanceId>_<marker>") broke whenever module order changed.
        This rewrites any legacy ID in RECONDO_INTEL_REVEALED and
        RECONDO_INTEL_COMPLETED of the form "<typeTag>_<objectiveName>_<n>_<marker>"
        to "<newInstanceId>_<marker>" and removes duplicates.
        Safe to run every session: IDs already in the new form are untouched.

        Must run after the Intel module has loaded its saved data and
        before the objective registers its targets.

    Parameters:
        _typeTag - STRING - Legacy instance ID type prefix (e.g. "objdestroy")
        _objectiveName - STRING - Objective name used in the legacy ID
        _newInstanceId - STRING - Current stable instance ID
        _markers - ARRAY - Marker names owned by this objective

    Returns:
        NUMBER - Count of IDs rewritten

    Example:
        ["objdestroy", _objectiveName, _instanceId, _selectedMarkers] call Recondo_fnc_migrateIntelTargetIds;
*/

if (!isServer) exitWith { 0 };

params [
    ["_typeTag", "", [""]],
    ["_objectiveName", "", [""]],
    ["_newInstanceId", "", [""]],
    ["_markers", [], [[]]]
];

if (_typeTag == "" || _newInstanceId == "" || count _markers == 0) exitWith { 0 };
if (isNil "RECONDO_INTEL_REVEALED" || isNil "RECONDO_INTEL_COMPLETED") exitWith { 0 };

private _oldPrefix = format ["%1_%2_", _typeTag, _objectiveName];

// Returns the new ID for a legacy ID, or "" if the ID is not a legacy ID of this objective.
// The part between the legacy prefix and the marker must be the numeric load-order index,
// which keeps IDs from other objectives with overlapping names from matching.
private _fnc_newId = {
    params ["_id"];
    if (_id find _oldPrefix != 0) exitWith { "" };
    private _result = "";
    {
        private _suffix = "_" + _x;
        private _middleLength = count _id - count _oldPrefix - count _suffix;
        if (_middleLength > 0 && {(_id select [count _id - count _suffix]) == _suffix}) then {
            private _middle = _id select [count _oldPrefix, _middleLength];
            if (_middle regexMatch "^[0-9]+$") exitWith {
                _result = format ["%1_%2", _newInstanceId, _x];
            };
        };
        if (_result != "") exitWith {};
    } forEach _markers;
    _result
};

private _fnc_migrateList = {
    params ["_ids"];
    private _changed = 0;
    private _out = [];
    {
        private _newId = [_x] call _fnc_newId;
        if (_newId != "") then { _changed = _changed + 1 } else { _newId = _x };
        _out pushBackUnique _newId;
    } forEach _ids;
    [_out, _changed]
};

private _total = 0;
private _revealedUpdates = [];

{
    ([_y] call _fnc_migrateList) params ["_newIds", "_changed"];
    if (_changed > 0) then {
        _revealedUpdates pushBack [_x, _newIds];
        _total = _total + _changed;
    };
} forEach RECONDO_INTEL_REVEALED;

{
    RECONDO_INTEL_REVEALED set _x;
} forEach _revealedUpdates;

([RECONDO_INTEL_COMPLETED] call _fnc_migrateList) params ["_newCompleted", "_completedChanged"];
if (_completedChanged > 0) then {
    RECONDO_INTEL_COMPLETED = _newCompleted;
    _total = _total + _completedChanged;
};

if (_total == 0) exitWith { 0 };

publicVariable "RECONDO_INTEL_REVEALED";
publicVariable "RECONDO_INTEL_COMPLETED";

private _enablePersistence = if (isNil "RECONDO_INTEL_SETTINGS") then { false } else { RECONDO_INTEL_SETTINGS getOrDefault ["enablePersistence", true] };
if (_enablePersistence) then {
    private _revealedArray = [];
    {
        _revealedArray pushBack [_x, _y];
    } forEach RECONDO_INTEL_REVEALED;
    ["INTEL_REVEALED", _revealedArray] call Recondo_fnc_setSaveData;
    ["INTEL_COMPLETED", RECONDO_INTEL_COMPLETED] call Recondo_fnc_setSaveData;
    call Recondo_fnc_queueSave;
};

diag_log format ["[RECONDO_INTEL] Migrated %1 legacy intel target IDs to '%2'", _total, _newInstanceId];

_total
