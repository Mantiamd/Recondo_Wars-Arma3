---
name: moduletemplate
description: Standard boilerplate and patterns for creating new Eden Editor modules in Recondo Wars
---

# Standard Module Init Pattern

Every new module init function (`fn_module<Name>.sqf`) must follow this structure. Remove sections marked OPTIONAL if they don't apply.

## Boilerplate Template

```sqf
/*
    Recondo_fnc_module<Name>
    Main initialization for <Name> module

    Description:
        <Brief description of what the module does.>

    Priority: <number> (<category> — see edenrules skill)

    Parameters:
        _logic     - Module logic object
        _units     - Synchronized units (unused unless stated)
        _activated - Whether module is activated
*/

params ["_logic", "_units", "_activated"];

// --- LOCALITY GUARD ---
// Choose ONE (see "Locality" in Rules). Default is server-only:
// Server-authoritative AI, spawning, persistence, tracking:
if (!isServer) exitWith {};
// Client-side UI, hints, interface effects (only in code that actually runs on
// clients; never reaches a dedicated server):
// if (!hasInterface) exitWith {};
// Omit the guard ONLY if the logic genuinely must run on both server and clients.

// --- ACTIVATION GUARD ---
if (!_activated) exitWith {
    diag_log "[RECONDO_<TAG>] Module not activated.";
};

// --- SINGLETON GUARD (OPTIONAL) ---
// Include ONLY for modules that must never run more than once per mission.
// Omit for multi-instance modules (e.g., AI Tweaks, Bad Civi, Custom Site Spawn).
if (!isNil "RECONDO_<TAG>_INITIALIZED") exitWith {
    diag_log "[RECONDO_<TAG>] WARNING: Module already initialized. Skipping duplicate.";
};
RECONDO_<TAG>_INITIALIZED = true;

// ========================================
// READ MODULE ATTRIBUTES
// ========================================

private _debugLogging = _logic getVariable ["debuglogging", false];
if (RECONDO_MASTER_DEBUG) then { _debugLogging = true; };

// Read attributes using lowercase variable names matching CfgVehicles property names:
// private _myParam = _logic getVariable ["myparam", defaultValue];

// ========================================
// VALIDATE
// ========================================

// Exit early with a clear error if required attributes are missing or invalid:
// if (_requiredParam == "") exitWith {
//     diag_log "[RECONDO_<TAG>] ERROR: <param> not configured. Module disabled.";
// };

// ========================================
// STORE SETTINGS
// ========================================

// Use a hashmap for settings when the module has helper functions or loops:
// private _settings = createHashMap;
// _settings set ["myParam", _myParam];
// _settings set ["debugLogging", _debugLogging];
// RECONDO_<TAG>_SETTINGS = _settings;

// For multi-instance modules, push to a global array:
// if (isNil "RECONDO_<TAG>_INSTANCES") then { RECONDO_<TAG>_INSTANCES = []; };
// RECONDO_<TAG>_INSTANCES pushBack _settings;

// ========================================
// PERSISTENCE LOAD (OPTIONAL)
// ========================================
// Persistence is opt-in. Omit this and the save section if the module keeps no
// state across sessions. _enablePersistence is the module's own opt-in attribute.

// if (_enablePersistence && {!isNil "RECONDO_PERSISTENCE_SETTINGS"}) then {
//     private _savedData = ["<TAG>_SaveKey", defaultValue] call Recondo_fnc_getSaveData;
//     // Apply saved data...
// };

// ========================================
// MAIN LOGIC
// ========================================

// Module-specific initialization here.

// ========================================
// PERSISTENCE SAVE (OPTIONAL)
// ========================================
// Save when the state changes (for example in the handler that records the
// change), not from a custom save loop:
//
// if (_enablePersistence && {!isNil "RECONDO_PERSISTENCE_SETTINGS"}) then {
//     ["<TAG>_SaveKey", _stateToSave] call Recondo_fnc_setSaveData; // memory only
//     call Recondo_fnc_queueSave;                                   // throttled disk commit
// };
//
// Do NOT call saveMissionProfileNamespace directly for normal persistence.
// Use [false] call Recondo_fnc_saveMission only when a full mission save is
// intended; it saves only the systems fn_saveMission.sqf explicitly calls.

// ========================================
// FINAL LOG
// ========================================

diag_log format ["[RECONDO_<TAG>] Module initialized. <summary info>"];
```

## Rules

### Locality

| Module runs on... | Guard | When to use |
|---|---|---|
| Server only | `if (!isServer) exitWith {};` | Server-authoritative AI, spawning, persistence, tracking |
| Interface clients | `if (!hasInterface) exitWith {};` | Client-side UI, hints, interface effects, and other player-facing functionality. Never runs on a dedicated server. |
| All machines | Omit the guard | Only when the logic genuinely must execute on both server and clients, such as appropriate global environment or initialization logic |
| Owner of synced object | `if (!local _syncedObj) exitWith {};` | Rare — only when logic must run where the object is local |

