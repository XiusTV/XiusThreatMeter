--[[
    Xius Avoid — Built-in & Custom Spell Database
    Maps known Classic / Era and WoW: Forever avoidable hazard spell IDs
    to severity tiers (HIGH, STD, LOW, FF) with optional tank-exemption
    and stack-threshold metadata.
]]

local _, rootNS = ...
local ns = rootNS.Avoid
if not ns then
    return
end

local type = type
local tonumber = tonumber
local floor = math.floor

-- Severity tiers:
--   "HIGH" = Critical / fatal ground hazards, breaths, frontal cleaves, high-% HP ticks
--   "STD"  = Standard avoidable ground AoE, fire/poison/void zones, repeatable ticks
--   "LOW"  = Minor environmental or low-damage avoidable ticks
--   "FF"   = Friendly Fire / player-sourced splash or debuff detonation
-- Optional fields:
--   ignoreIfTank = true  (exempt when player is actively tanking)
--   minStacks    = N     (only alert on aura dose >= N)
--   aura         = true  (eligible for SPELL_AURA_APPLIED / UNIT_AURA alerts)

ns.BuiltinSpells = {
    -- Confirmed Forever rules from the installed GTFO Camelot tables.
    [1300329] = { tier = "HIGH", aura = true, outside = true, note = "Blizzard" },
    [1301404] = { tier = "HIGH", aura = true, outside = true, note = "Lightning Cloud" },
    [26573] = { tier = "LOW", aura = true, outside = true, note = "Consecration (PvP - Paladin)" },
    [2120] = { tier = "LOW", aura = true, outside = true, note = "Flamestrike (PvP - Mage)" },
    [10] = { tier = "LOW", aura = true, outside = true, note = "Blizzard (PvP - Mage)" },
    [5740] = { tier = "LOW", aura = true, outside = true, note = "Rain of Fire (PvP - Warlock)" },
    [16914] = { tier = "LOW", aura = true, outside = true, note = "Hurricane (PvP - Druid)" },
    [8187] = { tier = "LOW", aura = true, outside = true, note = "Magma Totem (PvP - Shaman)" },
    [8349] = { tier = "LOW", aura = true, outside = true, note = "Fire Nova (PvP - Shaman)" },
    [13812] = { tier = "LOW", aura = true, outside = true, note = "Explosive Trap (PvP - Hunter)" },
    [16805] = { tier = "FF", aura = true, instance = 229, encounter = 3069, note = "Conflagration (General Drakkisath)" },
    [10341] = { tier = "HIGH", aura = true, instance = 90, note = "Radiation Cloud (Irradiated Slime)" },
    [21070] = { tier = "HIGH", aura = true, instance = 349, note = "Noxious Cloud (Noxious Slime)" },
    [8814] = { tier = "HIGH", aura = true, instance = 189, encounter = 2779, note = "Flame Spike (Bloodmage Thalnos)" },
    [17742] = { tier = "HIGH", aura = true, instance = 289, note = "Cloud of Disease (Diseased Ghoul)" },
    [1314281] = { tier = "HIGH", aura = true, instance = 33, note = "Flamestrike" },
    [8364] = { tier = "HIGH", aura = true, instance = 329, note = "Blizzard (Skeletal Guardian)" },
    [12468] = { tier = "HIGH", aura = true, instance = 109, encounter = 3589, note = "Flamestrike (Jammal'an the Prophet)" },
    [1295490] = { tier = "LOW", aura = true, instance = 3052, ignoreIfTank = true, note = "Putrescent Aura (Fungal Abomination)" },
    [1305338] = { tier = "HIGH", aura = true, instance = 3052, encounter = 3491, note = "Snowdrift (Chillhowl)" },
    [1306262] = { tier = "HIGH", aura = true, instance = 3052, encounter = 3484, note = "Unstable Amethyst (Amethrax)" },
    [1323243] = { tier = "HIGH", aura = true, instance = 2981, note = "Rain of Arrows (Blackthorne Ranger)" },
    [1313148] = { tier = "HIGH", aura = true, instance = 2981, encounter = 3339, note = "Fel Fire (Vaelorian)" },
    [1291383] = { tier = "HIGH", aura = true, instance = 2981, encounter = 3339, note = "Arcane Bloom (Astraea)" },
    [1272606] = { tier = "HIGH", aura = true, instance = 2981, encounter = 3340, note = "Rain of Arrows (Sylvestris Dusksong)" },
    [1294914] = { tier = "HIGH", aura = true, instance = 2981, encounter = 3341, note = "Umbral Collapse (Umbral Void)" },
    [1300821] = { tier = "HIGH", aura = true, instance = 2981, encounter = 3342, note = "Lucent Beam (Huntress Aelandra and Huntress Sylandris)" },
    [1263738] = { tier = "HIGH", aura = true, instance = 2981, encounter = 3345, note = "Rotting Spit (Gharalis the Abyssal)" },
    [1289130] = { tier = "HIGH", aura = true, instance = 2981, encounter = 3347, note = "Hurricane (Elder Sendariel)" },
    [1335345] = { tier = "HIGH", aura = true, instance = 2981, encounter = 3347, note = "Arcane Weakness (Lady Starsong)" },
    [1269532] = { tier = "HIGH", aura = true, instance = 2981, encounter = 3349, note = "Assimilation (The Wild King)" },
    [40505] = { tier = "HIGH", aura = true, ignoreIfTank = true, note = "Cleave" },
    [3355] = { tier = "HIGH", aura = true, outside = true, applicationOnly = true, note = "Freezing Trap Effect (PvP - Hunter)" },
    [13797] = { tier = "HIGH", aura = true, outside = true, applicationOnly = true, note = "Immolation Trap (PvP - Hunter)" },
    [1294260] = { tier = "HIGH", aura = true, instance = 3065, note = "Throw Dynamite (Dark Iron Engineer)" },
    [1298428] = { tier = "HIGH", aura = true, instance = 249, encounter = 1084, note = "Blast Nova (Onyxian Lair Guard)" },
    [1298438] = { tier = "HIGH", aura = true, instance = 249, encounter = 1084, ignoreIfTank = true, note = "Ignite Weapon (Onyxian Lair Guard)" },
    [1297589] = { tier = "HIGH", aura = true, instance = 249, encounter = 1084, applicationOnly = true, note = "Engulfing Flames (Onyxia)" },
    [15847] = { tier = "HIGH", aura = true, instance = 249, encounter = 1084, note = "Tail Sweep (Onyxia)" },
    [18500] = { tier = "HIGH", aura = true, instance = 249, encounter = 1084, ignoreIfTank = true, note = "Wing Buffet (Onyxia)" },
    [1289941] = { tier = "HIGH", aura = true, instance = 2981, encounter = 3342, applicationOnly = true, note = "Cyclonic Winds (Elder Minderel)" },
    [1294353] = { tier = "HIGH", aura = true, instance = 2981, encounter = 3343, applicationOnly = true, note = "Freezing Trap (Tracker Stillwind)" },
    [1258572] = { tier = "HIGH", aura = true, instance = 2981, encounter = 3344, ignoreIfTank = true, alertStacks = true, note = "Rotting Breath (Ancient of Decay)" },
    [1269877] = { tier = "HIGH", aura = true, instance = 2981, encounter = 3349, applicationOnly = true, note = "Savage Slam (The Wild King)" },
    [1300403] = { tier = "HIGH", aura = true, instance = 3052, ignoreIfTank = true, applicationOnly = true, note = "Shockwave (Crystal Revenant)" },
    [1303673] = { tier = "HIGH", aura = true, instance = 3052, encounter = 3484, ignoreIfTank = true, applicationOnly = true, alertStacks = true, note = "Jagged Wounds (Amethrax)" },

    -----------------------------------------------------------------------
    -- HIGH (Critical): Fatal ground hazards, breaths, raid wipes
    -----------------------------------------------------------------------
    -- Molten Core
    [19428] = { tier = "HIGH", note = "Conflagration / Lava Bomb" },
    [19695] = { tier = "HIGH", note = "Inferno" },
    [19703] = { tier = "HIGH", aura = true, note = "Lucifron's Curse / Doom" },
    [19712] = { tier = "HIGH", note = "Arcane Explosion" },
    [19798] = { tier = "HIGH", note = "Flame Buffet" },
    [20475] = { tier = "HIGH", aura = true, note = "Living Bomb" },
    [20565] = { tier = "HIGH", ignoreIfTank = true, note = "Magma Blast" },
    [20566] = { tier = "HIGH", note = "Wrath of Ragnaros" },

    -- Onyxia's Lair
    [17086] = { tier = "HIGH", note = "Deep Breath" },
    [18392] = { tier = "HIGH", note = "Fireball" },
    [18435] = { tier = "HIGH", ignoreIfTank = true, note = "Flame Breath" },

    -- Blackwing Lair
    [22539] = { tier = "HIGH", ignoreIfTank = true, note = "Shadow Flame" },
    [23310] = { tier = "HIGH", note = "Time Lapse" },
    [23313] = { tier = "HIGH", note = "Corrosive Acid" },
    [23315] = { tier = "HIGH", ignoreIfTank = true, note = "Ignite Flesh" },
    [23331] = { tier = "HIGH", ignoreIfTank = true, note = "Shadow Flame" },
    [23461] = { tier = "HIGH", ignoreIfTank = true, note = "Flame Breath" },

    -- Zul'Gurub
    [24099] = { tier = "HIGH", note = "Poison Bolt Volley" },
    [24212] = { tier = "HIGH", note = "Venom Spit" },
    [24260] = { tier = "HIGH", note = "Whirlwind" },
    [24322] = { tier = "HIGH", note = "Blood Siphon" },

    -- Ruins & Temple of Ahn'Qiraj
    [25812] = { tier = "HIGH", note = "Toxic Volley" },
    [25989] = { tier = "HIGH", note = "Toxin" },
    [26029] = { tier = "HIGH", note = "Dark Glare" },
    [26050] = { tier = "HIGH", ignoreIfTank = true, note = "Acid Spray" },
    [26134] = { tier = "HIGH", note = "Eye Beam" },
    [26550] = { tier = "HIGH", note = "Lightning Cloud" },
    [26607] = { tier = "HIGH", note = "Blizzard" },

    -- Naxxramas
    [27808] = { tier = "HIGH", aura = true, note = "Frost Blast" },
    [28169] = { tier = "HIGH", aura = true, note = "Mutating Injection" },
    [28522] = { tier = "HIGH", note = "Icebolt" },
    [28547] = { tier = "HIGH", note = "Chill" },
    [28794] = { tier = "HIGH", note = "Rain of Fire" },
    [28832] = { tier = "HIGH", aura = true, minStacks = 3, note = "Mark of Korth'azz" },
    [28833] = { tier = "HIGH", aura = true, minStacks = 3, note = "Mark of Blaumeux" },
    [28834] = { tier = "HIGH", aura = true, minStacks = 3, note = "Mark of Mograine" },
    [28835] = { tier = "HIGH", aura = true, minStacks = 3, note = "Mark of Zeliek" },
    [28865] = { tier = "HIGH", note = "Consumption (Void Zone)" },
    [28883] = { tier = "HIGH", note = "Void Zone" },
    [29371] = { tier = "HIGH", note = "Eruption" },

    -----------------------------------------------------------------------
    -- STD (Avoid): Ground AoE, fire, poison clouds, repeatable ticks
    -----------------------------------------------------------------------
    [8391]  = { tier = "STD", note = "Consecration" },
    [11829] = { tier = "STD", note = "Flamestrike" },
    [11990] = { tier = "STD", note = "Rain of Fire" },
    [14297] = { tier = "STD", note = "Blizzard" },
    [15284] = { tier = "STD", ignoreIfTank = true, note = "Cleave" },
    [15550] = { tier = "STD", note = "Whirlwind" },
    [15578] = { tier = "STD", note = "Poison Cloud" },
    [16005] = { tier = "STD", note = "Rain of Fire" },
    [16495] = { tier = "STD", note = "Flamestrike" },
    [16496] = { tier = "STD", note = "Poison Cloud" },
    [16790] = { tier = "STD", note = "Blizzard" },
    [18399] = { tier = "STD", note = "Flamestrike" },
    [19628] = { tier = "STD", note = "Fire Nova" },
    [19630] = { tier = "STD", note = "Lava Splash" },
    [19717] = { tier = "STD", note = "Rain of Fire" },
    [19823] = { tier = "STD", note = "Flamestrike" },
    [20680] = { tier = "STD", note = "Blizzard" },
    [20691] = { tier = "STD", ignoreIfTank = true, note = "Cleave" },
    [20754] = { tier = "STD", note = "Rain of Fire" },
    [21077] = { tier = "STD", note = "Arcane Explosion" },
    [23861] = { tier = "STD", note = "Poison Cloud" },
    [24840] = { tier = "STD", note = "Poison Cloud" },
    [25991] = { tier = "STD", note = "Toxin Cloud" },
    [26350] = { tier = "STD", ignoreIfTank = true, note = "Cleave" },
    [28158] = { tier = "STD", ignoreIfTank = true, note = "Slime Spray" },
    [28240] = { tier = "STD", note = "Poison Cloud" },
    [28431] = { tier = "STD", note = "Poison Aura" },

    -----------------------------------------------------------------------
    -- LOW (Minor): Minor traps, campfires, low-damage environmental ticks
    -----------------------------------------------------------------------
    [11785] = { tier = "LOW", note = "Fire Shield" },
    [13809] = { tier = "LOW", aura = true, note = "Frost Trap" },
    [13810] = { tier = "LOW", aura = true, note = "Frost Trap Aura" },
    [15615] = { tier = "LOW", note = "Campfire Burn" },
    [16350] = { tier = "LOW", note = "Minor Poison" },
    [18958] = { tier = "LOW", note = "Minor Lava Splash" },

    -----------------------------------------------------------------------
    -- FF (Friendly Fire): Player-sourced splash / charge / bomb mechanics
    -----------------------------------------------------------------------
    [20476] = { tier = "FF", note = "Living Bomb Detonation" },
    [23402] = { tier = "FF", note = "Burning Adrenaline Splash" },
    [24328] = { tier = "FF", aura = true, note = "Corrupted Blood" },
    [27819] = { tier = "FF", note = "Detonate Mana" },
    [28062] = { tier = "FF", note = "Positive Charge Splash" },
    [28085] = { tier = "FF", note = "Negative Charge Splash" },
}

