--[[
    Xius Avoid — Hazard Detection Engine
    - Event-driven via COMBAT_LOG_EVENT_UNFILTERED (guarded for WoW: Forever restrictions)
      with secret-safe UNIT_AURA and UNIT_COMBAT adapters when combat log is restricted.
    - Per-spell cooldown throttle, Minimum % HP threshold, smart suppressions,
      Friendly Fire classification, and 25-entry Recent Hazard Log ring buffer.
    - Disabled categories unregister unnecessary events for zero idle overhead.
]]

local _, rootNS = ...
local ns = rootNS.Avoid
if not ns then
    return
end

local type = type
local pairs = pairs
local pcall = pcall
local tonumber = tonumber
local floor = math.floor
local insert = table.insert
local remove = table.remove
local upper = string.upper
local band = bit and bit.band

local CreateFrame = CreateFrame
local GetTime = GetTime
local UnitGUID = UnitGUID
local UnitHealthMax = UnitHealthMax
local UnitIsDeadOrGhost = UnitIsDeadOrGhost
local UnitAffectingCombat = UnitAffectingCombat
local UnitOnTaxi = UnitOnTaxi
local IsResting = IsResting
local UnitGroupRolesAssigned = UnitGroupRolesAssigned
local UnitThreatSituation = UnitThreatSituation
local C_UnitAuras = C_UnitAuras

local Detector = {}
ns.Detector = Detector

local eventFrame = nil
local playerGUID = nil
local lastTriggerByKey = {}
local recentLog = {}
local MAX_RECENT_LOG = 25
local cleuAvailable = nil

local COMBATLOG_OBJECT_TYPE_PLAYER = 0x00000400

---------------------------------------------------------------------------
-- Player State & Smart Suppression Helpers
---------------------------------------------------------------------------

local function RefreshPlayerGUID()
    if UnitGUID then
        local ok, guid = pcall(UnitGUID, "player")
        if ok then
            playerGUID = ns.SafeString(guid, playerGUID)
        end
    end
end

local function PlayerMaxHP()
    if not UnitHealthMax then
        return nil
    end
    local ok, hp = pcall(UnitHealthMax, "player")
    if not ok then
        return nil
    end
    local val = ns.SafeNumber(hp, nil)
    if val and val > 0 then
        return val
    end
    return nil
end

local function IsPlayerTanking()
    if UnitGroupRolesAssigned then
        local ok, role = pcall(UnitGroupRolesAssigned, "player")
        if ok and ns.SafeString(role, nil) == "TANK" then
            return true
        end
    end
    if UnitThreatSituation then
        local ok, status = pcall(UnitThreatSituation, "player")
        if ok then
            local num = ns.SafeNumber(status, nil)
            if num and num >= 2 then
                return true
            end
        end
    end
    return false
end

local activeEncounter
local function IsSuppressed(rule)
    if rule and (rule.instance or rule.outside) and GetInstanceInfo then
        local ok, _, kind, _, _, _, _, _, instance = pcall(GetInstanceInfo)
        if not ok then return true end
        kind, instance = ns.SafeString(kind), ns.SafeNumber(instance)
        if rule.instance and instance ~= rule.instance then return true end
        if rule.outside and kind ~= "none" then return true end
    end
    if rule and rule.encounter and activeEncounter and activeEncounter ~= rule.encounter then return true end
    if ns.IsPausedByGTFO and ns.IsPausedByGTFO() then
        return true
    end
    local db = ns.db
    if not db or not db.enabled or db.muted then
        return true
    end
    local sup = db.suppress
    if not sup then
        return false
    end
    if sup.dead and UnitIsDeadOrGhost then
        local ok, dead = pcall(UnitIsDeadOrGhost, "player")
        if ok and ns.SafeBool(dead) then
            return true
        end
    end
    if sup.outOfCombat and UnitAffectingCombat then
        local ok, inCbt = pcall(UnitAffectingCombat, "player")
        if ok and not ns.SafeBool(inCbt) then
            return true
        end
    end
    if sup.onTaxi and UnitOnTaxi then
        local ok, taxi = pcall(UnitOnTaxi, "player")
        if ok and ns.SafeBool(taxi) then
            return true
        end
    end
    if sup.resting and IsResting then
        local ok, rest = pcall(IsResting)
        if ok and ns.SafeBool(rest) then
            return true
        end
    end
    if sup.tankExempt and rule and rule.ignoreIfTank and IsPlayerTanking() then
        return true
    end
    return false
