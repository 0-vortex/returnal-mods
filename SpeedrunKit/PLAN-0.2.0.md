# SpeedrunKit 0.2.0: fixed layouts, implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The `glitched` and `glitchless` rules sets fix the layout of biomes 1 to 6 through the game's own forced seed, with one editable seed per biome. Every other story state gets a fixed default.

**Architecture:**
- A Python script turns the editor's decoded layout catalog into a compact Lua table: per biome, the flag order and every folder's seeds and default.
- A pure Lua module checks seed sets against that table and picks a folder's seed.
- `main.lua` hooks `OnBiomeChanged` and the layout generator's construction. It rebuilds the story-state folder from the live profile, sets `HMQ.LevelGenFlagFallback 0` and `HMQ.LevelGenCacheForcedSeed`, and resets both after the load.

**Tech Stack:** UE4SS 4.0.0 Lua (Lua 5.4) and Python 3 with its standard library only.

**Spec:** [`DESIGN-0.2.0.md`](DESIGN-0.2.0.md); its facts are in [`RESEARCH.md`](RESEARCH.md), "Predictable layouts for biomes 1 to 6".

## Global Constraints

- UE4SS 4.0.0 Lua, as in 0.1.0. Only reflected functions and properties, with the names the design gives.
- No Lua runtime on this machine, and no third-party executable or package may be downloaded or run.
  - Lua tests run in game, through `srk_selftest`.
  - Locally, every Lua file must pass `awk -f ../.claude/tmp/2026-12-22-speedrunkit/review/structure.awk FILE` with no output, and every `local function` must be defined above its first use.
- Python: `python3 -I`, standard library only. Tests run with `python3 -I -m unittest`.
- Commit only files under `SpeedrunKit/`, with no attribution lines. Scratch files go in `.claude/tmp/2026-12-23-speedrunkit-seeds/`.
- The game and save folders:
  - Before writing anything there, tell the user exactly what, and wait for their go-ahead.
  - Never write there while the game runs. Back up first, and check that no other session has a test set up there.
- Call something working only once the user has confirmed it in game.
- The mod never touches the two console variables while the active rules set has no `seeds`. It never forces a seed in a daily challenge or the Tower, and it writes nothing to disk.
- The input catalog is `/Users/vortex/WebstormProjectsPersonal/returnal-save-editor/.claude/tmp/2026-12-21-layouts/catalog-shipped.tsv`. The flag orders are `levelgen-structs.json`, next to it, under `structs` → `<Biome>LevelGenInfo` → `props`, in order.
- Biomes, by run order. Each is the in-game name, generator (catalog and status name), class, `EBiome` and internal name:
  - Overgrown Ruins, `AlienForest`, `BP_AngenLevelGen_AlienForest_C`, 1, `AlienForest`;
  - Crimson Wastes, `CrimsonDesert_TE`, `BP_AngenLevelGen_CrimsonDesert_TE_C`, 4, `CrimsonDesert`;
  - Derelict Citadel, `Citadel`, `BP_AngenLevelGen_Citadel_C`, 3, `Citadel`;
  - Echoing Ruins, `Swamp`, `BP_AngenLevelGen_Swamp_C`, 2, `Swamp`;
  - Fractured Wastes, `IceComplex`, `BP_AngenLevelGen_IceComplex_C`, 7, `IceComplex`;
  - Abyssal Scar, `UnderwaterRuins`, `BP_AngenLevelGen_UnderwaterRuins_C`, 5, `UnderwaterRuins`.
- The shipped seeds, in both `glitched` and `glitchless`: Overgrown Ruins `1011824799`, Crimson Wastes `2513707001`, Derelict Citadel `1890367152`, Echoing Ruins `11503626`, Fractured Wastes `1108192972`, Abyssal Scar `116114111`, and `others = "default"`.

## Review Focus

1. **The class default object.** UE4SS also reports the construction of the generator classes' default objects (`Default__…`), at start-up and when a class loads. The mod must ignore them, and change no variable before a biome loads. Pinned in Task 4, step 3, and checked in Task 5, step 4.
2. **A resumed cycle.** It keeps its saved layout whatever seed is forced (RE-004). The mod must log "different from the forced seed" and reset both variables, with no hang. Pinned in Task 5, step 4 (T7).
3. **A status without a variant, or an error.** Derelict Citadel's status is `Citadel_C/0/<seed>`, and a failed load gives `Error-…`. Both must parse, the first as a layout and the second as an error. Pinned in Task 2's tests.
4. **No player controller, or a failed console command, at the generator's construction.** The forced seed must stay 0 (random), with a log line, and a seed is never set while the fallback is on. Pinned in Task 4, step 3 (the order and the read-back), and checked in Task 5.
5. **A seed from another biome, a typo, or a non-integer in a seed set.** A warning names it and it is ignored, so it can never be forced into a folder it isn't in. Pinned in Task 2's tests.

