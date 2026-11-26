/*
    Recondo_fnc_deleteCampaignKeys
    Delete every saved key belonging to one campaign

    Description:
        Removes every missionProfileNamespace variable whose name starts with
        "recondo_<campaignID>_". Used by deleteSave and the Terminal reset so
        that every module's keys are cleared without maintaining key lists.

        Campaign IDs can contain underscores, so "recondo_op_" is also a prefix
        of campaign "OP_2"'s keys. Other campaigns are discovered from their
        metadata / TOC_EXPORT keys, and keys matching a longer campaign's prefix
        are skipped. A campaign that has never written either key cannot be
        detected this way.

        Does not write to disk; callers decide how to commit.

    Parameters:
        0: STRING - Campaign ID

    Returns:
        ARRAY - Names of deleted variables (lowercase)

    Example:
        private _deleted = [_campaignID] call Recondo_fnc_deleteCampaignKeys;
*/

if (!isServer) exitWith { [] };

params [["_campaignID", "", [""]]];

if (_campaignID == "") exitWith { [] };

// allVariables returns lowercase names
private _prefix = toLower format ["recondo_%1_", _campaignID];
private _allVars = allVariables missionProfileNamespace;

private _longerPrefixes = [];
{
    private _var = _x;
    {
        private _ending = _x;
        private _idLength = count _var - 8 - count _ending;
        if (_idLength > 0 && {_var find "recondo_" == 0} && {(_var select [count _var - count _ending]) == _ending}) then {
            private _otherPrefix = format ["recondo_%1_", _var select [8, _idLength]];
            if (count _otherPrefix > count _prefix && {_otherPrefix find _prefix == 0}) then {
                _longerPrefixes pushBackUnique _otherPrefix;
            };
        };
    } forEach ["_metadata", "_toc_export"];
} forEach _allVars;

private _deleted = [];
{
    private _var = _x;
    if (_var find _prefix == 0 && {(_longerPrefixes findIf { _var find _x == 0 }) == -1}) then {
        missionProfileNamespace setVariable [_var, nil];
        _deleted pushBack _var;
    };
} forEach _allVars;

if (count _longerPrefixes > 0) then {
    diag_log format ["[RECONDO_PERSISTENCE] deleteCampaignKeys: kept keys of overlapping campaigns %1", _longerPrefixes];
};

_deleted