end

local function AnyTierEnabled()
    local tiers = ns.db and ns.db.tiers
    if type(tiers) ~= "table" then
        return false
    end
    return (tiers.HIGH or tiers.STD or tiers.LOW or tiers.FF) and true or false
end

---------------------------------------------------------------------------
-- Recent Hazard Log (Capped 25-Entry Ring Buffer)
---------------------------------------------------------------------------

local function RecordLogEntry(spellID, spellName, icon, amount, hpPct, subevent, tier)
    local entry = {
        spellID = spellID,
        spellName = spellName or ns.L.UNKNOWN_SPELL,
        icon = icon,
        amount = amount or 0,
        hpPct = hpPct or 0,
        subevent = subevent or "HAZARD",
        tier = tier or "UNCAT",
        timeStr = ns.TimestampShort(),
    }
    insert(recentLog, 1, entry)
    while #recentLog > MAX_RECENT_LOG do
        remove(recentLog)
    end
end

function Detector.GetRecentLog()
    return recentLog
end

function Detector.ClearLog()
    for i = #recentLog, 1, -1 do
        recentLog[i] = nil
    end
end

---------------------------------------------------------------------------
-- Alert Dispatch & Throttling
---------------------------------------------------------------------------

local function PassesThrottle(throttleKey)
    local now = GetTime and GetTime() or 0
    local cd = (ns.db and tonumber(ns.db.throttle)) or 1.0
    local prev = lastTriggerByKey[throttleKey]
    if prev and (now - prev) < cd then
        return false
    end
    lastTriggerByKey[throttleKey] = now
    return true
end

local function DispatchAlert(tier, spellID, spellName, icon, amount, hpPct, detail, subevent, force)
    if ns.IsPausedByGTFO and ns.IsPausedByGTFO() then
        return
    end
    local db = ns.db
    if not db then
        return
    end
    if not force then
        if not (db.tiers and db.tiers[tier]) then
            return
        end
        local key = spellID or (subevent .. ":" .. tostring(spellName or "ENV"))
        if not PassesThrottle(key) then
            return
        end
    end

    RecordLogEntry(spellID, spellName, icon, amount, hpPct, subevent, tier)

    if ns.Audio and ns.Audio.Play then
        ns.Audio.Play(tier, force)
    end
    if ns.UI then
        if ns.UI.Flash then
            ns.UI.Flash(tier, force)
        end
        if ns.UI.ShowBadge then
            ns.UI.ShowBadge(tier, spellName, icon, amount, hpPct, detail, force)
        end
        if ns.UI.ChatAlert and not force then
            ns.UI.ChatAlert(tier, spellName, amount, hpPct, detail)
        end
    end
end

---------------------------------------------------------------------------
-- Combat Log Processing (COMBAT_LOG_EVENT_UNFILTERED)
---------------------------------------------------------------------------

local function IsFriendlyFireSource(sourceGUID, sourceFlags)
    if not sourceGUID or sourceGUID == playerGUID then
        return false
    end
    local flags = ns.SafeNumber(sourceFlags, nil)
    if flags and band and band(flags, COMBATLOG_OBJECT_TYPE_PLAYER) ~= 0 then
        return true
    end
    return false
end

local function ComputeHpPct(amount)
    if not amount or amount <= 0 then
        return 0
    end
    local maxHP = PlayerMaxHP()
    if not maxHP or maxHP <= 0 then
        return 0
    end
    return (amount / maxHP) * 100
end

