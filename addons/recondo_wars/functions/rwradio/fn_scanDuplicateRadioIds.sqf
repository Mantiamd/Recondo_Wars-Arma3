/*
    Recondo_fnc_scanDuplicateRadioIds
    Diagnostic sweep for duplicate ACRE radio IDs across connected players

    Description:
        Runs on the server. Fans out a report request to every client,
        collects each client's acre_api_fnc_getCurrentRadioList, then
        aggregates and logs any radio ID that shows up on more than one
        player. Duplicate baked ACRE IDs are the mod's known cause of
        "can hear everyone but cannot be heard" (see fn_applyPersistedLoadout
        header) - this scan surfaces them in the RPT so we stop guessing.

        Gated on the RW Radio module's debug flag. Uses a monotonically
        increasing scan id so responses from a previous scan can't taint
        the current one. Waits a fixed grace period for clients to answer
        rather than blocking on an ack count (players may be JIPing).

    Parameters:
        None

    Returns:
        Nothing
*/

if (!isServer) exitWith {};
if (isNil "RECONDO_RWR_SETTINGS") exitWith {};
if (!(RECONDO_RWR_SETTINGS get "enableDebug")) exitWith {};
if (isNil "acre_api_fnc_getCurrentRadioList") exitWith {};   // ACRE not loaded

// Skip when nobody to scan (dedicated server with 0 clients or headless-only)
private _humans = allPlayers select { !(_x in entities "HeadlessClient_F") };
if (count _humans == 0) exitWith {};

// Bump the scan id so stragglers from the previous scan get dropped
RECONDO_RWR_DUP_SCAN_ID = (missionNamespace getVariable ["RECONDO_RWR_DUP_SCAN_ID", 0]) + 1;
RECONDO_RWR_DUP_SCAN_RESULTS = createHashMap;
private _scanId = RECONDO_RWR_DUP_SCAN_ID;

// Fan-out to every client (server excluded)
[_scanId] remoteExec ["Recondo_fnc_reportRadioIds", -2];

// After a grace period, aggregate what we got back
[{
    params ["_scanId"];

    if (isNil "RECONDO_RWR_DUP_SCAN_RESULTS") exitWith {};
    if (_scanId != (missionNamespace getVariable ["RECONDO_RWR_DUP_SCAN_ID", -1])) exitWith {};

    // Invert: radioId -> [playerName, playerName, ...]
    private _byRadio = createHashMap;
    {
        _y params ["_name", "_radios"];
        {
            private _holders = _byRadio getOrDefault [_x, []];
            _holders pushBack _name;
            _byRadio set [_x, _holders];
        } forEach _radios;
    } forEach RECONDO_RWR_DUP_SCAN_RESULTS;

    // Flag any radio id owned by more than one player
    private _dupCount = 0;
    {
        if (count _y > 1) then {
            _dupCount = _dupCount + 1;
            diag_log format [
                "[RECONDO_RWR] DUPLICATE ACRE RADIO ID: '%1' held by %2 - fix the loadout template with acre_api_fnc_filterUnitLoadout",
                _x, _y
            ];
        };
    } forEach _byRadio;

    if ((RECONDO_RWR_SETTINGS get "enableDebug") && {_dupCount == 0}) then {
        diag_log format ["[RECONDO_RWR] Radio ID scan clean - %1 player(s), %2 unique radio id(s)",
            count RECONDO_RWR_DUP_SCAN_RESULTS, count _byRadio];
    };

    RECONDO_RWR_DUP_SCAN_RESULTS = nil;
}, [_scanId], 8] call CBA_fnc_waitAndExecute;