-- Environmental damage type -> default severity tier
ns.EnvironmentalTiers = {
    LAVA = "STD",
    FIRE = "STD",
    SLIME = "STD",
    DROWNING = "LOW",
    FATIGUE = "HIGH",
    FALLING = nil,
}

---------------------------------------------------------------------------
-- Rule lookup & Custom Rule CRUD
---------------------------------------------------------------------------

function ns.ResolveSpellRule(spellID)
    local id = ns.SafeNumber(spellID, nil)
    if not id or id <= 0 then
        return nil, false
    end
    id = floor(id)
    local custom = ns.db and ns.db.customRules and ns.db.customRules[id]
    if type(custom) == "table" and type(custom.tier) == "string" then
        return custom, true
    end
    local builtin = ns.BuiltinSpells[id]
    if builtin then
        return builtin, false
    end
    return nil, false
end

function ns.SetCustomRule(spellID, tier, opts)
    if not ns.db then
        return false
    end
    local id = tonumber(spellID)
    if not id or id <= 0 then
        return false
    end
    id = floor(id)
    ns.db.customRules = ns.db.customRules or {}
    local name = opts and opts.name
    if not name or name == "" then
        name = ns.GetSpellMeta(id)
    end
    ns.db.customRules[id] = {
        tier = tier or "STD",
        name = name,
        ignoreIfTank = opts and opts.ignoreIfTank and true or false,
        minStacks = (opts and tonumber(opts.minStacks)) or 1,
        aura = opts and opts.aura and true or false,
    }
    return true
end

function ns.RemoveCustomRule(spellID)
    if not ns.db or type(ns.db.customRules) ~= "table" then
        return false
    end
    local id = tonumber(spellID)
    if not id then
        return false
    end
    id = floor(id)
    if ns.db.customRules[id] ~= nil then
        ns.db.customRules[id] = nil
        return true
    end
    return false
end
