/*
    Recondo_fnc_reportRadioIds
    Client responder for the duplicate ACRE radio ID scan

    Description:
        Called on each client by Recondo_fnc_scanDuplicateRadioIds. Gathers
        the local player's current ACRE radio list and reports it back to
        the server together with the scan id and the player's name/UID so
        the server can aggregate and detect duplicates.

        Silent if the local machine has no interface (dedicated server /
        headless client) or ACRE isn't loaded.

    Parameters:
        0: NUMBER - Scan id issued by the server

    Returns:
        Nothing
*/

if (!hasInterface) exitWith {};
if (isNil "acre_api_fnc_getCurrentRadioList") exitWith {};
if (isNull player) exitWith {};

params [["_scanId", 0, [0]]];

private _radios = [] call acre_api_fnc_getCurrentRadioList;

[_scanId, name player, getPlayerUID player, _radios] remoteExec ["Recondo_fnc_ingestRadioIds", 2];