---

### Task 1: The layout table and its generator

**Files:**
- Create: `SpeedrunKit/tools/make-layouts.py`
- Create: `SpeedrunKit/tools/test_make_layouts.py`
- Create (generated): `SpeedrunKit/Scripts/srk_layouts.lua`

**Interfaces:**
- Produces `Scripts/srk_layouts.lua`, which returns:

  ```lua
  { source = { catalog = "<sha256>", structs = "<sha256>", made = "YYYY-MM-DD", layouts = 295659, folders = 99 },
    generators = { AlienForest = { order = { "FirstPlay", ... }, folders = {
        ["000000000000"] = { default = 1011824799, count = 150, seeds = "<8 lowercase hex digits per seed, ascending>" }, ... } }, ... } }
  ```

- Produces, in `make-layouts.py`:
  - `load_catalog(path) -> dict[generator, dict[folder, list[row dict]]]`, the six generators only, `Challenge` folders skipped;
  - `pick_default(rows) -> int`;
  - `hex_seeds(seeds) -> str`;
  - `write_lua(catalog, orders, source) -> str`, deterministic: sorted keys, no timestamps besides `made`;
  - the CLI `python3 -I tools/make-layouts.py --catalog PATH --structs PATH --out Scripts/srk_layouts.lua`, which also prints each generator's all-zero folder and its default.

- [ ] **Step 1: Write the failing tests** in `tools/test_make_layouts.py`.

  ```python
  def test_default_is_the_shortest_route(self):
      rows = [r(seed=5, route_m="3000"), r(seed=9, route_m="2000"), r(seed=7, route_m="2000")]
      self.assertEqual(mk.pick_default(rows), 7)
  def test_default_without_routes_is_most_max_hp_then_health(self):
      rows = [r(seed=3, max_hp="11", health="30"), r(seed=8, max_hp="11", health="37"), r(seed=1, max_hp="10", health="50")]
      self.assertEqual(mk.pick_default(rows), 8)
  def test_hex_is_sorted_and_fixed_width(self):
      self.assertEqual(mk.hex_seeds([4294949507, 1, 255]), "00000001000000ffffffba83")
  def test_challenge_folder_is_skipped(self):  # a fixture TSV with a Challenge folder and a 0 folder
      self.assertEqual(sorted(mk.load_catalog(FIXTURE)["Citadel"]), ["0"])
  def test_output_is_deterministic(self):
      self.assertEqual(mk.write_lua(CAT, ORDERS, SRC), mk.write_lua(CAT, ORDERS, SRC))

  @unittest.skipUnless(os.path.exists(CATALOG), "the editor's catalog is not on this machine")
  class RealCatalog(unittest.TestCase):
      def test_counts(self):  # layouts per generator, and 99 folders in all
          self.assertEqual(counts, {"AlienForest": 88959, "CrimsonDesert_TE": 39400, "Citadel": 32200,
                                    "Swamp": 67500, "IceComplex": 38600, "UnderwaterRuins": 29000})
      def test_first_visit_defaults(self):  # the all-zero folder of each generator
          self.assertEqual(defaults, {"AlienForest": 1011824799, "CrimsonDesert_TE": 2513707001, "Citadel": 1890367152,
                                      "Swamp": 11503626, "IceComplex": 1108192972, "UnderwaterRuins": 116114111})
      def test_every_default_is_in_its_folder(self): ...
      def test_alienforest_order(self):
          self.assertEqual(orders["AlienForest"], ["FirstPlay", "BladeIntro", "ActComplete02", "ChaserIntro",
              "FirstTimeSecondPlay", "AltFireIntroduced", "SeenMaterializer", "MistIntroduced", "ParasiteIntro",
              "MistGatePassed", "CitadelGateVO", "HouseKeyFound"])
  ```

  `r(...)` builds a catalog row, with the other columns empty. The fixture TSV has the catalog's header line and four rows.

