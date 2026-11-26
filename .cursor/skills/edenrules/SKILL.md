---
name: edenrules
description: Rules and guidelines for creating Eden Editor modules in the Recondo Wars mod
---

# Overview

General module requirements (`Module_F`, `function` attribute, mission-start execution, synchronized-only effects, JIP/save-load safety, locality) live in `.cursor/rules/arma3-development.mdc`. This skill covers only project-specific module configuration, execution order, and persistence ordering. For the init-function boilerplate, see `.cursor/skills/moduletemplate/SKILL.md`.

Source of truth: `addons/recondo_wars/CfgVehicles.hpp`. If this skill disagrees with it, the config wins and this skill should be updated.

# Module Configuration Conventions (observed in `CfgVehicles.hpp`)

- Every module class is `class Recondo_Module_<Name>: Module_F` and is listed in `CfgPatches` `units[]` in `addons/recondo_wars/config.cpp`.
- `isGlobal = 0` is the project norm (70 of 71 modules). Server-only init functions guard with `if (!isServer) exitWith {}` and `if (!_activated) exitWith {}`. Do not set `isGlobal = 1` unless the module truly needs to run on every machine.
- The only `isGlobal = 1` module is `Recondo_Module_Sensors`. It still exits on non-servers and pushes client setup with `remoteExec [..., 0, true]` so JIP players get it.
- Data-carrier modules have no `function` attribute: `Recondo_Module_CustomHVTProfile` and `Recondo_Module_CustomHostageProfile`. Their attributes are read by the synced Objective module through `Recondo_fnc_gatherCustomProfiles`. They use priority 3 and are not registered in `CfgFunctions`.

# Module Execution Priority (functionPriority)

In Arma 3 Eden modules, `functionPriority` determines execution order:
- **Lower number = Higher priority = Runs FIRST**
- **Higher number = Lower priority = Runs LATER**

Modules sharing the same number should not depend on each other's init. Order among equal priorities is not established anywhere in the project files.

## Priority Tiers

| Priority | Category | Purpose | Examples |
|----------|----------|---------|----------|
| 0 | Core/Foundation | Load saved data, initialize systems others depend on | Persistence |
| 1-4 | Infrastructure | Set global settings, configure AI behavior, register data other modules read | AI Tweaks, Player Options, Intel, Player Persistence, Objective - HVT |
| 5-9 | Feature Modules | Spawn entities, create triggers, consume saved data | Static Defense Randomized, Foot Patrols, Add AI Crew |
| 10+ | UI/Presentation/Late Consumers | Client-facing UI and presentation, plus modules that lazily consume other modules' registered data at interaction time or through periodic sweeps | Spectator Cam, NPC Dialog, Side Markers, Kit Carson, Terminal |

Modules in the 10+ tier must not require dependency data during their own initialization. They read other modules' data later (when a player interacts, or when a periodic sweep runs), so exact init order does not matter for them.

Values actually in use: 0, 1, 3, 4, 5, 10. Values 2 and 6-9 are unused. Within tier 1-4 the project uses informal bands:

- **1**: settings and core systems (AI Tweaks, Player Options, Intel, Smarter AAA, Weather), plus several standalone modules.
- **3**: modules that register after a priority-0/1 provider, and data carriers (Player/Vehicle/Inventory Persistence, Intel Items, Intel Board, Custom HVT/Hostage Profile).
- **4**: the Objective - Destroy, Hub & Subs, HVT, Jammer and Photographs modules.

## Current Module Priorities

Snapshot of `CfgVehicles.hpp` in the working tree (71 modules). Names omit the `Recondo_Module_` prefix.

