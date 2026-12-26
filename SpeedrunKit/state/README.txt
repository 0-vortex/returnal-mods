SpeedrunKit writes its files here, and only here, so an update that replaces the rest of the folder
keeps them:

- timer.lua: the overlay's run timer: the start of the cycle, its biome splits, and the cycle time at the
  last save. It is written at a fresh cycle and at each split, so the overlay's run timer keeps counting
  across Suspend Cycle and a relaunch, once the resumed cycle's time fits it. Delete it when you restore a
  profile backup or play without SpeedrunKit: the timer then shows - until the next fresh cycle.
- ui.lua: the rules set "ui" that SpeedrunKit's page in the game's Settings menu writes (Settings,
  Gameplay, SPEEDRUNKIT). srk_use ui uses it, like a set in the rules folder.
- ui-backup.lua: the ui a template copied on the page replaced, when it had been changed (srk_use ui-backup).
- page.lua: the page's own choices, the rules set it chose last and the overlay settings changed on it.
  They apply at start-up over settings.lua and mods-settings.lua's SpeedrunKit section, unless that section
  was changed after them. Delete it to go back to those two alone.