- [ ] **Step 2: Run and see them fail.** Run `cd SpeedrunKit && python3 -I -m unittest tools/test_make_layouts.py -v`. Expected: errors, since `make-layouts.py` doesn't exist yet. The test file loads it with `importlib`, because of the dash in its name.

- [ ] **Step 3: Implement `tools/make-layouts.py`.** The default rule:
  - Among the rows with a numeric `route_m`, take the smallest `route_m`.
  - If no row in the folder has one, take the largest `max_hp`, then the largest `health`.
  - Ties go to the lowest seed.

  The flag order comes from `levelgen-structs.json`: for generator `CrimsonDesert_TE` read `CrimsonDesertLevelGenInfo`, and for the others `<generator>LevelGenInfo`. Check that every folder name's length equals its generator's flag count, and stop with an error if one doesn't.

- [ ] **Step 4: Run the tests and see them pass.** Same command. Expected: `OK`, with the `RealCatalog` tests run, not skipped.

- [ ] **Step 5: Generate the table.** Run `python3 -I tools/make-layouts.py --catalog <catalog> --structs <structs> --out Scripts/srk_layouts.lua`.
  - Expected output: the six first-visit defaults above.
  - `Scripts/srk_layouts.lua` is under 3,000,000 bytes, and `awk -f …/structure.awk Scripts/srk_layouts.lua` prints nothing.

- [ ] **Step 6: Commit.**

  ```bash
  git add SpeedrunKit/tools SpeedrunKit/Scripts/srk_layouts.lua
  git commit -m "feat(SpeedrunKit): the layout table for fixed layouts, made from the shipped layout catalog"
  ```

### Task 2: The pure seeds module

**Files:**
- Create: `SpeedrunKit/Scripts/srk_seeds.lua`
- Modify: `SpeedrunKit/Scripts/srk_tests.lua`, with a new block and a new signature.

**Interfaces:**
- Consumes the table format of Task 1.
- Produces `srk_seeds.lua`, which returns `Seeds`, with no UE4SS call:
  - `Seeds.BIOMES`: the six records in run order, as in Global Constraints: `{ name, generator, class, ebiome, internal }`.
  - `Seeds.FindBiome(Name) -> record | nil`. It matches the in-game name, the internal name or the generator, ignoring case, spaces, `_` and `-`.
  - `Seeds.BiomeOfClass(ClassName) -> record | nil`, an exact class name.
  - `Seeds.BiomeOfId(Id) -> record | nil`, by `EBiome` number.
  - `Seeds.Folder(Order, Flags) -> string`. `Order` is a list of names, and `Flags` is `{ [name] = true }`.
  - `Seeds.Contains(Hex, Seed) -> boolean`, a binary search over 8-character groups.
  - `Seeds.FoldersOf(Layouts, Generator, Seed) -> { folder, ... }`, sorted.
  - `Seeds.Normalize(Raw, Layouts) -> Norm | nil, Warnings`.
    - `Norm` is `{ set = { [generator] = { [folder] = seed } }, others = "default" | "random" }`.
    - A `Raw` of `nil` gives `nil, {}`.
  - `Seeds.Pick(Norm, Layouts, Generator, Folder) -> seed | nil, source`. The source is `"set"`, `"default"`, `"random"`, `"unknown folder"` or `"off"`.
  - `Seeds.ParseStatus(Text) -> { generator, folder, variant, seed } | { error = Text } | nil`.
    - The generator is the first segment without its trailing `_C`. Any text before it up to the last `:` or space is dropped.
    - The variant is `""` when there are only three segments.
- `srk_tests.lua` returns `function(Core, Print, Sets, Seeds, Layouts)`. The new `seeds` block runs when `Seeds` is given.

