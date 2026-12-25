-- MegaDebug's commands that end or drain enemies, in a simulated game (compose.yaml: docker compose run
-- --rm md-tests). The real MegaDebug/Scripts/main.lua runs on tools/lua/fake/ue4ss.lua's stand-in for
-- UE4SS, with a biome, an enemy manager and enemies made here: ordinary ones, and ones of classes derived
-- from BP_BossBase as the game's files have them (RE-P039: a boss's own death handler unlocks its trophy
-- and writes the profile's Stats whoever killed it). It checks that md_killall and md_onehit never end or
-- drain an enemy of a boss class, whatever the game's IsBoss answers and when the class can't be read;
-- that they still end and drain the other enemies; that md_killall names the bosses it left alone; and
-- that it is refused in a boss fight and in the Tower. What the game does with the calls is seen only in
-- game. Exits 1 if any check fails.

package.path = "/repo/tools/lua/fake/?.lua;/repo/MegaDebug/Scripts/?.lua;" .. package.path
local Fake = require("ue4ss")

local Passed, Failed = 0, 0
local function Check(Name, Ok, Detail)
    if Ok then
        Passed = Passed + 1
    else
        Failed = Failed + 1
        Fake.print("FAIL " .. Name .. (Detail ~= nil and (": " .. tostring(Detail)) or ""))
    end
end

local BOSS_BASE = "/Game/Gameplay/Enemies/00_Shared/Bosses/BP_BossBase.BP_BossBase_C"

-- Classes, each with its parent: GetSuperStruct as UE4SS gives it, and the parent kept for IsA.
local function Parent(Class, Super)
    rawset(Class, "__super", Super)
    rawset(Class, "__methods", { GetSuperStruct = function() return Super end })
    return Class
end
local Object = Parent(Fake.Class("Object"), nil)
local Actor = Parent(Fake.Class("Actor"), Object)
local NativeEnemy = Parent(Fake.Class("EnemyBase"), Actor)
local EnemyBase = Parent(Fake.Class("BP_EnemyBase_C"), NativeEnemy)
local BossBase = Parent(Fake.Class("BP_BossBase_C"), EnemyBase)
local Chaser = Parent(Fake.Class("BP_ForestChaserSmall_C"), EnemyBase)
local Mycomorph = Parent(Fake.Class("BP_ForestSporeWizard_C"), EnemyBase)
local Turret = Parent(Fake.Class("BP_JudgeTurret_C"), BossBase)
local Nemesis = Parent(Fake.Class("BP_JudgeBoss_C"), BossBase)
local Algos = Parent(Fake.Class("BP_TTBoss_C"), BossBase)
local Classes = { Object, Actor, NativeEnemy, EnemyBase, BossBase, Chaser, Mycomorph, Turret, Nemesis, Algos }

-- The base class can be found by its object path, as StaticFindObject finds a loaded class.
local function BaseFindable(On) Fake.paths[BOSS_BASE] = On and BossBase or nil end
-- Without GetSuperStruct the class chain can't be walked.
local function ChainReadable(On)
    for _, C in ipairs(Classes) do
        local Super = rawget(C, "__super")
        rawset(C, "__methods", On and { GetSuperStruct = function() return Super end } or {})
    end
end

-- A health component: what md_killall and md_onehit call on it.
local Health = Fake.Class("HealthComponent", nil, {
    GetHealth = function(Self) return Self.health end,
    GetRawMaxHealth = function() return 100 end,
    Die = function(Self) Self.died = (Self.died or 0) + 1; Self.health = 0 end,
    Drain = function(Self, Amount) Self.drained = (Self.drained or 0) + Amount; Self.health = Self.health - Amount end,
    ChangeGodMode = function(Self, On) Self.bGodMode = On end,
})

-- An enemy of a class. IsBoss: "yes", "no" or "error", what the game's IsBoss gives; which boss classes
-- answer yes is not something MegaDebug relies on. Lacks: "noclass", GetClass raises an error, or
-- "noisa", the enemy has no IsA.
local function Enemy(Class, IsBoss, Lacks)
    local E = Class.Make(nil)
    local Methods = {
        IsBoss = function()
            if IsBoss == "error" then error("IsBoss failed") end
            return IsBoss == "yes"
        end,
        IsA = function(Self, Of)
            local K = Self:GetClass()
            while K do
                if K == Of then return true end
                K = rawget(K, "__super")
            end
            return false
        end,
    }
    if Lacks == "noclass" then Methods.GetClass = function() error("no class") end end
    if Lacks == "noisa" then Methods.IsA = nil end
    rawset(E, "__methods", Methods)
    E.HealthComponent = Health.Make(E)
    E.HealthComponent.health = 50
    return E
