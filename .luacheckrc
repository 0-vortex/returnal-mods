-- luacheck's settings for the mods (compose.yaml: docker compose run --rm luacheck): Lua 5.4, as UE4SS
-- 4.0.0 runs it, with the globals UE4SS gives every mod.
std = "lua54"
max_line_length = false
color = false -- the output is read in logs and by tools as often as in a terminal
-- An unused argument of a callback is the callback's signature, and an empty branch is left on purpose.
ignore = { "212", "542" }
exclude_files = { ".claude/**", ".git/**", "SpeedrunKit/Scripts/srk_layouts.lua" } -- the layout table is generated data

-- UE4SS 4.0.0's Lua API (its docs, "Lua API": global functions and classes).
read_globals = {
    "RegisterHook", "UnregisterHook", "RegisterConsoleCommandHandler", "RegisterConsoleCommandGlobalHandler",
    "RegisterKeyBind", "RegisterKeyBindAsync", "IsKeyBindPressed", "IsKeyBindRegistered", "Key", "ModifierKey",
    "NotifyOnNewObject", "RegisterCustomEvent", "UnregisterCustomEvent",
    "RegisterLoadMapPreHook", "RegisterLoadMapPostHook", "RegisterInitGameStatePreHook", "RegisterInitGameStatePostHook",
    "RegisterBeginPlayPreHook", "RegisterBeginPlayPostHook", "RegisterProcessConsoleExecPreHook",
    "RegisterProcessConsoleExecPostHook", "RegisterCallFunctionByNameWithArgumentsPreHook",
    "RegisterCallFunctionByNameWithArgumentsPostHook", "RegisterULocalPlayerExecPreHook", "RegisterULocalPlayerExecPostHook",
    "ExecuteInGameThread", "ExecuteInGameThreadWithDelay", "ExecuteWithDelay", "ExecuteAsync", "LoopAsync",
    "LoopInGameThread", "LoopInGameThreadWithDelay", "RetriggerableExecuteInGameThreadWithDelay", "CancelDelayedAction",
    -- The frame-based delays and the rest of the delayed-action calls, from UE4SS 4.0.0's own Types.lua.
    "ExecuteInGameThreadAfterFrames", "LoopInGameThreadAfterFrames", "EngineTickAvailable", "ProcessEventAvailable",
    "MakeActionHandle", "ClearAllDelayedActions", "PauseDelayedAction", "UnpauseDelayedAction", "ResetDelayedActionTimer",
    "SetDelayedActionTimer", "IsValidDelayedActionHandle", "IsDelayedActionActive", "IsDelayedActionPaused",
    "GetDelayedActionRate", "GetDelayedActionTimeElapsed", "GetDelayedActionTimeRemaining",
    "StaticFindObject", "FindFirstOf", "FindAllOf", "FindObject", "FindObjects", "ForEachUObject", "LoadAsset",
    "StaticConstructObject", "CreateInvalidObject", "IterateGameDirectories", "LoadExport",
    "FText", "FName", "FString", "NAME_None", "FPackageName", "UnrealVersion", "Mod", "ModRef", "RegisterModRef",
    "EGameThreadMethod", "EFindName", "EObjectFlags", "EInternalObjectFlags", "PropertyTypes",
    "DumpAllObjects", "GenerateSDK", "GenerateLuaTypes", "GenerateUHTCompatibleHeaders", "DumpStaticMeshes",
    "DumpAllActors", "DumpUSMAP", "GetKismetSystemLibrary", "GetKismetMathLibrary", "GetWorld", "GetGameInstance",
}

-- The stand-in for UE4SS that tools/lua/srk-page-sim.lua runs SpeedrunKit on defines those globals itself,
-- and replaces type, print and os.clock.
files["tools/lua/fake/ue4ss.lua"] = { ignore = { "121", "122" } }
-- DMJKey's simulation (tools/lua/dmj-tests.lua) replaces UE4SS's game-thread timers, Key and loadfile with
-- its own, by engine ticks.
files["tools/lua/dmj-tests.lua"] = { ignore = { "121", "122" } }
-- WalkTo's tests (tools/lua/wt-tests.lua) replace the game-thread timer, LoadAsset, the object searches and
-- print with stricter ones.
files["tools/lua/wt-tests.lua"] = { ignore = { "121", "122" } }