- **0**: Persistence
- **1**: AITweaks, PlayerOptions, ArsenalArea, DisableRationsArea, JIPArea, SpectatorObject, SmarterAAA, Intel, Weather, PerfMonitor, ChatControl, OutpostTele, PlayerLimitations, PlayerIntelDrops, EldestSon, DeployableRallypoint, ReconPoints, StaticWeaponLimit, CustomSiteSpawn
- **3**: IntelItems, IntelBoard, CustomHVTProfile, CustomHostageProfile, CivilianPOL, PlayerPersistence, VehiclePersistence, InventoryPersistence, RoleplayerSource, OPORD
- **4**: ObjectiveDestroy, ObjectiveHubSubs, ObjectiveHVT, ObjectiveJammer, ObjectivePhotographs
- **5**: StaticDefenseRandomized, FootPatrols, AddAICrew, STABO, PathPatrols, RWRadio, SurvivalRadio, Trackers, ReinforcementWaves, Wiretap, ObjectiveHostages, AmbientSound, ConvoySystem, CiviliansWorking, CivilianTraffic, CampsRandom, PsychWarfare, Sensors, BadCivi, DestroyPowergrid, POOSiteHunt, HanoiHannah, VillageUprising, WaveAttack, QRFMounted, SoilSample, SOGTracker, OutpostSystem, RiverTraffic, Commander, NearAmbush
- **10**: SpectatorCam, NPCDialog, KitCarson, SideMarkers, Terminal

To regenerate or check a single module, don't trust this list; run:

```
rg -n "class Recondo_Module_|functionPriority" addons/recondo_wars/CfgVehicles.hpp
```

## Choosing a Priority for a New Module

1. List what the module reads from other modules: settings hashmaps, `*_INSTANCES` arrays, `RECONDO_PERSISTENCE_SETTINGS`, intel or recon registries. Look up each provider's priority in `CfgVehicles.hpp`.
2. Set the new priority **strictly higher** than every provider. Never rely on order within the same number.
3. Pick the tier that matches the role:
   - Publishes the persistence campaign/settings that all save keys depend on: **0**. Only Persistence does this.
   - Sets global settings or a core system others read at init (for example `SmarterAAA` before the spawners): **1-2**.
   - Registers state with, or depends on, a priority-0/1 provider (persistence registrars, Intel Items after Intel) or carries data for another module: **3**. The existing Objective - Destroy, Hub & Subs, HVT, Jammer and Photographs modules use **4**; the config doesn't state why, and Objective - Hostages uses 5.
   - Spawns entities or is a feature module, including ones with no dependencies: **5**. Existing standalone modules such as STABO, Commander and Wave Attack use 5.
   - Presentation, or a late consumer that reads data other modules register only at interaction time or in a periodic sweep: **10**. It must not need that data during its own init. Kit Carson reads the Intel pool when a player talks to an informant, and Side Markers sweeps other modules' state arrays periodically (it also delays its first sweep so priority-5 modules have registered).
4. If no dependency exists and it isn't a feature or UI module, use **1**.
5. Record the choice and reasoning in the module's header comment (format in `moduletemplate`). Only some existing modules do this, so check the module's own header before assuming a priority is documented.
6. If you cannot tell what a module depends on from its code, do not guess a priority. Ask.

# Persistence Ordering

Persistence is opt-in. Many modules never touch it, so do not add persistence handling to a module that doesn't need to retain state.

## What the Persistence module (priority 0) does

Source: `functions/persistence/fn_modulePersistence.sqf`, `fn_getSaveTag.sqf`, `fn_getSaveData.sqf`, `fn_setSaveData.sqf`, `fn_loadMission.sqf`.

- Builds the settings hashmap, including `campaignID`, and publishes it as `RECONDO_PERSISTENCE_SETTINGS`. `fn_preInit.sqf` initializes it to `nil`.
- Starts the auto-save loop.
- Optionally calls `Recondo_fnc_loadMission` (`loadonstart`). It exits early if no saved metadata exists. Otherwise it loads markers and player statistics, and handles Vehicle and Inventory persistence through deferred registry waits (see "Registrars that run after Persistence").
- Does NOT restore players at startup. See "Player restoration" below.
- Does NOT load every module's data. Each module reads its own keys with `Recondo_fnc_getSaveData` during its own init.

## Why the ordering matters

`Recondo_fnc_getSaveTag` builds the key from `RECONDO_PERSISTENCE_SETTINGS`'s `campaignID`. If the settings are `nil`, it silently falls back to `missionName_worldName`. A module reading before the Persistence module has run would use a different key whenever a custom campaign ID is set. That is the real reason consumers must run after priority 0.

For when data is written to disk, see "Save behavior".

## Guard pattern

When checking for persistence data, verify `!isNil "RECONDO_PERSISTENCE_SETTINGS"` before calling `Recondo_fnc_getSaveData`.