end

-- The world: a biome, the challenge manager, the enemy manager and its list, the game's damage type.
local World = { biome = 1, fight = false }
local BiomeManager = Fake.Class("BiomeManager", nil, { GetCurrentBiome = function() return World.biome end }).Make(nil)
Fake.paths["/Script/Returnal.Default__TouristHelperLibrary"] = Fake.Class("TouristHelperLibrary", nil, {
    GetBiomeManager = function() return BiomeManager end,
}).Make(nil, "Default__TouristHelperLibrary")
Fake.Class("SocialChallengeManager", nil, { IsChallengeModeActive = function() return false end }).Make(nil)
local Manager = Fake.Class("EnemyManager", nil, {
    IsBossFightInProgress = function() return World.fight end,
    GetEnemies = function(Self) return Self.Enemies end,
}).Make(nil, "EnemyManager_0")
Manager.Enemies = Fake.Array({})
Fake.paths["/Script/Returnal.Default__EnemyManager"] = Fake.Class("EnemyManagerStatics", nil, {
    Get = function() return Manager end,
}).Make(nil, "Default__EnemyManager")
Fake.paths["/Script/Returnal.TouristDamageType"] = Fake.Class("TouristDamageType")

local function Enemies(List)
    Manager.Enemies = Fake.Array(List)
    return List
end
local function Run(Text) return table.concat(Fake.Command(Text) or {}, "\n") end
local function Died(E) return E.HealthComponent.died or 0 end
local function Drained(E) return (E.HealthComponent.drained or 0) > 0 end

dofile("/repo/MegaDebug/Scripts/main.lua")
Check("main.lua registers md_killall", Fake.commands.md_killall ~= nil)
Check("main.lua registers md_onehit", Fake.commands.md_onehit ~= nil)

-- Every check available: a boss class whose IsBoss says no or fails (0.6.0 asked IsBoss alone, and a
-- failed call counted as no boss), and the ordinary enemies around them.
do
    BaseFindable(true)
    ChainReadable(true)
    local Small, Plain, Big, Fails, Judge = Enemy(Chaser, "no"), Enemy(Mycomorph, "error"), Enemy(Turret, "no"),
        Enemy(Algos, "error"), Enemy(Nemesis, "yes")
    Enemies({ Small, Plain, Big, Fails, Judge })
    local Out = Run("md_killall")
    Check("an ordinary enemy is ended", Died(Small) == 1, Out)
    Check("an ordinary enemy whose IsBoss fails is ended", Died(Plain) == 1, Out)
    Check("a boss class whose IsBoss says no is left alone", Died(Big) == 0, Out)
    Check("a boss class whose IsBoss fails is left alone", Died(Fails) == 0, Out)
    Check("a boss whose IsBoss says yes is left alone", Died(Judge) == 0, Out)
    Check("the output names the turret", Out:find("BP_JudgeTurret", 1, true) ~= nil, Out)
    Check("the output names the Tower's boss", Out:find("Algos", 1, true) ~= nil or Out:find("BP_TTBoss", 1, true) ~= nil, Out)
    Check("the output names Nemesis", Out:find("Nemesis", 1, true) ~= nil or Out:find("BP_JudgeBoss", 1, true) ~= nil, Out)
    Check("the output names no ordinary enemy", Out:find("BP_Forest", 1, true) == nil, Out)
end