- [ ] **Step 1: Write the failing checks** in a `seeds` block of `srk_tests.lua`, with this fake table:

  ```lua
  local L = { generators = {
      AlienForest = { order = { "FirstPlay", "BladeIntro" }, folders = {
          ["00"] = { default = 20, count = 3, seeds = "0000000a" .. "00000014" .. "0000001e" },
          ["10"] = { default = 40, count = 1, seeds = "00000028" } } },
      Citadel = { order = { "CitadelFirstplay" }, folders = { ["0"] = { default = 7, count = 1, seeds = "00000007" } } } } }
  Check("folder", Seeds.Folder({ "FirstPlay", "BladeIntro" }, { BladeIntro = true, Other = true }) == "01")
  Check("contains", Seeds.Contains(L.generators.AlienForest.folders["00"].seeds, 30) and not Seeds.Contains("0000000a00000014", 15) and not Seeds.Contains("", 1))
  Check("folders of", table.concat(Seeds.FoldersOf(L, "AlienForest", 40), ",") == "10" and #Seeds.FoldersOf(L, "AlienForest", 99) == 0)
  Check("biome names", Seeds.FindBiome("overgrown ruins").generator == "AlienForest" and Seeds.FindBiome("CrimsonDesert").generator == "CrimsonDesert_TE" and Seeds.FindBiome("nope") == nil)
  Check("biome of class and id", Seeds.BiomeOfClass("BP_AngenLevelGen_CrimsonDesert_TE_C").name == "Crimson Wastes" and Seeds.BiomeOfClass("BP_AngenLevelGen_Nightmare_C") == nil and Seeds.BiomeOfId(7).name == "Fractured Wastes")
  -- Normalize: a seed per biome, lists, others
  local N, W = Seeds.Normalize({ ["Overgrown Ruins"] = { 30, 40 }, others = "default" }, L)
  Check("normalize list", N.set.AlienForest["00"] == 30 and N.set.AlienForest["10"] == 40 and N.others == "default" and #W == 0)
  -- warnings, each ignored: unknown seed, another biome's seed, two seeds of one folder (first wins), unknown key, bad others, non-integers
  N, W = Seeds.Normalize({ ["Overgrown Ruins"] = { 10, 30, 99, 7, 1.5, -3, 4294967296 }, Overgrwn = 1, others = "sometimes" }, L)
  Check("normalize warnings", N.set.AlienForest["00"] == 10 and N.others == "default" and #W == 8)
  Check("normalize nil", Seeds.Normalize(nil, L) == nil)
  -- Pick
  N = Seeds.Normalize({ ["Overgrown Ruins"] = 30 }, L)
  local S, Src = Seeds.Pick(N, L, "AlienForest", "00"); Check("pick set", S == 30 and Src == "set")
  S, Src = Seeds.Pick(N, L, "AlienForest", "10"); Check("pick default", S == 40 and Src == "default")
  S, Src = Seeds.Pick(Seeds.Normalize({ others = "random" }, L), L, "AlienForest", "10"); Check("pick random", S == nil and Src == "random")
  S, Src = Seeds.Pick(N, L, "AlienForest", "11"); Check("pick unknown folder", S == nil and Src == "unknown folder")
  S, Src = Seeds.Pick(nil, L, "AlienForest", "00"); Check("pick off", S == nil and Src == "off")
  -- ParseStatus: the six layouts seen in game (F2, F3), an error, and nothing
  local P = Seeds.ParseStatus("CrimsonDesert_TE_C/000/xx0/2513707001")
  Check("status 4 parts", P.generator == "CrimsonDesert_TE" and P.folder == "000" and P.variant == "xx0" and P.seed == 2513707001)
  P = Seeds.ParseStatus("Citadel_C/0/1139245447")
  Check("status 3 parts", P.generator == "Citadel" and P.folder == "0" and P.variant == "" and P.seed == 1139245447)
  Check("status error", Seeds.ParseStatus("Error-F:no file").error == "Error-F:no file")
  Check("status none", Seeds.ParseStatus("") == nil and Seeds.ParseStatus(nil) == nil)
  ```

  Add the other four F3 strings to the 4-part check: `Swamp_C/0/x01/1848330459`, `IceComplex_C/0/00/1499394565`, `UnderwaterRuins_C/00/x/118583376` and `AlienForest_C/000000000000/x2x/1011824799`.

- [ ] **Step 2: Static check.** Run `structure.awk` on `srk_tests.lua`. Expected: no output. The checks can't run before Task 5's game session; `srk_seeds.lua` doesn't exist yet.

- [ ] **Step 3: Implement `Scripts/srk_seeds.lua`.** A seed is valid when `math.type(V) == "integer"` and `1 <= V <= 4294967295`. 0 means "no forced seed" to the game.

- [ ] **Step 4: Static check.** Run `structure.awk` on both files. Expected: no output. Then read `srk_seeds.lua` from top to bottom: every `local function` must be defined above its first use.

