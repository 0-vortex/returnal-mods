SpeedrunKit keeps its run timer here, in timer.lua: the start of the cycle, its biome splits, and the
cycle time at the last save. It is written at a fresh cycle and at each split, so the overlay's run
timer keeps counting across Suspend Cycle and a relaunch, once the resumed cycle's time fits it. It is
the only file SpeedrunKit writes. Delete it when you restore a profile backup or play without
SpeedrunKit: the timer then shows - until the next fresh cycle.