-- Each check alone is enough. SomeBoss stands for a class derived from BP_BossBase that is not one of the
-- eight the game's files have, so only a class check can catch it.
local SomeBoss = Parent(Fake.Class("BP_SomeBoss_C"), BossBase)
Classes[#Classes + 1] = SomeBoss
do
    BaseFindable(true)
    ChainReadable(false)
    local Small, Other = Enemy(Chaser, "no"), Enemy(SomeBoss, "no")
    Enemies({ Small, Other })
    local Out = Run("md_killall")
    Check("IsA alone: the ordinary enemy is ended", Died(Small) == 1, Out)
    Check("IsA alone: the boss class is left alone", Died(Other) == 0, Out)

    ChainReadable(true)
    Small, Other = Enemy(Chaser, "no", "noisa"), Enemy(SomeBoss, "no", "noisa")
    Enemies({ Small, Other })
    Out = Run("md_killall")
    Check("the class chain alone: the ordinary enemy is ended", Died(Small) == 1, Out)
    Check("the class chain alone: the boss class is left alone", Died(Other) == 0, Out)

    -- The base class not loaded: no class derived from it is either, and the eight are known by name.
    BaseFindable(false)
    ChainReadable(false)
    local Judge = Enemy(Nemesis, "no", "noisa")
    Small, Other = Enemy(Chaser, "no", "noisa"), Enemy(SomeBoss, "yes", "noisa")
    Enemies({ Small, Judge, Other })
    Out = Run("md_killall")
    Check("the name alone: the ordinary enemy is ended", Died(Small) == 1, Out)
    Check("the name alone: Nemesis is left alone", Died(Judge) == 0, Out)
    Check("IsBoss alone: the boss is left alone", Died(Other) == 0, Out)
end

-- A check that can't be made never ends an enemy.
do
    BaseFindable(true)
    ChainReadable(true)
    local Unread = Enemy(Chaser, "no", "noclass")
    Enemies({ Unread })
    local Out = Run("md_killall")
    Check("an enemy whose class can't be read is left alone", Died(Unread) == 0, Out)

    ChainReadable(false)
    local Small = Enemy(Chaser, "no", "noisa")
    Enemies({ Small })
    Out = Run("md_killall")
    Check("the base class loaded but neither IsA nor the chain readable: the enemy is left alone", Died(Small) == 0, Out)
    ChainReadable(true)
end

-- md_onehit drains the ordinary enemies only.
do
    local Small, Big, Fails = Enemy(Chaser, "no"), Enemy(Turret, "no"), Enemy(Nemesis, "error")
    Enemies({ Small, Big, Fails })
    local Out = Run("md_onehit")
    Check("md_onehit drains an ordinary enemy", Drained(Small), Out)
    Check("md_onehit leaves a boss class whose IsBoss says no alone", not Drained(Big), Out)
    Check("md_onehit leaves a boss class whose IsBoss fails alone", not Drained(Fails), Out)
    Run("md_onehit")
end

-- Refused in a boss fight and in the Tower (biomes 13 and 14).
do
    local Small = Enemy(Chaser, "no")
    Enemies({ Small })
    World.fight = true
    local Out = Run("md_killall")
    Check("md_killall does nothing in a boss fight", Died(Small) == 0, Out)
    World.fight = false
    for _, Biome in ipairs({ 13, 14 }) do
        World.biome = Biome
        Out = Run("md_killall")
        Check("md_killall does nothing in the Tower, biome " .. Biome, Died(Small) == 0, Out)
    end
    World.biome = 1
    Out = Run("md_killall")
    Check("md_killall ends the enemy outside them", Died(Small) == 1, Out)
end

-- megadebug_info tries the boss check's two class checks on the player's own character, which is no boss,
-- so a launch shows whether this UE4SS answers them without a boss in reach.
do
    local Hero = Parent(Fake.Class("BP_PlayerCharacter_C"), Actor)
    Classes[#Classes + 1] = Hero
    Fake.PC.Pawn = Enemy(Hero, "no")
    BaseFindable(true)
    ChainReadable(true)
    local Out = Run("megadebug_info")
    Check("megadebug_info: IsA answers", Out:find("IsA works", 1, true) ~= nil, Out)
    Check("megadebug_info: the class chain is read", Out:find("class chain read", 1, true) ~= nil, Out)
    Check("megadebug_info: the character is no boss", Out:find("your character is no boss", 1, true) ~= nil, Out)

    Fake.PC.Pawn = Enemy(Hero, "no", "noisa")
    ChainReadable(false)
    Out = Run("megadebug_info")
    Check("megadebug_info: IsA missing is said", Out:find("IsA doesn't answer", 1, true) ~= nil, Out)
    Check("megadebug_info: the chain unreadable is said", Out:find("class chain not readable", 1, true) ~= nil, Out)
    ChainReadable(true)
    Fake.PC.Pawn = nil
end

Fake.print(string.format("md-tests: %d passed, %d failed", Passed, Failed))
os.exit(Failed == 0 and 0 or 1)
