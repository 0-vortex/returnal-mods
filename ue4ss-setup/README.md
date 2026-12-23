# UE4SS settings for Returnal

Copy everything in this folder into `Returnal/Binaries/Win64/ue4ss/`, and replace the files when asked. It is the setup every mod in this repo was tested with: UE4SS 4.0.0 (`UE4SS_v4.0.0.zip`, not the `zDEV` build) and the Steam version of Returnal, under CrossOver on a Mac.

What is in it, and why:

| File | From | Why |
|---|---|---|
| `UE4SS-settings.ini` | UE4SS's own [Returnal config](https://github.com/UE4SS-RE/RE-UE4SS/tree/v4.0.0/assets/CustomGameConfigs/Returnal), with `HookLoadMap = 0`, `HookInitGameState = 0` and `HookAActorTick = 0` | Those three hooks land on the wrong functions in Returnal's engine and crash the game. |
| `UE4SS_Signatures/` (7 files) | the same Returnal config | UE4SS can't find these engine functions in Returnal by itself. |
| `UE4SS_Signatures/GameEngineTick.lua` | this repo | Missing from UE4SS's config. Without it UE4SS loops at start-up on "UGameEngine::Tick is a requirement". |

The UE4SS files are from [RE-UE4SS](https://github.com/UE4SS-RE/RE-UE4SS) v4.0.0, under the MIT license (`LICENSE-UE4SS.txt`).