- [ ] **Step 5: Commit.**

  ```bash
  git add SpeedrunKit/Scripts/srk_seeds.lua SpeedrunKit/Scripts/srk_tests.lua
  git commit -m "feat(SpeedrunKit): srk_seeds checks seed sets and picks a story state's seed"
  ```

### Task 3: The rules sets carry seeds, and the self-test checks them in game

**Files:**
- Modify: `SpeedrunKit/Scripts/srk_core.lua`: line 10 (`VERSION`), and line 390 (`SETTINGS`).
- Modify: `SpeedrunKit/rules/glitched.lua`, `SpeedrunKit/rules/glitchless.lua`, `SpeedrunKit/rules/template.lua` and `SpeedrunKit/settings.lua` (its comment only).
- Modify: `SpeedrunKit/Scripts/main.lua`: `SelfTest` (line 763).
- Modify: `SpeedrunKit/Scripts/srk_tests.lua`: the `Sets` block.

**Interfaces:**
- Consumes `Seeds.Normalize` and `Seeds.Pick` from Task 2, and the table from Task 1.
- Produces:
  - `Core.VERSION = "0.2.0"`;
  - a rules set's raw `seeds` table in `Core.Normalize(Rules).seeds`;
  - `SelfTest` calling `Run(Core, Print, Sets, Seeds, Layouts)`, where `Sets` is `default`, `glitched`, `glitchless` and `template`, loaded with `LoadTable("rules/<name>.lua")`.

- [ ] **Step 1: Write the failing checks.**
  - Outside the `Sets` block: `Core.Normalize({ seeds = {} })` gives no "unknown setting" warning, and `Norm.seeds` is that table.
  - In the `Sets` block, when `Seeds` and `Layouts` are given, for `glitched` and `glitchless`:
    - `Seeds.Normalize(Set.seeds, Layouts)` gives 0 warnings;
    - for each of the six biomes, `Seeds.Pick` on its all-zero folder gives the shipped seed with source `"set"`;
    - `default.seeds == nil` and `template.seeds == nil`, since the template's block is commented out.

- [ ] **Step 2: Static check** of `srk_tests.lua`. Expected: no output.

- [ ] **Step 3: Implement.**
  - Add `"seeds"` to `SETTINGS`, and bump `VERSION`.
  - Add the `seeds` table, with the shipped seeds of Global Constraints, to `glitched.lua` and `glitchless.lua`, keyed by in-game name.
  - Add a commented `seeds` section to `template.lua`. It explains a seed or a list of seeds per biome, `others = "default" | "random"`, that `default` fixes nothing, and that seeds are listed in the editor's Layout section.
  - Update `settings.lua`'s comment: a set also fixes layouts.
  - `SelfTest` loads the four sets, `Load("srk_seeds")`, and `pcall(Load, "srk_layouts")`, and passes all of them.
  - Update the header comment of `srk_tests.lua`, whose example command passes the sets, so that it also passes `srk_seeds` and `srk_layouts`.

- [ ] **Step 4: Static check** of the five Lua files. Expected: no output.

- [ ] **Step 5: Commit.**

  ```bash
  git add SpeedrunKit/Scripts/srk_core.lua SpeedrunKit/Scripts/srk_tests.lua SpeedrunKit/Scripts/main.lua SpeedrunKit/rules SpeedrunKit/settings.lua
  git commit -m "feat(SpeedrunKit): glitched and glitchless fix layouts; the self-test checks the shipped sets in game"
  ```

### Task 4: The layout hooks in `main.lua`, and the README

**Files:**
- Modify: `SpeedrunKit/Scripts/main.lua`: new constants after line 37, a new "Layouts" section after `ChallengeActive`, `Prepare`, `Status`, the hook registration (lines 645–678), and start-up (lines 871–885).
- Modify: `SpeedrunKit/README.md`, with a new section "Fixed layouts".

**Interfaces:**
- Consumes `Seeds` (Task 2), the table (Task 1), `State.rules.seeds` (Task 3), and the existing `InChallenge`, `ChallengeActive`, `ChallengeStarted`, `TOWER_BIOMES`, `Out` and `Load`.
- Produces the console output that Task 5 checks:
  - a log line per biome load: `layout <biome name>: <folder>/<variant>/<seed> (<forced|default|random|different from the forced seed <seed>|error: …>)`. The variant and its slash are left out when it is empty, as in Derelict Citadel;
  - `srk_status` lines starting `layouts:`.