local function PassesHpThreshold(amount, hpPct)
    local minPct = (ns.db and tonumber(ns.db.minHpPercent)) or 0
    if minPct <= 0 then
        return true
    end
    if not amount or amount <= 0 then
        return true
    end
    return hpPct >= minPct
end

local function HandleCombatLogEvent()
    if ns.IsPausedByGTFO and ns.IsPausedByGTFO() then
        return
    end
    local getCLEU = _G.CombatLogGetCurrentEventInfo
    if type(getCLEU) ~= "function" then
        return
    end
    local ok, _, subevent, _, sourceGUID, _, sourceFlags, _, destGUID, _, _, _, p12, p13, _, p15, p16 = pcall(getCLEU)
    if not ok then
        return
    end
    subevent = ns.SafeString(subevent, nil)
    destGUID = ns.SafeString(destGUID, nil)
    if not subevent or not destGUID then
        return
    end
    if not playerGUID then
        RefreshPlayerGUID()
    end
    if not playerGUID or destGUID ~= playerGUID then
        return
    end

    local evDB = ns.db and ns.db.events
    if not evDB then
        return
    end

    -- Environmental damage (Lava, Fire, Slime, Drowning, Fatigue)
    if subevent == "ENVIRONMENTAL_DAMAGE" then
        if not evDB.environmental then
            return
        end
        local envType = ns.SafeString(p12, nil)
        local amount = ns.SafeNumber(p13, 0) or 0
        if not envType then
            return
        end
        local tier = ns.EnvironmentalTiers[upper(envType)]
        local hpPct = ComputeHpPct(amount)
        if not tier then
            if amount > 0 then
                RecordLogEntry(nil, envType, nil, amount, hpPct, subevent, "UNCAT")
            end
            return
        end
        if IsSuppressed(nil) or not PassesHpThreshold(amount, hpPct) then
            return
        end
        DispatchAlert(tier, nil, "Environment: " .. envType, nil, amount, hpPct, envType, subevent, false)
        return
    end

    local isDamage = (subevent == "SPELL_DAMAGE" and evDB.damage)
        or (subevent == "SPELL_PERIODIC_DAMAGE" and evDB.periodic)
    local isMissed = evDB.missed and (subevent == "SPELL_MISSED" or subevent == "SPELL_PERIODIC_MISSED")
    local isAura = evDB.aura and (subevent == "SPELL_AURA_APPLIED" or subevent == "SPELL_AURA_APPLIED_DOSE"
        or subevent == "SPELL_AURA_REFRESH") and ns.SafeString(p15) == "DEBUFF"

    if not (isDamage or isMissed or isAura) then
        return
    end

    local spellID = ns.SafeNumber(p12, nil)
    local rawName = ns.SafeString(p13, nil)
    if not spellID then
        return
    end
    spellID = floor(spellID)

    local rule, isCustom = ns.ResolveSpellRule(spellID)
    if rule and (rule.tier == "MUTE" or (rule.applicationOnly and not isAura)) then
        return
    end

    local spellName, icon = ns.GetSpellMeta(spellID, rawName)
    sourceGUID = ns.SafeString(sourceGUID, nil)

    if isDamage then
        local amount = ns.SafeNumber(p15, 0) or 0
        local hpPct = ComputeHpPct(amount)
        local tier = rule and rule.tier or nil
        if not tier and IsFriendlyFireSource(sourceGUID, sourceFlags) and hpPct >= 5 then
            tier = "FF"
        end
        if not tier then
            -- Log uncategorized periodic/AoE hits for one-click Custom Rule capture
            if subevent == "SPELL_PERIODIC_DAMAGE" or hpPct >= 5 then
                RecordLogEntry(spellID, spellName, icon, amount, hpPct, subevent, "UNCAT")
            end
            return
        end
        if IsSuppressed(rule) or not PassesHpThreshold(amount, hpPct) then
            return
        end
        DispatchAlert(tier, spellID, spellName, icon, amount, hpPct, nil, subevent, false)
        return
    end

    if isMissed then
        if not rule then
            return
        end
        local missType = ns.SafeString(p15, "MISSED")
        if IsSuppressed(rule) then
            return
        end
        DispatchAlert(rule.tier, spellID, spellName, icon, 0, 0, missType, subevent, false)
        return
    end

    if isAura then
        if not rule or (not rule.aura and not isCustom) then
            return
        end
        local stacks = (subevent == "SPELL_AURA_APPLIED_DOSE") and (ns.SafeNumber(p16, 1) or 1) or 1
        local minStacks = (rule.minStacks and tonumber(rule.minStacks)) or 1
        if stacks < minStacks then
            return
        end
        if IsSuppressed(rule) then
            return
        end
        local detail = stacks > 1 and ("Stacks: " .. tostring(stacks)) or "Debuff Applied"
        DispatchAlert(rule.tier, spellID, spellName, icon, 0, 0, detail, subevent, false)
    end
