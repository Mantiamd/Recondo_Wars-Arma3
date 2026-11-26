/*
    Recondo_fnc_ingestRadioIds
    Server-side ingest for the duplicate ACRE radio ID scan

    Description:
        Receives one client's radio list from Recondo_fnc_reportRadioIds
        and stores it keyed by UID in RECONDO_RWR_DUP_SCAN_RESULTS. Drops
        responses from an older scan generation so a late reply can't
        corrupt the current tally.

    Parameters:
        0: NUMBER - Scan id the client is responding to
        1: STRING - Player name
        2: STRING - Player UID
        3: ARRAY  - Radio IDs from acre_api_fnc_getCurrentRadioList

    Returns:
        Nothing
*/

if (!isServer) exitWith {};

params [["_scanId", -1, [0]], ["_name", "", [""]], ["_uid", "", [""]], ["_radios", [], [[]]]];

// Ignore replies from a previous scan generation
if (_scanId != (missionNamespace getVariable ["RECONDO_RWR_DUP_SCAN_ID", -1])) exitWith {};
if (_uid == "") exitWith {};

if (isNil "RECONDO_RWR_DUP_SCAN_RESULTS") then {
    RECONDO_RWR_DUP_SCAN_RESULTS = createHashMap;
};

RECONDO_RWR_DUP_SCAN_RESULTS set [_uid, [_name, _radios]];