- [ ] **Step 1: Constants and state.** Add these constants:

  ```lua
  BIOME_CHANGED = "/Script/Returnal.TouristGameState:OnBiomeChanged"
  GENERATOR_CLASS = "/Script/Returnal.LevelGenBaseActor"
  LEVELGEN_CACHE = "/Script/Returnal.Default__LevelGenCache"
  KISMET_CDO = "/Script/Engine.Default__KismetSystemLibrary"
  FORCED_SEED = "HMQ.LevelGenCacheForcedSeed"
  FALLBACK = "HMQ.LevelGenFlagFallback"
  ```

  Add `Layout = { norm = nil, warnings = {}, touched = false, inFlight = nil, last = "none yet", counts = { forced = 0, default = 0, random = 0, left = 0, problems = 0 } }`.
  - `touched` turns true at the first variable the mod sets.
  - Nothing ever resets a variable while `touched` is false.

  Add `SetLayoutVar(Name, Value) -> boolean`:
  - it runs `Kismet:ExecuteConsoleCommand(Controller, "<Name> <Value>", Controller)`, with the controller from `UEHelpers.GetPlayerController()` and Kismet from `KISMET_CDO`;
  - it returns false, setting nothing, when either is missing;
  - it sets `touched` on success.

  Define `SetLayoutVar` and `ResetLayoutVars` (step 4) above `PrepareSeeds` and the hooks.

- [ ] **Step 2: `PrepareSeeds(Ar)`, called at the end of `Prepare`.**
  - When the mod is off, or the set has no `seeds`: `Layout.norm = nil`, then `ResetLayoutVars("…")`.
  - Otherwise: load the table once (`pcall(Load, "srk_layouts")`; on failure log it and keep `norm = nil`), then `Seeds.Normalize`, and print the warning count and the first five warnings, like `EnsurePlan`.

- [ ] **Step 3: The hooks.**
  - **`OnBiomeChanged(Id)`**, a pre-hook on `BIOME_CHANGED`, registered with the roll hook and retried in the same way. When `Layout.norm` is set, the id isn't 0, and either `Seeds.BiomeOfId(Id)` is nil or a challenge, a started challenge or the Tower applies: set `FORCED_SEED 0`.
  - **`OnGenerator(Object)`**, through `NotifyOnNewObject(GENERATOR_CLASS, …)`, registered once at start-up.
    - Return at once when the object's full name contains `Default__`, or `Layout.norm` is nil.
    - The biome is `Seeds.BiomeOfClass(<the object's class name>)`. With none, or in a challenge or the Tower, set `FORCED_SEED 0`, count `left`, log it, and stop.
    - Flags: `StaticFindObject(STATICS_CDO):GetSaveGame(Object).GameState.GameplayFlags`, as a set of strings (`ForEach`, `:get():ToString()`). The folder is `Seeds.Folder(order, flags)`, and the pick is `Seeds.Pick`.
    - **With a seed:** set `FALLBACK 0`, then read it back with `Kismet:GetConsoleVariableIntValue(FALLBACK)`.
      - If it isn't 0, set `FALLBACK 1` and `FORCED_SEED 0`, count `problems`, and log "random: the fallback could not be turned off".
      - Otherwise set `FORCED_SEED <seed>`.
    - **Without a seed:** set `FORCED_SEED 0`.
    - Each variable is set with `SetLayoutVar`. If the first call returns false, set nothing more, count `problems`, and log "random: no player controller".
    - Then record `Layout.inFlight = { biome, folder, seed, source, before = <the status now> }` and start the watch.