end

---------------------------------------------------------------------------
-- WoW: Forever Restricted-CLEU Adapters (UNIT_AURA + UNIT_COMBAT)
---------------------------------------------------------------------------

local auraStacks = {}
local function CheckPlayerAura(aura, updated)
    if ns.IsSecret(aura) or type(aura) ~= "table" then return end
    local spellID = ns.SafeNumber(aura.spellId)
    if not spellID then return end
    local rule, custom = ns.ResolveSpellRule(spellID)
    if not rule or rule.tier == "MUTE" or not (rule.aura or custom) then return end
    local stacks = ns.SafeNumber(aura.applications, 0) or 0
    local instanceID = ns.SafeNumber(aura.auraInstanceID)
    local previous = instanceID and auraStacks[instanceID]
    if instanceID then auraStacks[instanceID] = stacks end
    if updated and (not (rule.alertStacks or rule.minStacks or custom) or not previous or stacks <= previous) then return end
    if math.max(stacks, 1) < (rule.minStacks or 1) or IsSuppressed(rule) then return end
    local name, icon = ns.GetSpellMeta(spellID, ns.SafeString(aura.name))
    local detail = stacks > 1 and ("Stacks: " .. tostring(stacks)) or "Hazard Aura"
    DispatchAlert(rule.tier, spellID, name, icon, 0, 0, detail, "UNIT_AURA", false)
end

local function HandlePlayerAura(updateInfo)
    if ns.IsPausedByGTFO and ns.IsPausedByGTFO() then
        return
    end
    local evDB = ns.db and ns.db.events
    if not (evDB and evDB.aura) then
        return
    end
    if type(updateInfo) ~= "table" or ns.IsSecret(updateInfo) then
        return
    end
    local added = updateInfo.addedAuras
    local full = updateInfo.isFullUpdate
    if not ns.IsSecret(full) and full then
        for id in pairs(auraStacks) do auraStacks[id] = nil end
    end
    local removed = updateInfo.removedAuraInstanceIDs
    if not ns.IsSecret(removed) and type(removed) == "table" then
        for i = 1, #removed do
            local id = ns.SafeNumber(removed[i])
            if id then auraStacks[id] = nil end
        end
    end
    if not ns.IsSecret(added) and type(added) == "table" then
        for i = 1, #added do CheckPlayerAura(added[i], false) end
    end
    local updated = updateInfo.updatedAuraInstanceIDs
    if not C_UnitAuras or not C_UnitAuras.GetAuraDataByAuraInstanceID
        or ns.IsSecret(updated) or type(updated) ~= "table" then return end
    for i = 1, #updated do
        local id = ns.SafeNumber(updated[i])
        if id then
            local ok, aura = pcall(C_UnitAuras.GetAuraDataByAuraInstanceID, "player", id)
            if ok then CheckPlayerAura(aura, true) end
        end
    end
end

