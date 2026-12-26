-- CrossoverTweaks' shipped settings: the console variables the mod sets once the game is up, in this
-- order. Yours go in Mods/mods-settings.lua, beside mods.txt, under CrossoverTweaks = { ... }, as a
-- whole list that replaces this one; then restart the game or type `crossover_tweaks on` in the console.
-- To leave a variable alone, put -- in front of its line. Every value is a guess until tested (README.md).
-- Each line: the name and our value, then the UE4 4.25 default, the game's own value, and why ours.
-- (ms: milliseconds per frame. Low textures: the game's texture quality set to Low.)
return {
    { "HMQ.ActorActivatorUpdatesPerFrame", 64 },                  -- UE4: none, Housemarque's own. Game 128 (its code). Half the activator updates per frame. A cheat variable: the console will likely refuse it
    { "gc.TimeBetweenPurgingPendingKillObjects", 120 },           -- UE4 61.1 s, game 61.1. A garbage collection every 2 minutes, not every minute; the stutter fix uses 300 (5 minutes)
    { "r.Streaming.HiddenPrimitiveScale", 0.75 },                 -- UE4 0.5, game 0.5. Textures of things out of view drop a mip less often, so looking around streams less back in (more texture memory)
    { "r.Streaming.MaxNumTexturesToStreamPerFrame", 4 },          -- UE4 0 (no limit), game 0 (1 at Low textures). At most 4 textures copied to the GPU per frame, not all at once
    { "r.Streaming.AmortizeCPUToGPUCopy", 1 },                    -- UE4 0, game 0 (1 at Low textures). Turns the limit above on; without it that limit does nothing
    { "s.AsyncLoadingTimeLimit", 4 },                             -- UE4 5 ms, game 5. A little less loading work per frame; loads take a little longer
    { "s.PriorityAsyncLoadingExtraTime", 10 },                    -- UE4 15 ms, game 15. A high-priority load adds 10 ms a frame, not 15
    { "s.LevelStreamingActorsUpdateTimeLimit", 2.5 },             -- UE4 5 ms, game 2.5 (its DefaultEngine.ini). Kept: the studio already halved it, and less would slow rooms appearing
    { "s.PriorityLevelStreamingActorsUpdateExtraTime", 1 },       -- UE4 5 ms, game 1 (its DefaultEngine.ini). Kept: the studio's own cut
    { "s.LevelStreamingComponentsRegistrationGranularity", 5 },   -- UE4 10, game 10. Half as many components between two time checks, so a step overruns the time limit by less
    { "s.LevelStreamingComponentsUnregistrationGranularity", 3 }, -- UE4 5, game 5. The same when a room unloads
    { "s.UnregisterComponentsTimeLimit", 1 },                     -- UE4 1 ms, game 1. Kept: 0 would turn time-slicing off and unload a room in one frame
}