- [ ] **Step 4: `WatchLayoutLoad(Tries)`.**
  - Every 500 ms, through `ExecuteWithDelay(500, function() ExecuteInGameThread(…) end)` as in `RestoreSoon`, up to 120 times, read `LEVELGEN_CACHE:GetLastLoadStatus()` (`:ToString()` when it isn't a string).
  - When it differs from `before`: parse it, write the log line, set `Layout.last`, count the source, then `ResetLayoutVars("after the load")`.
  - After 120 tries: log "no new layout status after 60 s", then reset.
  - `ResetLayoutVars(Why)` sets `FORCED_SEED 0` and `FALLBACK 1`, only when `touched`.
- [ ] **Step 5: `srk_status`.** After the switches, print:
  - `layouts: fixed by the set "<name>" (others: default|random)`, or `layouts: the game's own (this rules set has no seeds)`;
  - per biome: its name, its folder for the live flags, and the pick with its source;
  - `last: …`, the counts, and the seed warnings.
- [ ] **Step 6: README.** A "Fixed layouts" section after the rules sets:
  - `glitched` and `glitchless` fix biomes 1 to 6, and `default` doesn't;
  - the six seeds, and how to change one or list several;
  - `others`;
  - what stays random: room dressing, enemies and loot (RE-082);
  - the log line and `srk_status`;
  - don't also put a forced seed in `Engine.ini`, and the first runs go on a backed-up profile.
- [ ] **Step 7: Static check** of every Lua file, and the declaration order in `main.lua`. Expected: no output, and no function used above its definition.
- [ ] **Step 8: Commit.**

  ```bash
  git add SpeedrunKit/Scripts/main.lua SpeedrunKit/README.md
  git commit -m "feat(SpeedrunKit): fixed layouts: the forced seed per biome, with the fallback off and a check after each load"
  ```

### Task 5: Install, test in game with the user, and release

**Files:**
- Modify: `SpeedrunKit/RESEARCH.md` ("Tested in game") and `SpeedrunKit/DESIGN-0.2.0.md` ("To settle in the first test"), with the results.
- Scratch: `.claude/tmp/2026-12-23-speedrunkit-seeds/`, for the backups list, the log copies and the zip.

- [ ] **Step 1: Ask for the go-ahead** with the exact list:
  1. back up the installed `Mods/SpeedrunKit` and `Saved_SRKTest`;
  2. copy `SpeedrunKit/` over the installed copy, without `tools/`, `RESEARCH.md`, `DESIGN-0.2.0.md` or `PLAN-0.2.0.md`, with `settings.lua` set to `rules = "glitchless"`;
  3. put a fresh copy of the baseline profile in `Saved_SRKTest/SaveGames`.

  The game must be closed, Steam offline, and the launch option `-saveddirsuffix=SRKTest` set by the user. Do nothing until the user says go.
- [ ] **Step 2: Copy, then check the copy** with `diff -r`. Expected: only the left-out files differ.
- [ ] **Step 3: The user runs `srk_selftest` at the title.** Expected: 0 failed, and the count includes the `seeds` and `Sets` blocks. 0.1.0's weapon checks of the shipped sets run in game for the first time here, so check any FAIL against the shipped files before calling it a 0.2.0 bug (review).
- [ ] **Step 4: The user plays T1 to T7. Read `UE4SS.log` after each run.**
  - **Start-up:** no `layout` line, and no variable set, before the first biome loads (Review Focus 1).
  - **T1:** New Game, and Overgrown Ruins gives `layout Overgrown Ruins: 000000000000/x2x/1011824799 (forced)`.
  - **T2:** through the door, and Crimson Wastes gives `000/xx0/2513707001 (forced)`.
  - **T3:** a death; the new Overgrown Ruins line shows another folder and `(default)`.
  - **T4:** `-BootBiome=Citadel`, `Swamp`, `IceComplex` and `UnderwaterRuins`, one launch each. Each gives its shipped seed, `(forced)`, and Citadel's line has no variant.
  - **T5:** `srk_use default`, and the next load gives `(random)` with no variable touched. Then `srk_use glitched`: the next load is forced.
  - **T6:** compare `GameplayFlags` in the profile before and after with the editor: no flag removed. After quitting, the user `Engine.ini` has no `HMQ.` line.
  - **T7:** quit with Suspend Cycle, then relaunch. The resume line says "different from the forced seed", and the game plays on (Review Focus 2).
  - **T8:** the same layout twice in a row. Die in Overgrown Ruins once its story flags have stopped changing, or start two runs from a full-unlock save. The second line says `(…, the same layout as the last load)` (review, finding 1).
- [ ] **Step 5: Record the results** in `RESEARCH.md` and `DESIGN-0.2.0.md`, marking what the user confirmed `confirmed in game`. Commit.
- [ ] **Step 6: The release zip**, after the user's OK:

  ```bash
  git archive --format=zip -o ../.claude/tmp/2026-12-23-speedrunkit-seeds/SpeedrunKit-0.2.0.zip HEAD SpeedrunKit ':!SpeedrunKit/RESEARCH.md' ':!SpeedrunKit/DESIGN-0.2.0.md' ':!SpeedrunKit/PLAN-0.2.0.md' ':!SpeedrunKit/tools'
  ```

  Ship it with `settings.lua` at `rules = "default"`.
