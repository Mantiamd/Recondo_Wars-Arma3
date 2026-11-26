/*
    Recondo_fnc_buildTOCExport
    Build the versioned TOC export snapshot

    Description:
        Builds a single hashmap describing campaign objective and intel state
        for external tools (the TOC companion app) and stores it under the
        TOC_EXPORT save key. Built only from in-memory server state so it
        always reflects what the running mission actually uses.
        Only plain data is stored (strings, numbers, bools, arrays and
        string-keyed hashmaps) so the .vars file stays readable externally.

        Also refreshes the current session's "end" time in the SESSIONS key.

        Called by saveMission and queueSave right before they write to disk.
        Does not write to disk itself.

    Parameters:
        None

    Returns:
        BOOL - True if the export was written

    Example:
        [] call Recondo_fnc_buildTOCExport;
*/

if (!isServer) exitWith { false };

// Without the Persistence module the save tag would fall back to
// missionName_worldName and create a stray export for a non-campaign
if (isNil "RECONDO_PERSISTENCE_SETTINGS") exitWith { false };

private _settings = RECONDO_PERSISTENCE_SETTINGS;
private _campaignID = _settings get "campaignID";
private _debug = _settings get "enableDebug";

// After a Terminal reset the in-memory state is the pre-reset campaign;
// exporting it would make a reset campaign look populated until restart
if (missionProfileNamespace getVariable [format ["RECONDO_%1_RESET_PENDING", _campaignID], false]) exitWith {
    if (_debug) then {
        diag_log "[RECONDO_PERSISTENCE] TOC export skipped: reset pending.";
    };
    false
};

// Refreshed here because this runs right before every disk write
if (!isNil "RECONDO_PERSISTENCE_CURRENT_SESSION") then {
    RECONDO_PERSISTENCE_CURRENT_SESSION set ["end", systemTimeUTC];
    ["SESSIONS", RECONDO_PERSISTENCE_SESSIONS] call Recondo_fnc_setSaveData;
};

private _fnc_pos = {
    params ["_pos"];
    [round (_pos select 0), round (_pos select 1)]
};

private _fnc_site = {
    params ["_marker", "_pos", "_status", ["_isDecoy", false], ["_composition", ""]];
    createHashMapFromArray [
        ["marker", _marker],
        ["pos", [_pos] call _fnc_pos],
        ["grid", [_pos] call Recondo_fnc_posToGrid],
        ["status", _status],
        ["isDecoy", _isDecoy],
        ["composition", _composition]
    ]
};

private _fnc_objective = {
    params ["_type", "_markerPrefix", "_objectiveName", "_instSettings", "_sites"];
    createHashMapFromArray [
        ["key", format ["%1_%2_%3", _type, _markerPrefix, _objectiveName]],
        ["type", _type],
        ["instanceId", _instSettings getOrDefault ["instanceId", ""]],
        ["objectiveName", _objectiveName],
        ["markerPrefix", _markerPrefix],
        ["intelBoardCategoryName", _instSettings getOrDefault ["intelBoardCategoryName", ""]],
        ["intelWeight", _instSettings getOrDefault ["intelWeight", -1]],
        ["sites", _sites]
    ]
};

// Composition entries are either a name or [name, ...] depending on module
private _fnc_compName = {
    params ["_compData"];
    if (_compData isEqualType "") exitWith { _compData };
    if (_compData isEqualType [] && {count _compData > 0} && {(_compData select 0) isEqualType ""}) exitWith { _compData select 0 };
    ""
};

private _objectives = [];

// ========================================
// OBJECTIVE - DESTROY
// ========================================