local function HandleUnitCombat(unitTarget, combatEvent, _, amount, schoolMask)
    if ns.IsPausedByGTFO and ns.IsPausedByGTFO() then
        return
    end
    if cleuAvailable then
        return
    end
    local evDB = ns.db and ns.db.events
    if not (evDB and (evDB.damage or evDB.environmental)) then
        return
    end
    if ns.SafeString(unitTarget, nil) ~= "player" then
        return
    end
    if ns.SafeString(combatEvent, nil) ~= "WOUND" then
        return
    end
    local dmg = ns.SafeNumber(amount, 0) or 0
    local school = ns.SafeNumber(schoolMask, 0) or 0
    if dmg <= 0 or school <= 1 then
        -- Ignore pure physical swings (school == 1) in fallback mode
        return
    end
    local hpPct = ComputeHpPct(dmg)
    if hpPct >= 15 and not IsSuppressed(nil) and PassesHpThreshold(dmg, hpPct) then
        -- Check if player currently has any tracked aura when CLEU is restricted
        if C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID then
            for id, rule in pairs(ns.BuiltinSpells) do
                if rule.tier ~= "MUTE" then
                    local okA, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, id)
                    if okA and type(aura) == "table" and not ns.IsSecret(aura) then
                        local name, icon = ns.GetSpellMeta(id, ns.SafeString(aura.name, nil))
                        DispatchAlert(rule.tier, id, name, icon, dmg, hpPct, nil, "UNIT_COMBAT", false)
                        return
                    end
                end
            end
        end
        RecordLogEntry(nil, "Heavy Magic Hit", nil, dmg, hpPct, "UNIT_COMBAT", "UNCAT")
    end
end

---------------------------------------------------------------------------
-- Event Lifecycle & Public Test Trigger
---------------------------------------------------------------------------

local breathTimer
local function StopBreathTimer()
    if breathTimer then
        breathTimer:Cancel()
        breathTimer = nil
    end
end

local function MirrorTimer(timerType, scale)
    local kind = ns.SafeString(timerType)
    scale = ns.SafeNumber(scale)
    if kind == "EXHAUSTION" and scale and scale < 0 and not IsSuppressed() then
        DispatchAlert("HIGH", nil, "Fatigue", nil, 0, 0, nil, "MIRROR_TIMER_START", false)
    elseif kind == "BREATH" then
        StopBreathTimer()
        if not scale or scale >= 0 or not (C_Timer and C_Timer.NewTicker and GetMirrorTimerProgress) then return end
        breathTimer = C_Timer.NewTicker(0.25, function()
            local ok, progress = pcall(GetMirrorTimerProgress, "BREATH")
            progress = ok and ns.SafeNumber(progress)
            if not progress then
                StopBreathTimer()
            elseif progress <= 0 then
                StopBreathTimer()
                if not IsSuppressed() then
                    DispatchAlert("LOW", nil, "Drowning", nil, 0, 0, nil, "MIRROR_TIMER_START", false)
                end
            end
        end)
    end
end

function Detector.Suspend()
    StopBreathTimer()
    if eventFrame then
        eventFrame:UnregisterAllEvents()
    end
    cleuAvailable = false
end