The dominant form combines the module's own opt-in attribute with that check:

```sqf
if (_enablePersistence && {!isNil "RECONDO_PERSISTENCE_SETTINGS"}) then {
    private _saved = [_persistenceTag, []] call Recondo_fnc_getSaveData;
    // ...
};
```

Seen in `fn_moduleStaticDefenseRandomized.sqf`, `fn_moduleFootPatrols.sqf`, `fn_moduleRWRadio.sqf` and `fn_moduleHanoiHannah.sqf`. A few modules (for example Objective - Destroy, HVT, Hostages, Jammer, Photographs, Hub & Subs, Intel, and Custom Site Spawn) call `getSaveData` without the settings check. They are safe only because the Persistence module is priority 0. New code should use the guard.

## Registrars that run after Persistence

Player, Vehicle and Inventory Persistence (priority 3) register their own state after the priority-0 module's init. `loadMission` handles vehicles and inventories with `CBA_fnc_waitUntilAndExecute` (30 s timeout) until `RECONDO_VEHICLE_PERSISTENCE_UNITS` and `RECONDO_INVENTORY_PERSISTENCE_CONTAINERS` are non-empty. Follow this wait-for-registration approach rather than raising a module to priority 0.

## Player restoration

- `fn_preInit.sqf` sets `RECONDO_PLAYER_PERSISTENCE_ENABLED = false`. Only `fn_modulePlayerPersistence.sqf` (priority 3) sets it to `true`.
- `loadMission` checks that flag before calling `Recondo_fnc_loadPlayers`. It runs from the priority-0 module, before the flag is set, so under the current priority arrangement the `loadPlayers` startup branch is skipped. `loadPlayers` has no other caller.
- Players are restored by the Player Persistence module's own `PlayerConnected` event handler. It waits for the unit, applies the module's restore delay, then reads `PLAYER_PERSIST_DATA` and applies position, direction and loadout on the owning client.
- Player restoration does not depend on `loadOnStart`. It does require `RECONDO_PERSISTENCE_SETTINGS` to exist (the Persistence module must have initialized its settings) and the Player Persistence module to be placed.
- Saving is unaffected: `saveMission` checks the flag at save time, and the module saves on `HandleDisconnect`.
- Not established from the project files: whether a player who is already connected before the priority-3 module registers its handler (for example a host on a hosted server) is restored. Do not assume `loadPlayers` covers that case.

## Save behavior

Source: `fn_setSaveData.sqf`, `fn_queueSave.sqf`, `fn_saveMission.sqf`, `fn_deleteSave.sqf`, `fn_deleteCampaignKeys.sqf`, `fn_buildTOCExport.sqf`, `terminal/fn_resetAllPersistence.sqf`.

- `Recondo_fnc_setSaveData` writes to `missionProfileNamespace` in memory only. It never commits to disk.
- `Recondo_fnc_queueSave` schedules `saveMissionProfileNamespace` five seconds later (server only). If a queued save is already pending, further calls are ignored until it fires. It is a throttle, not a trailing debounce: later calls do not extend or reset the delay. At most one disk write happens per five-second window. Because the whole namespace is saved when the timer fires, anything set during the window is included.
- `Recondo_fnc_saveMission` saves system data (metadata, markers, player stats, and the Civilian POL, Player, Vehicle and Inventory persistence data where enabled) into `missionProfileNamespace` and then commits to disk immediately. The auto-save loop calls it.
- Both `queueSave` and `saveMission` call `Recondo_fnc_buildTOCExport` right before writing. It rebuilds the `TOC_EXPORT` key (a read-only snapshot of objective and intel state for the external TOC app) and refreshes the `SESSIONS` key. Modules don't write `TOC_EXPORT` themselves. To expose new state, keep it in the module's settings hashmap or a global and read it in `buildTOCExport`.
- Data written with `setSaveData` and no following `queueSave` or `saveMission` stays only in memory. A server crash before another save occurs loses it. Another save happens when `saveMission` runs (auto-save or manual), or when any other module's `queueSave` fires, because those commit the whole namespace.
- Call `queueSave` after `setSaveData` for state that must survive a crash. The intel reveal, completion and turn-in functions do this.

## Reset and delete