- Never run AI logic on all clients. Always handle locality explicitly.
- Client-side UI must not be written so that it depends on running on a dedicated server, which has no interface.
- `isGlobal = 0` is the project norm (see `edenrules`), so a module function normally runs only on the server. Client-side work is usually delivered from the server to clients (for example `remoteExec` with the JIP flag, as in RW Radio and Sensors) or runs from the addon's client init. A `hasInterface` guard belongs in code that actually executes on clients, not at the top of a server-run module function.
- The `local _syncedObj` guard is not used in any current `fn_module*.sqf`; keep it for the rare case described above.

### Persistence (optional)

- Persistence is opt-in. Do not add persistence handling to a module that doesn't need to retain state.
- Update saved data with `Recondo_fnc_setSaveData` (memory only). Follow it with `Recondo_fnc_queueSave` for incremental changes that should reach disk soon. Use `Recondo_fnc_saveMission` only for an intended full mission save.
- Do not call `saveMissionProfileNamespace` directly as the normal persistence pattern, and do not add a custom save loop where the existing system already covers the behavior. See the "Save behavior" section of the `edenrules` skill.

### Singleton vs Multi-Instance

- **Singleton** (place once): Add the `RECONDO_<TAG>_INITIALIZED` guard. Examples: Persistence, Player Persistence, RW Radio.
- **Multi-instance** (place many): Use `RECONDO_<TAG>_INSTANCES` array. Each placement pushes its own settings hashmap. Examples: AI Tweaks, Bad Civi, Custom Site Spawn, Foot Patrols.

### Debug Logging

- Always read `debuglogging` attribute from the module.
- Always override with `RECONDO_MASTER_DEBUG` if it's true.
- Use the pattern: `if (_debugLogging) then { diag_log format ["[RECONDO_<TAG>] ..."]; };`
- Use `[RECONDO_<TAG>]` prefix for all log lines. Keep the tag short and consistent.

### Attribute Reading

- Use `_logic getVariable ["lowercasename", defaultValue]`.
- The variable name must match the `property` name in `CfgVehicles.hpp` (always lowercase).
- Parse comma/newline-separated classname strings with `Recondo_fnc_parseClassnames`.

### Global Variable Naming

- All globals: `RECONDO_<TAG>_<PURPOSE>`
- Settings hashmap: `RECONDO_<TAG>_SETTINGS`
- Instance array: `RECONDO_<TAG>_INSTANCES`
- Initialized flag: `RECONDO_<TAG>_INITIALIZED`
- Handler IDs (if you need to remove them later): `RECONDO_<TAG>_<HANDLER_NAME>_EH`
- Initialize globals in `fn_preInit.sqf` only if they are read before the module runs. Don't add write-only globals.

### CfgVehicles / Cfg3DEN / CfgFunctions Checklist

When creating a new module, update these (items 2, 3 and 5 are conditional, as described):

1. **`CfgVehicles.hpp`** — Add `class Recondo_Module_<Name>: Module_F { ... }` with attributes.
2. **`Cfg3DEN.hpp`** (only if the module uses categorized Eden attributes) — Add `class Recondo_Module_<Name> { class AttributeCategories { ... }; };` as a top-level block inside `class Cfg3DEN`. Do NOT nest inside another module's block. See "Cfg3DEN Category Definitions" below.
3. **`CfgFunctions.hpp`** (only if the module has a `function` attribute) — Register the function class and files. Data-carrier modules with no `function` attribute (for example `Recondo_Module_CustomHVTProfile` and `Recondo_Module_CustomHostageProfile`, which are read by a synced Objective module) need no function registration.
4. **`config.cpp`** — Add `Recondo_Module_<Name>` to the `units[]` array in `CfgPatches`.
5. **`fn_preInit.sqf`** — Add globals only if needed (read before module init).

#### Cfg3DEN Category Definitions

- A `Cfg3DEN.hpp` category definition is only needed when the module's attributes use `category = "..."` in `CfgVehicles.hpp`. A module with no categorized attributes needs no `Cfg3DEN.hpp` entry (for example `Recondo_Module_StaticWeaponLimit`).
- Every `category = "..."` value used in the module's `CfgVehicles.hpp` attributes must have an exactly matching category class (same spelling) in `Cfg3DEN.hpp`. Check this after adding or renaming categories.
- For new modules, follow the project's per-module pattern: a top-level `class Recondo_Module_<Name> { class AttributeCategories { class <CategoryName> { displayName = "..."; collapsed = 0; class Attributes {}; }; }; };` block inside `class Cfg3DEN`.
- Some older modules define their categories in the shared `Cfg3DEN >> Object >> AttributeCategories` block instead. Leave existing modules as they are; do not migrate them to the per-module pattern as part of unrelated work.

### Header Comment

Always include: function name, description, priority with reasoning, and parameter list. See template above.