function Detector.SyncEvents()
    if not eventFrame then
        return
    end
    eventFrame:UnregisterAllEvents()
    StopBreathTimer()
    if ns.IsPausedByGTFO and ns.IsPausedByGTFO() then
        cleuAvailable = false
        return
    end
    eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
    eventFrame:RegisterEvent("ENCOUNTER_START")
    eventFrame:RegisterEvent("ENCOUNTER_END")

    local db = ns.db
    if not db or not db.enabled or not AnyTierEnabled() then
        return
    end

    local evDB = db.events or {}
    local wantCLEU = evDB.damage or evDB.periodic or evDB.missed or evDB.environmental or evDB.aura
    cleuAvailable = false
    -- Forever forbids COMBAT_LOG_EVENT_UNFILTERED. Stay on UNIT_AURA / UNIT_COMBAT.
    local combatLogForbidden = false
    local core = _G.XiusCore or _G.XiusUI
    if core and type(core.IsForeverClient) == "function" then
        local okForever, forever = pcall(core.IsForeverClient, core)
        combatLogForbidden = okForever and forever and true or false
    end
    if not combatLogForbidden and _G.C_EventUtils and _G.C_EventUtils.IsEventValid then
        local okValid, valid = pcall(_G.C_EventUtils.IsEventValid, "COMBAT_LOG_EVENT_UNFILTERED")
        if okValid and valid == false then
            combatLogForbidden = true
        end
    end
    if wantCLEU and not combatLogForbidden and type(_G.CombatLogGetCurrentEventInfo) == "function" then
        local ok = pcall(eventFrame.RegisterEvent, eventFrame, "COMBAT_LOG_EVENT_UNFILTERED")
        if ok then
            cleuAvailable = true
        end
    end

    if evDB.environmental and not cleuAvailable then
        eventFrame:RegisterEvent("MIRROR_TIMER_START")
        eventFrame:RegisterEvent("MIRROR_TIMER_STOP")
    end

    if evDB.aura then
        if eventFrame.RegisterUnitEvent then
            pcall(eventFrame.RegisterUnitEvent, eventFrame, "UNIT_AURA", "player")
        else
            pcall(eventFrame.RegisterEvent, eventFrame, "UNIT_AURA")
        end
    end

    if not cleuAvailable and (evDB.damage or evDB.environmental) then
        if eventFrame.RegisterUnitEvent then
            pcall(eventFrame.RegisterUnitEvent, eventFrame, "UNIT_COMBAT", "player")
        else
            pcall(eventFrame.RegisterEvent, eventFrame, "UNIT_COMBAT")
        end
    end
end

function Detector.IsCLEUActive()
    return cleuAvailable and true or false
end

function Detector.TriggerTest(tier)
    if ns.IsPausedByGTFO and ns.IsPausedByGTFO() then
        ns.Log(ns.L.GTFO_PAUSED)
        return
    end
    tier = tier or "STD"
    local meta = ns.TIER_META[tier] or ns.TIER_META.STD
    local sampleName = "Test Hazard (" .. meta.short .. ")"
    local sampleDmg = (tier == "HIGH" and 2450) or (tier == "STD" and 980) or (tier == "FF" and 1320) or 310
    local samplePct = (tier == "HIGH" and 28.5) or (tier == "STD" and 11.4) or (tier == "FF" and 15.2) or 3.6
    DispatchAlert(tier, nil, sampleName, nil, sampleDmg, samplePct, "Preview", "TEST", true)
    ns.Log(string.format(ns.L.TEST_TRIGGERED, meta.label))
end

function Detector.Init()
    if not eventFrame then
        eventFrame = CreateFrame("Frame")
        eventFrame:SetScript("OnEvent", function(_, event, arg1, arg2, arg3, arg4, arg5)
            if event == "COMBAT_LOG_EVENT_UNFILTERED" then
                HandleCombatLogEvent()
            elseif event == "UNIT_AURA" then
                if ns.SafeString(arg1) == "player" then
                    HandlePlayerAura(arg2)
                end
            elseif event == "UNIT_COMBAT" then
                HandleUnitCombat(arg1, arg2, arg3, arg4, arg5)
            elseif event == "MIRROR_TIMER_START" then
                MirrorTimer(arg1, arg4)
            elseif event == "MIRROR_TIMER_STOP" then
                if ns.SafeString(arg1) == "BREATH" then StopBreathTimer() end
            elseif event == "ENCOUNTER_START" then
                activeEncounter = ns.SafeNumber(arg1)
            elseif event == "ENCOUNTER_END" or event == "PLAYER_ENTERING_WORLD" then
                activeEncounter = nil
                RefreshPlayerGUID()
            end
        end)
    end
    if ns.IsPausedByGTFO and ns.IsPausedByGTFO() then
        Detector.Suspend()
        return
    end
    RefreshPlayerGUID()
    Detector.SyncEvents()
end