- Terminal "Reset All Persistence" (`fn_resetAllPersistence`) and `Recondo_fnc_deleteSave` both delete keys through `Recondo_fnc_deleteCampaignKeys`. It removes every `recondo_<campaignID>_` key, but skips keys belonging to a longer campaign ID that shares the prefix (for example `OP_1` vs `OP_1_B`).
- Both then set `RECONDO_PERSISTENCE_RESET_LOCK`. It exists only at runtime and is never saved. While it is set, `setSaveData` and `saveMission` write nothing, so the running (pre-reset) session can't re-create the deleted keys. A mission restart clears it.
- Terminal reset also sets the saved `RECONDO_<campaignID>_RESET_PENDING` flag. `buildTOCExport` skips while it is set, and the Persistence module clears it on the next start and shows the reroll notification.
- Do not write campaign data with a direct `missionProfileNamespace setVariable`. It bypasses the lock. Use `setSaveData`.

## Rules

1. **Only the module that publishes the persistence settings and campaign ID** (Persistence) uses priority **0**.
2. **Modules that SET global settings** should have priority **1-4**.
3. **Modules that CONSUME persistence data** need any priority above 0. Modules that consume other modules' registered data (settings, `*_INSTANCES`, intel registries) must be higher than those providers. Spawners and features use **5+**.
4. **Modules with NO dependencies** use **1** unless they are feature or UI modules (see "Choosing a Priority").
5. When checking for persistence data, verify `!isNil "RECONDO_PERSISTENCE_SETTINGS"` before calling `Recondo_fnc_getSaveData`.
6. Always document the chosen priority and reasoning in the module's header comment.
7. Use a unique persistence key per module instance (existing keys include a prefix, marker prefix or objective name, for example `FP_<prefix>`, `HVT_<prefix>_<name>_...`, `OBJDESTROY_..._ACTIVE`). `getSaveTag` prepends `RECONDO_<campaignID>_`.
8. Objective instance IDs are `<type>_<markerPrefix>_<objectiveName>` (with a `_2`, `_3` suffix on collision) so they stay the same across sessions. Intel target IDs are `<instanceId>_<marker>`. Never build an ID from load order (for example `count *_INSTANCES`). Old load-order intel IDs are rewritten at init by `Recondo_fnc_migrateIntelTargetIds`.
9. Objective modules set `_logic setVariable ["instanceId", _instanceId]` so synced consumers (Convoy System) can find them. Consumers in the same priority band must read it lazily, not during their own init.

## Verified Sources

- `addons/recondo_wars/CfgVehicles.hpp`: module classes, `function`, `functionPriority`, `isGlobal`.
- `addons/recondo_wars/config.cpp`: `CfgPatches` `units[]`.
- `addons/recondo_wars/functions/fn_preInit.sqf`: persistence globals' initial values.
- `addons/recondo_wars/functions/persistence/` (`fn_modulePersistence`, `fn_getSaveTag`, `fn_getSaveData`, `fn_setSaveData`, `fn_loadMission`, `fn_queueSave`, `fn_saveMission`, `fn_deleteSave`, `fn_deleteCampaignKeys`, `fn_buildTOCExport`).
- `addons/recondo_wars/functions/intel/fn_migrateIntelTargetIds.sqf`.
- `addons/recondo_wars/functions/convoy/` (`fn_moduleConvoySystem`, `fn_getActiveObjectives`).
- `addons/recondo_wars/functions/playerpersistence/` (`fn_modulePlayerPersistence`, `fn_loadPlayers`, `fn_savePlayers`).
- `addons/recondo_wars/CfgEventHandlers.hpp`: CBA preInit/postInit hookup.
- `addons/recondo_wars/functions/sensors/fn_moduleSensors.sqf`.
- Priority-10 modules: `fn_moduleSpectatorCam`, `fn_moduleNPCDialog`, `fn_moduleKitCarson`, `fn_kitCarsonProcess`, `fn_moduleSideMarkers`, `fn_moduleTerminal`, `fn_resetAllPersistence`.
- Guard-pattern examples: the module functions named above.
- Priority reasoning in module headers: for example `smarteraaa`, `intelitems`, `sidemarkers`, `kitcarson`, `hanoihannah`, `psychwarfare`, `vehiclepersistence`.
