-- SpeedrunKit rules: which weapon traits and alt-fires can roll. Edit this file, save it, then type
-- srk_apply in the console (or restart the game). srk_status shows what is in effect.
--
-- How a weapon rolls (read in the game's code, RE-064 to RE-068):
--   * one alt-fire, and one trait per tier its weapon level reaches: tier 1 always, tier 2 from
--     weapon level 5, tier 3 from 15, tier 4 from 25;
--   * each tier draws from its own short list (below), weighted by each entry's chance, all 1 in
--     the shipped game. A chance of 0 means the entry never rolls.
--
-- For each weapon, a pool (altfire, tier1 ... tier4) can be:
--   left out                     the game's own chances
--   "Name"                       only that entry
--   { "A", "B" }                 only those, equally likely
--   { A = 1, B = 0.5 }           only those, with these chances (B half as likely as A)
-- and never = { "Name", ... } removes entries from whichever of the weapon's pools has them.
-- Names are the game's internal names, without regard to case or spaces; alt-fires with or without
-- "AltFire_". A name that is not in the pool leaves that pool as the game has it, with a warning.
--
-- THIS BASELINE IS A PLACEHOLDER: it keeps the first trait of each tier as the game's table lists
-- it, so that every weapon has at most four possible traits and none rolls by chance. It says nothing
-- about which traits are good. Replace the picks with your own.

return {
    -- The game's own switches. They apply to every weapon.
    -- true: no trait ever comes locked, whatever your profile has unlocked, so the picks below
    -- appear on a fresh save too.
    disable_locked_traits = true,
    -- Every trait and alt-fire gets this level, 1 to 3. -1: the game's rules (your profile's levels,
    -- capped by the weapon level). 1 is the only level every weapon level allows.
    trait_level = 1,
    -- true: a locked trait unlocks after one kill. Only matters with disable_locked_traits = false.
    one_kill_level_up = false,

    -- Alt-fires that never roll, on any weapon. The pool: Grenade, Lightning, HomingBarrage,
    -- HorizontalBlast; and, once their biome has been entered, BreakShot, BeamGun (Crimson Wastes),
    -- Sniper, VerticalBlast (Citadel), TentacleGun (Echoing Ruins), WaveGun (Abyssal Scar),
    -- LandMine (Fractured Wastes).
    disabled_altfires = {},

    weapons = {
        Pistol = {
            tier1 = "HomingRocket",          -- also: SnubNoseBarrel, Ricochet
            tier2 = "BurstedShots",          -- also: Piercing
            tier3 = "PowerShot",             -- also: Shrapnel
            tier4 = "DamageOverTime",        -- also: InstantReloadChance
            -- altfire = "Grenade",          -- one alt-fire, or a pool: { "Grenade", "Lightning" }
        },
        BionicShotgun = {
            tier1 = "HyperAccuracy",         -- also: SlugShot, SnubNoseBarrel
            tier2 = "RapidFire",             -- also: Flak
            tier3 = "PrecisionBonus",        -- also: Stagger
            tier4 = "Payload",               -- also: Piercing
        },
        GooGun = {
            tier1 = "BouncingProjectiles",   -- also: PoisonTrail, GooDuration
            tier2 = "ExplodingBullets",      -- also: Ammo
            tier3 = "Pestilence",            -- also: ShieldingGoo
            tier4 = "BulletPortal",          -- also: Miasma
        },
        KineticRifle = {
            tier1 = "Shield",                -- also: CriticalHit, Ricochet
            tier2 = "HighCaliber",           -- also: WindUp
            tier3 = "LifeLeech",             -- also: Payload
            tier4 = "HyperAccuracy",         -- also: CombatAptitude
        },
        PinPointer = {
            tier1 = "Piercing",              -- also: Retarget, Waves
            tier2 = "DamageOverTime",        -- also: Shrapnel
            tier3 = "BeamTurret",            -- also: SecondaryBullets
            tier4 = "Oscillator",            -- also: Turret
        },
        ShellCaster = {
            tier1 = "FireRate",              -- also: DoubleExplosion, BouncingProjectiles
            tier2 = "Shrapnel",              -- also: AttachingProjectile
            tier3 = "Ammo",                  -- also: GravityNegate
            tier4 = "AuxiliaryProjectiles",  -- also: SimmeringBomb
        },
        PylonLauncher = {
            tier1 = "HealthDrop",            -- also: MoneyDrop, BurstedShots
            tier2 = "DamageBonus",           -- also: FireRate
            tier3 = "Ammo",                  -- also: MeleeBonus
            tier4 = "MeleeSynergy",          -- also: Shield
        },
        RocketLauncher = {
            tier1 = "InstaObolites",         -- also: ExtraProficiency, CriticalHit
            tier2 = "Ammo",                  -- also: Shrapnel
            tier3 = "SlugShot",              -- also: FullAuto
            tier4 = "Payload",               -- also: EmpoweredSalvo
        },
        DiscLauncher = {
            tier1 = "AdrenalineBonus",       -- also: Payload, AltFireBonus
            tier2 = "BurstedShots",          -- also: Ammo
            tier3 = "Shrapnel",              -- also: Retarget
            tier4 = "BulletDestroyer",       -- also: ChargingBonus
        },
        CrystalGun = {
            tier1 = "Ammo",                  -- also: OboliteCollection, Stagger
            tier2 = "DamageMitigation",      -- also: LargeBullets
            tier3 = "ReturnDamage",          -- also: Flak
            tier4 = "DamageBonus",           -- also: OboliteGenerator
        },
    },
}