if (!isNil "RECONDO_OBJDESTROY_INSTANCES" && {!isNil "RECONDO_OBJDESTROY_ACTIVE"}) then {
    {
        private _inst = _x;
        private _instanceId = _inst get "instanceId";
        private _sites = [];
        {
            _x params ["_iId", "_markerId", "_compData", "_status"];
            if (_iId == _instanceId) then {
                _sites pushBack ([_markerId, getMarkerPos _markerId, _status, false, [_compData] call _fnc_compName] call _fnc_site);
            };
        } forEach RECONDO_OBJDESTROY_ACTIVE;
        _objectives pushBack (["destroy", _inst get "markerPrefix", _inst get "objectiveName", _inst, _sites] call _fnc_objective);
    } forEach RECONDO_OBJDESTROY_INSTANCES;
};

// ========================================
// OBJECTIVE - HUB & SUBS
// ========================================

if (!isNil "RECONDO_HUBSUBS_INSTANCES" && {!isNil "RECONDO_HUBSUBS_ACTIVE"}) then {
    {
        private _inst = _x;
        private _instanceId = _inst get "instanceId";
        private _sites = [];
        {
            _x params ["_iId", "_hubMarker", "_compData", "_subSiteMarkers", "_isDestroyed"];
            if (_iId == _instanceId) then {
                private _site = [_hubMarker, getMarkerPos _hubMarker, ["active", "destroyed"] select _isDestroyed, false, [_compData] call _fnc_compName] call _fnc_site;
                _site set ["subSites", _subSiteMarkers apply {
                    createHashMapFromArray [
                        ["marker", _x],
                        ["pos", [getMarkerPos _x] call _fnc_pos],
                        ["grid", [getMarkerPos _x] call Recondo_fnc_posToGrid]
                    ]
                }];
                _sites pushBack _site;
            };
        } forEach RECONDO_HUBSUBS_ACTIVE;
        _objectives pushBack (["hubsubs", _inst get "markerPrefix", _inst get "objectiveName", _inst, _sites] call _fnc_objective);
    } forEach RECONDO_HUBSUBS_INSTANCES;
};

// ========================================
// OBJECTIVE - HVT
// ========================================

if (!isNil "RECONDO_HVT_INSTANCES" && {!isNil "RECONDO_HVT_LOCATIONS"}) then {
    private _captured = if (isNil "RECONDO_HVT_CAPTURED") then { [] } else { RECONDO_HVT_CAPTURED };
    {
        private _inst = _x;
        private _instanceId = _inst get "instanceId";
        (RECONDO_HVT_LOCATIONS getOrDefault [_instanceId, ["", []]]) params [["_hvtMarker", ""], ["_decoyMarkers", []]];
        private _compMap = _inst getOrDefault ["compositionMap", createHashMap];
        private _sites = [];
        if (_hvtMarker != "") then {
            private _site = [_hvtMarker, getMarkerPos _hvtMarker, ["active", "captured"] select (_instanceId in _captured), false, [_compMap getOrDefault [_hvtMarker, ""]] call _fnc_compName] call _fnc_site;
            _site set ["hvtName", _inst getOrDefault ["hvtName", ""]];
            _sites pushBack _site;
        };
        {
            _sites pushBack ([_x, getMarkerPos _x, "active", true, [_compMap getOrDefault [_x, ""]] call _fnc_compName] call _fnc_site);
        } forEach _decoyMarkers;
        private _objective = ["hvt", _inst get "markerPrefix", _inst get "objectiveName", _inst, _sites] call _fnc_objective;
        _objective set ["hvtName", _inst getOrDefault ["hvtName", ""]];
        _objectives pushBack _objective;
    } forEach RECONDO_HVT_INSTANCES;
};

// ========================================
// OBJECTIVE - HOSTAGES
// ========================================

if (!isNil "RECONDO_HOSTAGE_INSTANCES" && {!isNil "RECONDO_HOSTAGE_LOCATIONS"}) then {
    private _rescued = if (isNil "RECONDO_HOSTAGE_RESCUED") then { [] } else { RECONDO_HOSTAGE_RESCUED };
    {
        private _inst = _x;
        private _instanceId = _inst get "instanceId";
        (RECONDO_HOSTAGE_LOCATIONS getOrDefault [_instanceId, [[], [], createHashMap]]) params [["_hostageMarkers", []], ["_decoyMarkers", []], ["_assignments", createHashMap]];
        private _compMap = _inst getOrDefault ["compositionMap", createHashMap];
        private _sites = [];
        {
            private _marker = _x;
            private _hostages = (_assignments getOrDefault [_marker, []]) apply {
                _x params ["_hostageIndex", "_hostageName"];
                createHashMapFromArray [
                    ["name", _hostageName],
                    ["rescued", (format ["%1_hostage_%2", _instanceId, _hostageIndex]) in _rescued]
                ]
            };
            private _allRescued = count _hostages > 0 && {(_hostages findIf { !(_x get "rescued") }) == -1};
            private _site = [_marker, getMarkerPos _marker, ["active", "rescued"] select _allRescued, false, [_compMap getOrDefault [_marker, ""]] call _fnc_compName] call _fnc_site;
            _site set ["hostages", _hostages];
            _sites pushBack _site;
        } forEach _hostageMarkers;
        {
            _sites pushBack ([_x, getMarkerPos _x, "active", true, [_compMap getOrDefault [_x, ""]] call _fnc_compName] call _fnc_site);
        } forEach _decoyMarkers;
        _objectives pushBack (["hostage", _inst get "markerPrefix", _inst get "objectiveName", _inst, _sites] call _fnc_objective);
    } forEach RECONDO_HOSTAGE_INSTANCES;
};

// ========================================
// OBJECTIVE - JAMMER
// ========================================

if (!isNil "RECONDO_JAMMER_INSTANCES" && {!isNil "RECONDO_JAMMER_ACTIVE"}) then {
    {
        private _inst = _x;
        private _instanceId = _inst get "instanceId";
        private _sites = [];
        {
            _x params ["_iId", "_markerId", "_compData", "_status"];
            if (_iId == _instanceId) then {
                _sites pushBack ([_markerId, getMarkerPos _markerId, _status, false, [_compData] call _fnc_compName] call _fnc_site);
            };
        } forEach RECONDO_JAMMER_ACTIVE;
        _objectives pushBack (["jammer", _inst get "markerPrefix", _inst get "objectiveName", _inst, _sites] call _fnc_objective);
    } forEach RECONDO_JAMMER_INSTANCES;
};

// ========================================
// OBJECTIVE - PHOTOGRAPHS
// ========================================

if (!isNil "RECONDO_PHOTO_INSTANCES" && {!isNil "RECONDO_PHOTO_ACTIVE"}) then {
    {
        private _inst = _x;
        private _instanceId = _inst get "instanceId";
        private _sites = [];
        {
            _x params ["_iId", "_markerId", "_compData", "_status"];
            if (_iId == _instanceId) then {
                _sites pushBack ([_markerId, getMarkerPos _markerId, _status, false, [_compData] call _fnc_compName] call _fnc_site);
            };
        } forEach RECONDO_PHOTO_ACTIVE;
        _objectives pushBack (["photograph", _inst get "markerPrefix", _inst get "objectiveName", _inst, _sites] call _fnc_objective);
    } forEach RECONDO_PHOTO_INSTANCES;
};

// ========================================
// POO SITE HUNT
// ========================================

if (!isNil "RECONDO_POO_INSTANCES") then {
    private _destroyed = if (isNil "RECONDO_POO_DESTROYED") then { [] } else { RECONDO_POO_DESTROYED };
    {
        private _inst = _x;
        private _selected = _inst getOrDefault ["selectedMarkers", []];
        private _targets = _inst getOrDefault ["targetAssignments", []];
        private _sites = [];
        {
            private _site = [_x, getMarkerPos _x, ["active", "destroyed"] select (_x in _destroyed)] call _fnc_site;
            _site set ["targetMarker", _targets param [_forEachIndex, ""]];
            _sites pushBack _site;
        } forEach _selected;
        _objectives pushBack (["poo", _inst get "pooMarkerPrefix", _inst get "objectiveName", _inst, _sites] call _fnc_objective);
    } forEach RECONDO_POO_INSTANCES;
};

// ========================================
// CAMPS - RANDOM (re-rolled every session)
// ========================================

if (!isNil "RECONDO_CAMPSRANDOM_INSTANCES" && {!isNil "RECONDO_CAMPSRANDOM_ACTIVE"}) then {
    {
        private _inst = _x;
        private _instanceId = _inst get "instanceId";
        private _sites = [];
        {
            _x params ["_iId", "_markerId", "_composition", "_isModPath", "_spawnState"];
            if (_iId == _instanceId) then {
                private _site = [_markerId, getMarkerPos _markerId, "active", false, _composition] call _fnc_site;
                _site set ["spawnState", _spawnState];
                _sites pushBack _site;
            };
        } forEach RECONDO_CAMPSRANDOM_ACTIVE;
        _objectives pushBack (["camp", _inst get "markerPrefix", _inst get "campName", _inst, _sites] call _fnc_objective);
    } forEach RECONDO_CAMPSRANDOM_INSTANCES;
};

// ========================================
// SOIL SAMPLE
// ========================================

// RECONDO_SOIL_TURNED_IN is a single global shared by all Soil modules,
// so only the last-initialized instance carries the progress
if (!isNil "RECONDO_SOIL_SETTINGS" && {!isNil "RECONDO_SOIL_TURNED_IN"}) then {
    private _inst = RECONDO_SOIL_SETTINGS;
    private _required = _inst getOrDefault ["samplesRequired", 1];
    private _sites = [];
    {
        private _pos = _y getOrDefault ["position", [0, 0, 0]];
        private _site = [_x, _pos, ["active", "completed"] select (_y getOrDefault ["complete", false])] call _fnc_site;
        _site set ["turnedIn", _y getOrDefault ["turnedIn", 0]];
        _site set ["required", _required];
        _sites pushBack _site;
    } forEach RECONDO_SOIL_TURNED_IN;
    _objectives pushBack (["soil", _inst get "markerPrefix", _inst get "objectiveName", _inst, _sites] call _fnc_objective);
};

// ========================================
// INTEL
// ========================================

private _completedIds = if (isNil "RECONDO_INTEL_COMPLETED") then { [] } else { RECONDO_INTEL_COMPLETED };
private _intelTargets = [];

if (!isNil "RECONDO_INTEL_TARGETS") then {
    {
        _x params ["_type", "_id", "_pos", "_data", "_weight"];
        private _marker = if (!isNil "_data" && {_data isEqualType createHashMap}) then { _data getOrDefault ["marker", ""] } else { "" };
        _intelTargets pushBack (createHashMapFromArray [
            ["id", _id],
            ["type", _type],
            ["marker", _marker],
            ["pos", [_pos] call _fnc_pos],
            ["grid", [_pos] call Recondo_fnc_posToGrid],
            ["weight", _weight],
            ["completed", _id in _completedIds]
        ]);
    } forEach RECONDO_INTEL_TARGETS;
};

// Keys are group callsigns, which can differ between sessions
private _revealed = createHashMap;
if (!isNil "RECONDO_INTEL_REVEALED") then {
    {
        _revealed set [_x, +_y];
    } forEach RECONDO_INTEL_REVEALED;
};

// ========================================
// STORE
// ========================================

private _export = createHashMapFromArray [
    ["schema", 1],
    ["campaignID", _campaignID],
    ["missionName", missionName],
    ["worldName", worldName],
    ["worldSize", worldSize],
    ["saveTime", systemTimeUTC],
    ["objectives", _objectives],
    ["intelTargets", _intelTargets],
    ["revealed", _revealed]
];

["TOC_EXPORT", _export] call Recondo_fnc_setSaveData;

if (_debug) then {
    diag_log format ["[RECONDO_PERSISTENCE] TOC export built: %1 objectives, %2 intel targets", count _objectives, count _intelTargets];
};

true
