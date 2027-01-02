--[[
    Xius Threat Meter - Core.lua
    Threat window, threat engine, header menu and slash commands.
]]

local addonName, ns = ...

local ADDON, NS = addonName, ns

local XiusCore = _G.XiusCore
if type(XiusCore) ~= "table" then
    XiusCore = _G.XiusCoreSettingsLib or _G.XiusUISettingsLib
end
if type(XiusCore) ~= "table" then
    local loaded = false
    if C_AddOns and C_AddOns.IsAddOnLoaded then
        local ok, value = pcall(C_AddOns.IsAddOnLoaded, "XiusCore")
        loaded = ok and value and true or false
    end
    if not loaded then
        return
    end
    XiusCore = _G.XiusCore or _G.XiusCoreSettingsLib or _G.XiusUISettingsLib
end
if type(XiusCore) ~= "table" then
    return
end

local COLOR = NS.COLOR
local WHITE = NS.WHITE
local TEMPLATE = NS.BACKDROP_TEMPLATE

-- ns.Data / ns.UI / ns.State: shared tables keep this chunk under 140 locals.
NS.Data.CLASS_TEXTURE = "Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes"
NS.Data.CHECK_TEXTURE = "Interface\\Buttons\\UI-CheckBox-Check"
NS.Data.CLASS_COORDS = {
    WARRIOR = { 0, 0.25, 0, 0.25 },
    MAGE = { 0.25, 0.49609375, 0, 0.25 },
    ROGUE = { 0.49609375, 0.7421875, 0, 0.25 },
    DRUID = { 0.7421875, 0.98828125, 0, 0.25 },
    HUNTER = { 0, 0.25, 0.25, 0.5 },
    SHAMAN = { 0.25, 0.49609375, 0.25, 0.5 },
    PRIEST = { 0.49609375, 0.7421875, 0.25, 0.5 },
    WARLOCK = { 0.7421875, 0.98828125, 0.25, 0.5 },
    PALADIN = { 0, 0.25, 0.5, 0.75 },
    DEATHKNIGHT = { 0.25, 0.49609375, 0.5, 0.75 },
    MONK = { 0.49609375, 0.7421875, 0.5, 0.75 },
    DEMONHUNTER = { 0.7421875, 0.98828125, 0.5, 0.75 },
    EVOKER = { 0, 0.25, 0.75, 1 },
}
NS.Data.FALLBACK_CLASS_COLORS = {
    WARRIOR = { r = 0.78, g = 0.61, b = 0.43 },
    MAGE = { r = 0.25, g = 0.78, b = 0.92 },
    ROGUE = { r = 1.00, g = 0.96, b = 0.41 },
    DRUID = { r = 1.00, g = 0.49, b = 0.04 },
    HUNTER = { r = 0.67, g = 0.83, b = 0.45 },
    SHAMAN = { r = 0.00, g = 0.44, b = 0.87 },
    PRIEST = { r = 1.00, g = 1.00, b = 1.00 },
    WARLOCK = { r = 0.53, g = 0.53, b = 0.93 },
    PALADIN = { r = 0.96, g = 0.55, b = 0.73 },
    DEATHKNIGHT = { r = 0.77, g = 0.12, b = 0.23 },
    MONK = { r = 0.00, g = 1.00, b = 0.60 },
    DEMONHUNTER = { r = 0.64, g = 0.19, b = 0.79 },
    EVOKER = { r = 0.20, g = 0.58, b = 0.50 },
}
NS.Data.MOB_TOKEN_GUID = {
    target = "token:target",
    focus = "token:focus",
    targettarget = "token:targettarget",
    focustarget = "token:focustarget",
}
-- Combat redraws about every 0.16s. No COMBAT_LOG_EVENT_UNFILTERED (forbidden on modern/Forever clients).
NS.Data.C = {
    TITLE_HEIGHT = 22,
    HUD_INSET = 0,
    BUTTON_SIZE = 16,
    BUTTON_GAP = 3,
    SIDE_PAD = 4,
    MIN_WIDTH = 170,
    MAX_WIDTH = 600,
    MIN_HEIGHT = 80,
    MAX_HEIGHT = 800,
    MAX_ROWS = 40,
    RENDER_INTERVAL = 0.16,
    COMBAT_REFRESH = 0.5,
    TEST_REFRESH = 1,
    BAR_FILL = 0.8,
    BAR_BACK = 0.12,
    POOL_CAP = 64,
    ID_POOL_CAP = 96,
    RATE_POOL_CAP = 64,
}
-- Minimized height = title bar (header is flush: 0px inset, hairline drawn on top).
NS.Data.C.FRAME_CHROME = NS.Data.C.TITLE_HEIGHT + 2 * NS.Data.C.HUD_INSET
NS.Data.C.EVENT_THROTTLE = NS.Data.C.RENDER_INTERVAL
NS.Data.formatCache = NS.Data.formatCache or {}

-- Hot-path API locals (Retail / Forever only — no Classic Era roster APIs).
local UnitDetailedThreatSituation = _G.UnitDetailedThreatSituation
local UnitThreatSituation = _G.UnitThreatSituation
local UnitExists = _G.UnitExists
local UnitIsVisible = _G.UnitIsVisible
local UnitName = _G.UnitName
local UnitClass = _G.UnitClass
local UnitCanAttack = _G.UnitCanAttack
local UnitIsUnit = _G.UnitIsUnit
local UnitAffectingCombat = _G.UnitAffectingCombat
local UnitGUID = _G.UnitGUID
local IsInRaid = _G.IsInRaid
local IsInGroup = _G.IsInGroup
local GetNumGroupMembers = _G.GetNumGroupMembers
local GetTime = _G.GetTime
local wipe = _G.wipe or function(t)
    for k in pairs(t) do
        t[k] = nil
    end
    return t
end
local floor = math.floor
local abs = math.abs
local max = math.max
local min = math.min
local format = string.format
local sort = table.sort
local remove = table.remove

-- Fresh runtime state every load (never keep frame refs across /reload).
local S = NS.State
S.ui = { rows = {}, numRows = 1 }
S.data = {}
S.pool = {}
S.idPool = {}
S.ratePool = {}
S.identity = {}
S.transient = {}
S.threatRate = {}
S.pctText = {}
S.party = {}
S.partypet = {}
S.raid = {}
S.raidpet = {}
S.isPartyUnit = {}
NS.UI.meter = S.ui

local C = NS.Data.C
local DB
local ui, data, pool, idPool, ratePool = S.ui, S.data, S.pool, S.idPool, S.ratePool
local identity, transient, threatRate = S.identity, S.transient, S.threatRate

local testMode, testPlayerName, testPlayerClass = false, nil, nil
local warned, inCombat, scanTime = false, false, 0
local playerEntry, petEntry, heldPet, hoveredRow
local apiMissing, petSerial, scriptError = false, 0, false
local updating, tickElapsed, threatDirty, usingOnUpdate = false, 0, false, false
local lastMobGUID, lastMobName
local rosterMode = "solo"

-- Secret numbers can be drawn by widgets. They cannot be compared, sorted, or concatenated.
-- Prefer XiusCore SecretValue; fall back to a local pcall path if Core is mid-load.
---@secret-guard v is-secret
function NS.Fn.IsSecret(v)
    local secrets = NS.State.secrets
    if secrets == nil and XiusCore and XiusCore.UseService then
        secrets = XiusCore:UseService("SecretValue") or false
        NS.State.secrets = secrets
    end
    if secrets and secrets.IsSecret then
        return secrets:IsSecret(v)
    end
    if v == nil then
        return false
    end
    local issecretvalue = _G.issecretvalue
    local issecrettable = _G.issecrettable
    local canaccessvalue = _G.canaccessvalue
    if issecretvalue then
        local ok, secret = pcall(issecretvalue, v)
        if not ok or secret then
            return true
        end
    end
    if issecrettable then
        local ok, secret = pcall(issecrettable, v)
        if ok and secret then
            return true
        end
    end
    if canaccessvalue then
        local ok, allowed = pcall(canaccessvalue, v)
        if not ok or not allowed then
            return true
        end
    end
    return false
end

function NS.Fn.ReleaseToPool(pool, item, cap)
    if not item or not pool then
        return
    end
    if #pool >= (cap or C.POOL_CAP) then
        return
    end
    pool[#pool + 1] = item
end

function NS.Fn.PlayerInCombat()
    local gate = NS.State.combat
    if gate == nil and XiusCore and XiusCore.UseService then
        gate = XiusCore:UseService("CombatGate") or false
        NS.State.combat = gate
    end
    if gate and gate.InCombat then
        return gate:InCombat() and true or false
    end
    if InCombatLockdown then
        local okLock, locked = pcall(InCombatLockdown)
        if okLock and not NS.Fn.IsSecret(locked) then
            return locked and true or false
        end
    end
    if not UnitAffectingCombat then
        return false
    end
    local ok, state = pcall(UnitAffectingCombat, "player")
    -- nil = unknown/secret; callers must keep the last trusted combat flag.
    if not ok or state == nil or NS.Fn.IsSecret(state) then
        return nil
    end
    return state and true or false
end

function NS.Fn.IsNumberLike(v)
    if NS.Fn.IsSecret(v) then
        return true
    end
    return type(v) == "number"
end

local PCT_TEXT = S.pctText
for i = -10, 300 do
    PCT_TEXT[i] = i .. "%"
end

local PARTY, PARTYPET, RAID, RAIDPET = S.party, S.partypet, S.raid, S.raidpet
local IS_PARTY_UNIT = S.isPartyUnit
for i = 1, 4 do
    PARTY[i] = "party" .. i
    PARTYPET[i] = "partypet" .. i
    IS_PARTY_UNIT[PARTY[i]] = true
    IS_PARTY_UNIT[PARTYPET[i]] = true
end
for i = 1, 40 do
    RAID[i] = "raid" .. i
    RAIDPET[i] = "raidpet" .. i
end

----------------------------------------------------------------------
-- Helpers
----------------------------------------------------------------------


function NS.Fn.FormatValue(n)
    if NS.Fn.IsSecret(n) then
        local abbr = _G.AbbreviateNumbers
        if type(abbr) == "function" then
            local ok, res = pcall(abbr, n)
            if ok and res ~= nil then
                return res
            end
        end
        return "0"
    end
    if type(n) ~= "number" then
        return "0"
    end
    if n >= 1000000 then
        return format("%.2fM", n / 1000000)
    elseif n >= 10000 then
        return format("%.1fK", n / 1000)
    end
    local i = floor(n + 0.5)
    local cached = NS.Data.formatCache[i]
    if cached then
        return cached
    end
    -- Cache small integers only; avoids unbounded growth from huge threat ticks.
    if i >= 0 and i <= 99999 then
        cached = tostring(i)
        NS.Data.formatCache[i] = cached
        return cached
    end
    return tostring(i)
end

function NS.Fn.NoteThreatRate(unit, value)
    if not unit or NS.Fn.IsSecret(value) or type(value) ~= "number" then
        return 0
    end
    local now = scanTime > 0 and scanTime or GetTime()
    local sample = threatRate[unit]
    if not sample then
        sample = remove(ratePool)
        if sample then
            wipe(sample)
        else
            sample = {}
        end
        sample.value = value
        sample.time = now
        sample.tps = 0
        threatRate[unit] = sample
        return 0
    end
    local dt = now - (sample.time or now)
    -- Guard dt so a clock jump / first sample never divides by zero.
    if dt >= 0.75 then
        local gained = value - (sample.value or value)
        if gained < 0 then
            gained = 0
        end
        local instant = gained / dt
        if sample.tps and sample.tps > 0 then
            sample.tps = sample.tps * 0.65 + instant * 0.35
        else
            sample.tps = instant
        end
        sample.value = value
        sample.time = now
    end
    return sample.tps or 0
end

function NS.Fn.QuantizeValue(n)
    if NS.Fn.IsSecret(n) or type(n) ~= "number" then
        return 0
    end
    if n >= 1000000 then
        return floor(n / 10000 + 0.5) * 10000
    elseif n >= 10000 then
        return floor(n / 100 + 0.5) * 100
    end
    return floor(n + 0.5)
end

function NS.Fn.ClampDB(v, minV, maxV, default)
    if type(v) ~= "number" or v ~= v then
        return default
    end
    if v < minV then
        return minV
    end
    if v > maxV then
        return maxV
    end
    return v
end

function NS.Fn.SanitizeDB()
    if not DB then
        return
    end
    local function SnapStep(v, step, minV, maxV, default)
        v = NS.Fn.ClampDB(v, minV, maxV, default)
        local n = floor(v / step + 0.5) * step
        if step < 1 then
            n = floor(n * 100 + 0.5) / 100
        end
        if n < minV then
            n = minV
        elseif n > maxV then
            n = maxV
        end
        return n
    end
    DB.scale = SnapStep(DB.scale, 0.05, 0.5, 2, 1)
    DB.bgAlpha = SnapStep(DB.bgAlpha, 0.01, 0, 1, 0.96)
    DB.barHeight = SnapStep(DB.barHeight, 1, 12, 32, 19)
    DB.barSpacing = SnapStep(DB.barSpacing, 1, 0, 8, 1)
    DB.width = SnapStep(DB.width, 1, C.MIN_WIDTH, C.MAX_WIDTH, 250)
    DB.height = SnapStep(DB.height, 1, C.MIN_HEIGHT, C.MAX_HEIGHT, 190)
    DB.warnThreshold = SnapStep(DB.warnThreshold, 5, 50, 100, 90)
    DB.fontSize = SnapStep(DB.fontSize, 1, 8, 18, 10)
    if DB.mode ~= "focus" and DB.mode ~= "target" then
        DB.mode = "target"
    end
    if DB.barTexture ~= "flat" and DB.barTexture ~= "raid" then
        DB.barTexture = "blizzard"
    end
    if DB.roleMode ~= "tank" and DB.roleMode ~= "dps" then
        DB.roleMode = "auto"
    end
    if DB.barGrowth ~= "up" and DB.barGrowth ~= "down" then
        DB.barGrowth = "down"
    end
    if DB.sortOrder ~= "asc" and DB.sortOrder ~= "tank" and DB.sortOrder ~= "desc" then
        DB.sortOrder = "desc"
    end
    local function Flag(v)
        return v and true or false
    end
    local function FlagDefaultTrue(v)
        if v == nil then
            return true
        end
        return v and true or false
    end
    DB.hidden = Flag(DB.hidden)
    DB.locked = Flag(DB.locked)
    DB.minimized = Flag(DB.minimized)
    DB.showIcons = FlagDefaultTrue(DB.showIcons)
    DB.classColors = FlagDefaultTrue(DB.classColors)
    DB.showPets = FlagDefaultTrue(DB.showPets)
    DB.warnPets = FlagDefaultTrue(DB.warnPets)
    DB.showValues = FlagDefaultTrue(DB.showValues)
    DB.showTPS = FlagDefaultTrue(DB.showTPS)
    DB.showSolo = FlagDefaultTrue(DB.showSolo)
    DB.showParty = FlagDefaultTrue(DB.showParty)
    DB.showRaid = FlagDefaultTrue(DB.showRaid)
    DB.hideOutOfCombat = Flag(DB.hideOutOfCombat)
    DB.hideWhileResting = Flag(DB.hideWhileResting)
    DB.onlyWithThreat = Flag(DB.onlyWithThreat)
    DB.onlyInGroup = not DB.showSolo
    DB.warnEnabled = FlagDefaultTrue(DB.warnEnabled)
    DB.warnVisual = FlagDefaultTrue(DB.warnVisual)
    DB.warnSound = FlagDefaultTrue(DB.warnSound)
    DB.tankModeHighlight = FlagDefaultTrue(DB.tankModeHighlight)
    DB.tankModeFillOverride = Flag(DB.tankModeFillOverride)
    DB.enableAbilityThreatEstimator = FlagDefaultTrue(DB.enableAbilityThreatEstimator)
    DB.abilityWindowShown = Flag(DB.abilityWindowShown)
    DB.abilityHighestRankOnly = FlagDefaultTrue(DB.abilityHighestRankOnly)
    DB.abilityWindowWidth = SnapStep(DB.abilityWindowWidth, 1, 440, 900, 540)
    DB.abilityWindowHeight = SnapStep(DB.abilityWindowHeight, 1, 260, 700, 360)
    local p = DB.point
    if type(p) ~= "table" or type(p[1]) ~= "string" or (p[2] ~= nil and type(p[2]) ~= "string") or type(p[3]) ~= "number" or type(p[4]) ~= "number" then
        DB.point = { "CENTER", "CENTER", 300, 0 }
    end
    local ap = DB.abilityWindowPoint
    if type(ap) ~= "table" or type(ap[1]) ~= "string" or (ap[2] ~= nil and type(ap[2]) ~= "string") or type(ap[3]) ~= "number" or type(ap[4]) ~= "number" then
        DB.abilityWindowPoint = { "CENTER", "CENTER", 0, 40 }
    end
end

function NS.Fn.GetClassRGB(class)
    if NS.Fn.IsSecret(class) or type(class) ~= "string" or class == "" then
        return 0.6, 0.6, 0.6
    end
    -- Prefer C_ClassColor.GetClassColor with fallback to RAID_CLASS_COLORS
    -- and static defaults so Druid ("DRUID") always resolves to #FF7C0A (1.0, 0.49, 0.04).
    if C_ClassColor and C_ClassColor.GetClassColor then
        local ok, color = pcall(C_ClassColor.GetClassColor, class)
        if ok and color and not NS.Fn.IsSecret(color) then
            if color.GetRGB then
                local okRGB, r, g, b = pcall(color.GetRGB, color)
                if okRGB and not NS.Fn.IsSecret(r) and not NS.Fn.IsSecret(g) and not NS.Fn.IsSecret(b)
                    and type(r) == "number" and type(g) == "number" and type(b) == "number" then
                    return r, g, b
                end
            elseif not NS.Fn.IsSecret(color.r) and not NS.Fn.IsSecret(color.g) and not NS.Fn.IsSecret(color.b)
                and type(color.r) == "number" and type(color.g) == "number" and type(color.b) == "number" then
                return color.r, color.g, color.b
            end
        end
    end
    local t = (RAID_CLASS_COLORS and RAID_CLASS_COLORS[class])
        or (CUSTOM_CLASS_COLORS and CUSTOM_CLASS_COLORS[class])
        or NS.Data.FALLBACK_CLASS_COLORS[class]
    if t and not NS.Fn.IsSecret(t.r) and not NS.Fn.IsSecret(t.g) and not NS.Fn.IsSecret(t.b)
        and type(t.r) == "number" and type(t.g) == "number" and type(t.b) == "number" then
        return t.r, t.g, t.b
    end
    return 0.6, 0.6, 0.6
end

function NS.Fn.InRaid()
    if XiusCore and XiusCore.UseService then
        local rb = NS.State.rosterBus
        if rb == nil then
            rb = XiusCore:UseService("RosterBus") or false
            NS.State.rosterBus = rb
        end
        if rb and rb.IsInRaid then
            return rb:IsInRaid()
        end
    end
    if IsInRaid then
        local ok, r = pcall(IsInRaid)
        if ok and not NS.Fn.IsSecret(r) then
            return r and true or false
        end
    end
    -- Retail / Forever: raid membership is IsInRaid; group size alone is not enough.
    return false
end

function NS.Fn.InGroup()
    if XiusCore and XiusCore.UseService then
        local rb = NS.State.rosterBus
        if rb == nil then
            rb = XiusCore:UseService("RosterBus") or false
            NS.State.rosterBus = rb
        end
        if rb and rb.IsInGroup then
            return rb:IsInGroup()
        end
    end
    if IsInGroup then
        local ok, g = pcall(IsInGroup)
        if ok and not NS.Fn.IsSecret(g) then
            return g and true or false
        end
    end
    if GetNumGroupMembers then
        local ok, n = pcall(GetNumGroupMembers)
        if ok and not NS.Fn.IsSecret(n) and type(n) == "number" then
            return n > 0
        end
    end
    return false
end

function NS.Fn.RefreshRoster()
    if NS.Fn.InRaid() then
        rosterMode = "raid"
    elseif NS.Fn.InGroup() then
        rosterMode = "party"
    else
        rosterMode = "solo"
    end
end

function NS.Fn.PlayerIsResting()
    if not IsResting then
        return false
    end
    local ok, resting = pcall(IsResting)
    if not ok or NS.Fn.IsSecret(resting) then
        return false
    end
    return resting and true or false
end

function NS.Fn.IsRosterAllowed()
    if not DB then
        return true
    end
    if rosterMode == "solo" then
        return not DB.onlyInGroup and DB.showSolo ~= false
    elseif rosterMode == "party" then
        return DB.showParty ~= false
    elseif rosterMode == "raid" then
        return DB.showRaid ~= false
    end
    return true
end

function NS.Fn.ShowTooltip(owner, title, line)
    GameTooltip:SetOwner(owner, "ANCHOR_BOTTOM")
    GameTooltip:SetText(title, 1, 0.82, 0)
    if line then
        GameTooltip:AddLine(line, 1, 1, 1, true)
    end
    GameTooltip:Show()
end

function NS.Fn.HideTooltip()
    GameTooltip:Hide()
end

----------------------------------------------------------------------
-- Threat data
----------------------------------------------------------------------

function NS.Fn.ClearThreatRates()
    for unit, sample in pairs(threatRate) do
        if sample then
            wipe(sample)
        end
        NS.Fn.ReleaseToPool(ratePool, sample, C.RATE_POOL_CAP)
        threatRate[unit] = nil
    end
end

function NS.Fn.ClearData(keepRates)
    if heldPet then
        wipe(heldPet)
        NS.Fn.ReleaseToPool(pool, heldPet, C.POOL_CAP)
        heldPet = nil
    end
    playerEntry = nil
    petEntry = nil
    for i = #data, 1, -1 do
        local e = data[i]
        if e then
            wipe(e)
        end
        NS.Fn.ReleaseToPool(pool, e, C.POOL_CAP)
        data[i] = nil
    end
    -- Drop TPS samples when clearing for a new fight/target, but preserve them
    -- across live threat refreshes so TPS deltas accumulate properly.
    if not keepRates then
        NS.Fn.ClearThreatRates()
    end
end

function NS.Fn.NewEntry()
    local e = remove(pool)
    if e then
        wipe(e)
    else
        e = {}
    end
    local idx = #data + 1
    data[idx] = e
    e.order = idx
    return e
end

function NS.Fn.PlainPct(entry)
    if not entry or NS.Fn.IsSecret(entry.pct) or type(entry.pct) ~= "number" then
        return nil
    end
    return entry.pct
end

function NS.Fn.PlainGuid(unit)
    if not UnitGUID or unit == nil then
        return nil
    end
    local ok, guid = pcall(UnitGUID, unit)
    if not ok or NS.Fn.IsSecret(guid) or type(guid) ~= "string" then
        return nil
    end
    return guid
end

-- true, false, or nil when the client will not allow the comparison.
-- Group tokens such as raid12 can come back secret on a restricted map,
-- so a guid match is the backup. The "player" and "pet" tokens never need this.
function NS.Fn.SameUnit(unit, other)
    if unit == other then
        return true
    end
    if UnitIsUnit then
        local ok, same = pcall(UnitIsUnit, unit, other)
        if ok and canaccessvalue(same) then
            return same and true or false
        end
    end
    if UnitGUID then
        local targetGuid = NS.Fn.PlainGuid(other)
        if targetGuid then
            local guid = NS.Fn.PlainGuid(unit)
            if guid then
                return guid == targetGuid
            end
        end
    end
    return nil
end

function NS.Fn.WipeIdentity()
    petSerial = petSerial + 1
    for unit, id in pairs(identity) do
        if id then
            wipe(id)
        end
        NS.Fn.ReleaseToPool(idPool, id, C.ID_POOL_CAP)
        identity[unit] = nil
    end
    NS.Fn.ClearThreatRates()
end

-- Name, class and "is this me / my pet?" stay valid until the roster, a pet,
-- or a name resolves. Threat numbers are never cached.
function NS.Fn.GetIdentity(unit, isPet)
    local id = identity[unit]
    if id then
        return id
    end
    local name
    if UnitName then
        local okName, nameResult = pcall(UnitName, unit)
        if okName then
            name = nameResult
        end
    end
    local class
    local isPlayer = false
    local playerChecked = false
    local isOwnPet = false
    local petChecked = false

    if isPet then
        if unit == "pet" or unit == "playerpet" then
            isOwnPet = true
            petChecked = true
        elseif IS_PARTY_UNIT[unit] then
            isOwnPet = false
            petChecked = true
        else
            local petExists
            if UnitExists then
                local okExists, existsResult = pcall(UnitExists, "pet")
                if okExists then
                    petExists = existsResult
                end
            end
            if not NS.Fn.IsSecret(petExists) then
                if not petExists then
                    isOwnPet = false
                    petChecked = true
                else
                    local same = NS.Fn.SameUnit(unit, "pet")
                    if same ~= nil then
                        isOwnPet = same
                        petChecked = true
                    end
                end
            end
        end
        if NS.Fn.IsSecret(name) then
            transient.name = name
            transient.class = nil
            transient.isPlayer = false
            transient.playerChecked = false
            transient.isOwnPet = isOwnPet
            transient.petChecked = petChecked
            transient.iconID = unit
            transient.petSerial = petSerial
            return transient
        end
        if not canaccessvalue(name) or not name or name == "" then
            transient.name = "Pet"
            transient.class = nil
            transient.isPlayer = false
            transient.playerChecked = false
            transient.isOwnPet = isOwnPet
            transient.petChecked = petChecked
            transient.iconID = unit
            transient.petSerial = petSerial
            return transient
        end
    else
        if unit == "player" then
            isPlayer = true
            playerChecked = true
        elseif IS_PARTY_UNIT[unit] then
            isPlayer = false
            playerChecked = true
        else
            local same = NS.Fn.SameUnit(unit, "player")
            if same ~= nil then
                isPlayer = same
                playerChecked = true
            end
        end
        if UnitClass then
            local okClass, _, classResult = pcall(UnitClass, unit)
            if okClass then
                class = classResult
            end
        end
        if NS.Fn.IsSecret(name) or NS.Fn.IsSecret(class) then
            if NS.Fn.IsSecret(name) then
                transient.name = name
            elseif not canaccessvalue(name) or not name or name == "" then
                transient.name = UNKNOWN or "Unknown"
            else
                transient.name = name
            end
            if NS.Fn.IsSecret(class) then
                transient.class = nil
            else
                transient.class = class
            end
            transient.isPlayer = isPlayer
            transient.playerChecked = playerChecked
            transient.isOwnPet = false
            transient.petChecked = false
            transient.iconID = nil
            transient.petSerial = nil
            return transient
        end
        if not canaccessvalue(name) or not name or name == "" or not class then
            transient.name = (canaccessvalue(name) and name and name ~= "") and name or UNKNOWN or "Unknown"
            transient.class = class
            transient.isPlayer = isPlayer
            transient.playerChecked = playerChecked
            transient.isOwnPet = false
            transient.petChecked = false
            transient.iconID = nil
            transient.petSerial = nil
            return transient
        end
    end
    id = remove(idPool)
    if id then
        wipe(id)
    else
        id = {}
    end
    id.name = name
    id.class = class
    id.isPlayer = isPlayer
    id.playerChecked = playerChecked
    id.isOwnPet = isOwnPet
    id.petChecked = petChecked
    if isPet then
        local guid = NS.Fn.PlainGuid(unit)
        if not guid then
            id.iconID = unit
            id.petSerial = petSerial
        else
            id.iconID = guid
            id.petSerial = 0
        end
    else
        id.iconID = nil
        id.petSerial = nil
    end
    identity[unit] = id
    return id
end

function NS.Fn.SortData(a, b)
    if a == b then
        return false
    end
    local sortOrder = DB and DB.sortOrder or "desc"
    if sortOrder == "tank" and a.isTanking ~= b.isTanking then
        return a.isTanking and not b.isTanking
    end
    local asc = (sortOrder == "asc")
    if a.secret ~= b.secret then
        return not a.secret
    end
    if a.secret then
        local ap = NS.Fn.PlainPct(a)
        local bp = NS.Fn.PlainPct(b)
        local aHasPct = ap ~= nil
        local bHasPct = bp ~= nil
        if aHasPct ~= bHasPct then
            return aHasPct
        end
        if aHasPct and ap ~= bp then
            if asc then
                return ap < bp
            end
            return ap > bp
        end
        local as = a.status or -1
        local bs = b.status or -1
        if as ~= bs then
            if asc then
                return as < bs
            end
            return as > bs
        end
    else
        if a.value ~= b.value then
            if asc then
                return a.value < b.value
            end
            return a.value > b.value
        end
    end
    if a.isTanking ~= b.isTanking then
        return a.isTanking and not b.isTanking
    end
    if a.nameSecret ~= b.nameSecret then
        return not a.nameSecret
    end
    if not a.nameSecret then
        local an = a.name or ""
        local bn = b.name or ""
        if an ~= bn then
            return an < bn
        end
    end
    return (a.order or 0) < (b.order or 0)
end

function NS.Fn.Hostile(unit)
    local okExists, exists = pcall(UnitExists, unit)
    if not okExists or NS.Fn.IsSecret(exists) or not exists then
        return false
    end
    local okCan, can = pcall(UnitCanAttack, "player", unit)
    if not okCan or NS.Fn.IsSecret(can) then
        -- Compound tokens such as targettarget are hidden on restricted maps.
        -- Treat that as hostile so a healer still tracks the tank's target.
        return true
    end
    return can and true or false
end

-- Target mode prefers your target, then whatever your target is fighting
-- (so a healer targeting the tank still sees the boss). Focus mode does
-- the same with focus / focustarget.
function NS.Fn.GetMobUnit()
    if DB.mode == "focus" then
        if NS.Fn.Hostile("focus") then
            return "focus"
        end
        if NS.Fn.Hostile("focustarget") then
            return "focustarget"
        end
        return nil
    end
    if NS.Fn.Hostile("target") then
        return "target"
    end
    if NS.Fn.Hostile("targettarget") then
        return "targettarget"
    end
    return nil
end

function NS.Fn.AddUnit(unit, mob, isPet)
    if unit == nil or mob == nil or NS.Fn.IsSecret(unit) or NS.Fn.IsSecret(mob) then
        return
    end
    local okExists, exists = pcall(UnitExists, unit)
    if not okExists or NS.Fn.IsSecret(exists) or not exists then
        local stale = identity[unit]
        if stale then
            wipe(stale)
            NS.Fn.ReleaseToPool(idPool, stale, C.ID_POOL_CAP)
            identity[unit] = nil
        end
        return
    end
    local id = NS.Fn.GetIdentity(unit, isPet)
    if not id then
        return
    end
    if isPet then
        if unit ~= "pet" then
            if id.petChecked then
                if id.isOwnPet then
                    return
                end
            else
                local same = NS.Fn.SameUnit(unit, "pet")
                if same == nil then
                    return
                end
                if identity[unit] == id then
                    id.isOwnPet = same
                    id.petChecked = true
                end
                if same then
                    return
                end
            end
        end
    else
        if unit ~= "player" then
            if id.playerChecked then
                if id.isPlayer then
                    return
                end
            else
                local same = NS.Fn.SameUnit(unit, "player")
                if same == nil then
                    return
                end
                if identity[unit] == id then
                    id.isPlayer = same
                    id.playerChecked = true
                end
                if same then
                    return
                end
            end
        end
    end
    if not UnitDetailedThreatSituation then
        if not apiMissing then
            apiMissing = true
            NS.Print("This client has no threat readout, so live bars stay empty. Test mode still works.")
        end
        return
    end
    local ok, isTanking, status, scaledPct, rawPct, value = pcall(UnitDetailedThreatSituation, unit, mob)
    if not ok then
        return
    end

    local tankSecret = NS.Fn.IsSecret(isTanking)
    local statusSecret = NS.Fn.IsSecret(status)
    local scaledSecret = NS.Fn.IsSecret(scaledPct)
    local rawSecret = NS.Fn.IsSecret(rawPct)
    local valueSecret = NS.Fn.IsSecret(value)
    local valuesSecret = scaledSecret or rawSecret or valueSecret
    local plainStatus
    if canaccessvalue(status) and type(status) == "number" then
        plainStatus = status
    end
    if not plainStatus and valuesSecret and UnitThreatSituation then
        local okS, fallbackStatus = pcall(UnitThreatSituation, unit, mob)
        if okS and canaccessvalue(fallbackStatus) and type(fallbackStatus) == "number" then
            plainStatus = fallbackStatus
        end
    end
    local tanking = false
    if canaccessvalue(isTanking) and isTanking then
        tanking = true
    elseif plainStatus and plainStatus >= 2 then
        tanking = true
    end

    if not valuesSecret then
        local vNum = NS.Fn.SafeNum(value)
        local rNum = NS.Fn.SafeNum(rawPct)
        local sNum = NS.Fn.SafeNum(scaledPct)
        if not vNum or vNum <= 0 then
            if rNum and rNum > 0 then
                value = rNum
            elseif sNum and sNum > 0 then
                value = sNum
            elseif tanking then
                value = sNum or rNum or 0
            else
                return
            end
        else
            value = vNum
        end
    end

    local e
    if isPet and not DB.showPets then
        if heldPet then
            wipe(heldPet)
            NS.Fn.ReleaseToPool(pool, heldPet, C.POOL_CAP)
            heldPet = nil
        end
        e = remove(pool)
        if e then
            wipe(e)
        else
            e = {}
        end
        e.order = 0
        heldPet = e
    else
        e = NS.Fn.NewEntry()
    end
    e.unit = unit
    e.name = id.name
    e.nameSecret = NS.Fn.IsSecret(id.name)
    e.class = id.class
    e.isPet = isPet
    e.isPlayer = id.isPlayer and true or false
    e.isTanking = tanking and true or false
    e.status = plainStatus
    e.secret = valuesSecret
    if valuesSecret then
        if scaledSecret then
            e.pct = scaledPct
        elseif type(scaledPct) == "number" then
            e.pct = scaledPct
        elseif rawSecret then
            e.pct = rawPct
        elseif type(rawPct) == "number" then
            e.pct = rawPct
        else
            e.pct = tanking and 100 or 0
        end
        if rawSecret then
            e.rawPct = rawPct
        elseif type(rawPct) == "number" then
            e.rawPct = rawPct
        else
            e.rawPct = e.pct
        end
        if valueSecret then
            e.value = value
        elseif type(value) == "number" then
            e.value = value
        else
            e.value = e.pct
        end
    else
        -- Tanking units report as 100% scaled threat so the bar and warning match
        -- the client's aggro state even when scaledPct briefly lags.
        if e.isTanking then
            e.pct = 100
        elseif type(scaledPct) == "number" then
            e.pct = scaledPct
        elseif type(rawPct) == "number" then
            e.pct = rawPct
        else
            e.pct = 0
        end
        if type(rawPct) == "number" then
            e.rawPct = rawPct
        else
            e.rawPct = e.pct
        end
        e.value = value
    end
    if (DB.showValues or DB.showTPS ~= false) and type(e.value) == "number" and not valuesSecret then
        e.tps = NS.Fn.NoteThreatRate(unit, e.value)
    else
        e.tps = 0
    end
    if isPet then
        local c = COLOR.pet
        e.r, e.g, e.b = c[1], c[2], c[3]
        if NS.Fn.IsSecret(id.iconID) or not id.iconID then
            e.iconID = unit
        else
            e.iconID = id.iconID
        end
        e.petSerial = id.petSerial or petSerial
    else
        e.r, e.g, e.b = NS.Fn.GetClassRGB(id.class)
        e.iconID = nil
        e.petSerial = nil
    end
    if e.isPlayer then
        playerEntry = e
    elseif isPet and (unit == "pet" or id.isOwnPet) then
        petEntry = e
    end
end

function NS.Fn.CollectThreat(mob, playerOnly)
    NS.Fn.ClearData(true)
    if mob == nil or NS.Fn.IsSecret(mob) then
        return
    end
    local okMob, mobExists = pcall(UnitExists, mob)
    if not okMob or NS.Fn.IsSecret(mobExists) or not mobExists then
        return
    end
    local okT, nowT = pcall(GetTime)
    scanTime = (okT and not NS.Fn.IsSecret(nowT) and type(nowT) == "number") and nowT or 0
    local pets = DB.showPets
    -- Always read you and your pet from their own tokens. In a raid the same
    -- unit is also raidN / raidpetN, and UnitIsUnit on that slot can be secret.
    NS.Fn.AddUnit("player", mob, false)
    if pets or (DB.warnEnabled and DB.warnPets ~= false) then
        NS.Fn.AddUnit("pet", mob, true)
    end
    if not playerOnly then
        if rosterMode == "raid" then
            -- Raid unit ids are not always packed into 1..count, so check every slot.
            -- Empty slots stop at UnitExists and never call the threat API.
            for i = 1, 40 do
                NS.Fn.AddUnit(RAID[i], mob, false)
                if pets then
                    NS.Fn.AddUnit(RAIDPET[i], mob, true)
                end
            end
        elseif rosterMode == "party" then
            for i = 1, 4 do
                NS.Fn.AddUnit(PARTY[i], mob, false)
                if pets then
                    NS.Fn.AddUnit(PARTYPET[i], mob, true)
                end
            end
        end
    end
    scanTime = 0
    -- Inject API-derived Pull-Aggro bar (tankThreat * raw / scaled) when non-tanking player has plain values
    if playerEntry and not playerEntry.isTanking and not playerEntry.secret then
        local pRaw = playerEntry.rawPct
        local pScaled = playerEntry.pct
        if canaccessvalue(pRaw) and canaccessvalue(pScaled)
            and type(pRaw) == "number" and pRaw > 0
            and type(pScaled) == "number" and pScaled > 0 then
            local tankVal = 0
            for i = 1, #data do
                local d = data[i]
                if d and d.isTanking and not d.secret and canaccessvalue(d.value) and type(d.value) == "number" and d.value > tankVal then
                    tankVal = d.value
                end
            end
            if tankVal > 0 then
                local pullThreat = tankVal * (pRaw / pScaled)
                if pullThreat > tankVal then
                    local aggro = NS.Fn.NewEntry()
                    aggro.unit = nil
                    aggro.name = "Pull Aggro"
                    aggro.nameSecret = false
                    aggro.class = nil
                    aggro.isPet = false
                    aggro.isPlayer = false
                    aggro.isTanking = false
                    aggro.isPullAggro = true
                    aggro.status = 0
                    aggro.secret = false
                    aggro.value = pullThreat
                    aggro.pct = floor((pullThreat / tankVal) * 100 + 0.5)
                    aggro.rawPct = aggro.pct
                    aggro.tps = 0
                    aggro.r, aggro.g, aggro.b = 0.86, 0.20, 0.18
                    aggro.iconID = nil
                    aggro.petSerial = nil
                end
            end
        end
    end
    if #data > 1 then
        sort(data, NS.Fn.SortData)
    end
end

local TEST_ROSTER = {
    { "Brakkus", "WARRIOR" },
    { "Lightsworn", "PALADIN" },
    { nil, nil },
    { "Frostwhisper", "MAGE" },
    { "Shadowstep", "ROGUE" },
    { "Felbinder", "WARLOCK" },
    { "Arrowstorm", "HUNTER" },
    { "Earthcaller", "SHAMAN" },
    { "Holyhand", "PRIEST" },
}

local TEST_BASE = { 10000, 7200, 9000, 5100, 4200, 3600, 3000, 2400, 1800 }
local TEST_SWING = { 200, 180, 1600, 160, 140, 120, 100, 80, 60 }
local testPhase = 0

function NS.Fn.BuildTestData()
    NS.Fn.ClearData()
    testPhase = testPhase + 0.35
    if not testPlayerName or (canaccessvalue(testPlayerName) and testPlayerName == "You") then
        local playerName
        if UnitName then
            local okName, nameResult = pcall(UnitName, "player")
            if okName then
                playerName = nameResult
            end
        end
        if not canaccessvalue(playerName) or not playerName or playerName == "" or playerName == UNKNOWN then
            testPlayerName = "You"
        else
            testPlayerName = playerName
        end
        local myClass
        if UnitClass then
            local okClass, _, classResult = pcall(UnitClass, "player")
            if okClass then
                myClass = classResult
            end
        end
        if NS.Fn.IsSecret(myClass) then
            myClass = nil
        end
        testPlayerClass = myClass
    end
    local function RowValue(i)
        local base = TEST_BASE[i] or 1500
        local swing = TEST_SWING[i] or 50
        return base + math.sin(testPhase + i) * swing
    end
    local tankValue = RowValue(1)
    for i = 1, #TEST_ROSTER do
        local e = NS.Fn.NewEntry()
        local name, class = TEST_ROSTER[i][1], TEST_ROSTER[i][2]
        local isPlayer = (name == nil)
        if not name then
            name = testPlayerName
            class = testPlayerClass
        end
        local value = RowValue(i)
        if isPlayer and value > tankValue * 0.99 then
            value = tankValue * 0.99
        end
        if value < 0 then
            value = 0
        end
        e.unit = nil
        e.name = name
        e.nameSecret = false
        e.class = class
        e.isPet = false
        e.isPlayer = isPlayer
        e.isTanking = false
        e.secret = false
        e.status = nil
        e.value = value
        e.pct = 0
        e.rawPct = 0
        e.r, e.g, e.b = NS.Fn.GetClassRGB(class)
        e.iconID = nil
        e.petSerial = nil
        if isPlayer then
            playerEntry = e
        end
    end
    if DB.showPets then
        local e = NS.Fn.NewEntry()
        local owner = playerEntry and playerEntry.value or 0
        local hasPet = false
        if UnitExists then
            local exists = UnitExists("pet")
            hasPet = not NS.Fn.IsSecret(exists) and exists and true or false
        end
        e.unit = hasPet and "pet" or nil
        e.name = testPlayerName .. "'s Pet"
        e.nameSecret = false
        e.class = nil
        e.isPet = true
        e.isPlayer = false
        e.isTanking = false
        e.secret = false
        e.status = nil
        e.value = owner * 0.45
        e.pct = 0
        e.rawPct = 0
        local c = COLOR.pet
        e.r, e.g, e.b = c[1], c[2], c[3]
        e.iconID = "testpet"
        e.petSerial = 0
        petEntry = e
    end
    local top = 1
    local topEntry
    for i = 1, #data do
        local e = data[i]
        if e.value > top then
            top = e.value
            topEntry = e
        end
    end
    if not topEntry and data[1] then
        topEntry = data[1]
    end
    for i = 1, #data do
        local e = data[i]
        e.isTanking = (e == topEntry)
        e.pct = min(100, e.value / top * 100)
        e.rawPct = e.pct
        e.tps = floor(e.value * 0.035 + 0.5)
    end
    sort(data, NS.Fn.SortData)
end

----------------------------------------------------------------------
-- Rows
----------------------------------------------------------------------

function NS.Fn.Row_OnEnter(self)
    local e = self.entry
    if not e then
        return
    end
    hoveredRow = self
    if GameTooltip.IsOwned and GameTooltip:IsOwned(self) then
        GameTooltip:ClearLines()
    else
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    end
    local r, g, b = e.r or 1, e.g or 1, e.b or 1
    if NS.Fn.IsSecret(e.name) then
        pcall(GameTooltip.SetText, GameTooltip, e.name, r, g, b)
    else
        GameTooltip:SetText((e.name and e.name ~= "") and e.name or UNKNOWN or "Unknown", r, g, b)
    end
    local function AddTooltipValue(label, value, asPercent)
        if NS.Fn.IsSecret(value) then
            if not pcall(GameTooltip.AddDoubleLine, GameTooltip, label, value, 0.8, 0.8, 0.8, 1, 1, 1) then
                GameTooltip:AddDoubleLine(label, "Hidden", 0.8, 0.8, 0.8, 1, 1, 1)
            end
            return
        end
        local text = asPercent and format("%.1f%%", value or 0) or NS.Fn.FormatValue(value or 0)
        GameTooltip:AddDoubleLine(label, text, 0.8, 0.8, 0.8, 1, 1, 1)
    end
    AddTooltipValue("Threat", e.value, false)
    AddTooltipValue("Aggro %", e.pct, true)
    AddTooltipValue("Of tank", e.rawPct, true)
    if e.isTanking then
        GameTooltip:AddLine("Currently tanking", 1, 0.3, 0.3)
    end
    GameTooltip:Show()
end

function NS.Fn.Row_OnLeave(self)
    if hoveredRow == self then
        hoveredRow = nil
    end
    NS.Fn.HideTooltip()
end

function NS.Fn.BarTexturePath()
    local choice = DB and DB.barTexture
    if choice == "flat" then
        return WHITE
    end
    if choice == "raid" then
        return "Interface\\RaidFrame\\Raid-Bar-Hp-Fill"
    end
    return "Interface\\TargetingFrame\\UI-StatusBar"
end

function NS.Fn.ApplyRowChrome(row)
    if not row or not row.bar then
        return
    end
    local tex = NS.Fn.BarTexturePath()
    if row.barTex ~= tex then
        row.barTex = tex
        row.bar:SetStatusBarTexture(tex)
        row.bar.bg:SetTexture(tex)
        row.cr, row.cg, row.cb = nil, nil, nil
    end
    local size = (DB and DB.fontSize) or 10
    if row.fontSize ~= size then
        row.fontSize = size
        -- GameFontHighlightSmall base, re-sized with a crisp 1px outline.
        row.name:SetFontObject("GameFontHighlightSmall")
        row.value:SetFontObject("GameFontHighlightSmall")
        NS.SetFont(row.name, size, "OUTLINE")
        NS.SetFont(row.value, size, "OUTLINE")
        row.name:SetTextColor(1, 1, 1, 1)
        row.value:SetTextColor(1, 1, 1, 1)
    end
end

function NS.Fn.ApplyAllRowChrome()
    for i = 1, #ui.rows do
        NS.Fn.ApplyRowChrome(ui.rows[i])
    end
end

function NS.Fn.CropIcon(tex, coords)
    if coords then
        local left, right, top, bottom = coords[1], coords[2], coords[3], coords[4]
        local dx = (right - left) * 0.08
        local dy = (bottom - top) * 0.08
        tex:SetTexCoord(left + dx, right - dx, top + dy, bottom - dy)
    else
        tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
end

function NS.Fn.CreateFramedBox(parent)
    local box = {}
    -- 1px black hairline only; the inner fill stays invisible (icon/bar paint over it).
    box.edge = NS.SolidTexture(parent, "BACKGROUND", 0, COLOR.rowEdge)
    box.inner = NS.SolidTexture(parent, "BACKGROUND", 1, { 0, 0, 0, 0 })
    return box
end

function NS.Fn.AnchorFramedBox(box, left, right)
    box.edge:ClearAllPoints()
    box.edge:SetPoint("TOPLEFT", left, "TOPLEFT", 0, 0)
    box.edge:SetPoint("BOTTOMRIGHT", right, "BOTTOMRIGHT", 0, 0)
    box.inner:ClearAllPoints()
    box.inner:SetPoint("TOPLEFT", box.edge, "TOPLEFT", 1, -1)
    box.inner:SetPoint("BOTTOMRIGHT", box.edge, "BOTTOMRIGHT", -1, 1)
end

function NS.Fn.CreateRow(index)
    local row = CreateFrame("Button", nil, ui.body)
    row:EnableMouse(true)
    row:SetScript("OnEnter", NS.Fn.Row_OnEnter)
    row:SetScript("OnLeave", NS.Fn.Row_OnLeave)

    row.iconSlot = CreateFrame("Frame", nil, row)
    row.iconBox = NS.Fn.CreateFramedBox(row.iconSlot)
    NS.Fn.AnchorFramedBox(row.iconBox, row.iconSlot, row.iconSlot)
    row.icon = row.iconSlot:CreateTexture(nil, "ARTWORK")
    row.icon:SetPoint("TOPLEFT", row.iconSlot, "TOPLEFT", 1, -1)
    row.icon:SetPoint("BOTTOMRIGHT", row.iconSlot, "BOTTOMRIGHT", -1, 1)
    row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    -- Flat status bar: no box/border, the fill runs edge to edge.
    row.barSlot = CreateFrame("Frame", nil, row)

    row.bar = CreateFrame("StatusBar", nil, row.barSlot)
    row.bar:SetAllPoints(row.barSlot)
    row.bar:SetMinMaxValues(0, 1)
    row.bar:SetValue(0)

    row.bar.bg = row.bar:CreateTexture(nil, "BACKGROUND")
    row.bar.bg:SetAllPoints()

    row.gloss = row.barSlot:CreateTexture(nil, "ARTWORK", nil, 2)
    row.gloss:SetAllPoints(row.barSlot)
    NS.SetGradient(row.gloss, "VERTICAL", { 0, 0, 0 }, 0.18, { 1, 1, 1 }, 0.08)

    -- 110% (melee) / 130% (ranged) pull-aggro threshold tick line + bar glow warning
    row.pullTick = row.bar:CreateTexture(nil, "OVERLAY", nil, 3)
    row.pullTick:SetTexture(WHITE)
    row.pullTick:SetWidth(2)
    row.pullTick:SetVertexColor(1, 209 / 255, 0, 0.95)
    row.pullTick:Hide()

    row.warnGlow = row.barSlot:CreateTexture(nil, "OVERLAY", nil, 1)
    row.warnGlow:SetTexture(WHITE)
    row.warnGlow:SetBlendMode("ADD")
    row.warnGlow:SetAllPoints(row.barSlot)
    row.warnGlow:SetVertexColor(1, 0.25, 0.20, 0.28)
    row.warnGlow:Hide()
    if row.warnGlow.CreateAnimationGroup then
        local ag = row.warnGlow:CreateAnimationGroup()
        ag:SetLooping("REPEAT")
        local a1 = ag:CreateAnimation("Alpha")
        a1:SetFromAlpha(0.18)
        a1:SetToAlpha(0.58)
        a1:SetDuration(0.45)
        a1:SetOrder(1)
        local a2 = ag:CreateAnimation("Alpha")
        a2:SetFromAlpha(0.58)
        a2:SetToAlpha(0.18)
        a2:SetDuration(0.45)
        a2:SetOrder(2)
        row.warnPulse = ag
    end

    -- Tank Mode subtle inner border (steady gold for solid aggro; flashing amber/red above 85% rival threat)
    row.tankBorder = CreateFrame("Frame", nil, row.barSlot)
    row.tankBorder:SetAllPoints(row.barSlot)
    row.tankBorder:SetFrameLevel(row.bar:GetFrameLevel() + 1)
    row.tankBorderEdges = {}
    local tbTop = row.tankBorder:CreateTexture(nil, "OVERLAY", nil, 4)
    tbTop:SetTexture(WHITE)
    tbTop:SetPoint("TOPLEFT", row.tankBorder, "TOPLEFT", 0, 0)
    tbTop:SetPoint("TOPRIGHT", row.tankBorder, "TOPRIGHT", 0, 0)
    tbTop:SetHeight(1)
    local tbBottom = row.tankBorder:CreateTexture(nil, "OVERLAY", nil, 4)
    tbBottom:SetTexture(WHITE)
    tbBottom:SetPoint("BOTTOMLEFT", row.tankBorder, "BOTTOMLEFT", 0, 0)
    tbBottom:SetPoint("BOTTOMRIGHT", row.tankBorder, "BOTTOMRIGHT", 0, 0)
    tbBottom:SetHeight(1)
    local tbLeft = row.tankBorder:CreateTexture(nil, "OVERLAY", nil, 4)
    tbLeft:SetTexture(WHITE)
    tbLeft:SetPoint("TOPLEFT", row.tankBorder, "TOPLEFT", 0, 0)
    tbLeft:SetPoint("BOTTOMLEFT", row.tankBorder, "BOTTOMLEFT", 0, 0)
    tbLeft:SetWidth(1)
    local tbRight = row.tankBorder:CreateTexture(nil, "OVERLAY", nil, 4)
    tbRight:SetTexture(WHITE)
    tbRight:SetPoint("TOPRIGHT", row.tankBorder, "TOPRIGHT", 0, 0)
    tbRight:SetPoint("BOTTOMRIGHT", row.tankBorder, "BOTTOMRIGHT", 0, 0)
    tbRight:SetWidth(1)
    row.tankBorderEdges[1] = tbTop
    row.tankBorderEdges[2] = tbBottom
    row.tankBorderEdges[3] = tbLeft
    row.tankBorderEdges[4] = tbRight
    if row.tankBorder.CreateAnimationGroup then
        local tag = row.tankBorder:CreateAnimationGroup()
        tag:SetLooping("REPEAT")
        local ta1 = tag:CreateAnimation("Alpha")
        ta1:SetFromAlpha(0.28)
        ta1:SetToAlpha(1.0)
        ta1:SetDuration(0.42)
        ta1:SetOrder(1)
        local ta2 = tag:CreateAnimation("Alpha")
        ta2:SetFromAlpha(1.0)
        ta2:SetToAlpha(0.28)
        ta2:SetDuration(0.42)
        ta2:SetOrder(2)
        row.tankBorderPulse = tag
    end
    row.tankBorder:Hide()

    row.textLayer = CreateFrame("Frame", nil, row.barSlot)
    row.textLayer:SetAllPoints(row.barSlot)
    row.textLayer:SetFrameLevel(row.bar:GetFrameLevel() + 2)

    row.tankShield = row.textLayer:CreateTexture(nil, "OVERLAY", nil, 2)
    row.tankShield:SetTexture("Interface\\GroupFrame\\UI-Group-MainTankIcon")
    row.tankShield:SetSize(11, 11)
    row.tankShield:SetPoint("LEFT", row.barSlot, "LEFT", 3, 0)
    row.tankShield:Hide()

    row.name = row.textLayer:CreateFontString(nil, "OVERLAY")
    row.name:SetJustifyH("LEFT")
    row.name:SetWordWrap(false)

    row.value = row.textLayer:CreateFontString(nil, "OVERLAY")
    row.value:SetJustifyH("RIGHT")
    row.value:SetWordWrap(false)

    row.name:SetPoint("LEFT", row.barSlot, "LEFT", 4, 0)
    row.name:SetPoint("RIGHT", row.value, "LEFT", -4, 0)
    row.value:SetPoint("RIGHT", row.barSlot, "RIGHT", -3, 0)

    NS.Fn.ApplyRowChrome(row)
    row:Hide()
    ui.rows[index] = row
    return row
end

function NS.Fn.LayoutRow(row, index)
    local h, sp = DB.barHeight, DB.barSpacing
    local icons = DB.showIcons and true or false
    local growth = DB.barGrowth == "up" and "up" or "down"
    if row.layoutH ~= h or row.layoutSp ~= sp or row.layoutIndex ~= index or row.layoutGrowth ~= growth then
        row:ClearAllPoints()
        if growth == "up" then
            row:SetPoint("BOTTOMLEFT", ui.body, "BOTTOMLEFT", 0, (index - 1) * (h + sp))
        else
            row:SetPoint("TOPLEFT", ui.body, "TOPLEFT", 0, -(index - 1) * (h + sp))
        end
        row:SetPoint("RIGHT", ui.body, "RIGHT", 0, 0)
        row:SetHeight(h)
        row.layoutH = h
        row.layoutSp = sp
        row.layoutIndex = index
        row.layoutGrowth = growth
        row.layoutIcons = nil
    end
    if row.layoutIcons ~= icons or row.iconSize ~= h then
        row.iconSlot:ClearAllPoints()
        row.barSlot:ClearAllPoints()
        if icons then
            row.iconSlot:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
            row.iconSlot:SetSize(h, h)
            row.iconSlot:Show()
            row.barSlot:SetPoint("TOPLEFT", row.iconSlot, "TOPRIGHT", 0, 0)
        else
            row.iconSlot:Hide()
            row.barSlot:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
        end
        row.barSlot:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, 0)
        row.layoutIcons = icons
        row.iconSize = h
    end
end

---@return number?
function NS.Fn.SafeNum(v, fallback)
    if NS.Fn.IsSecret(v) or type(v) ~= "number" then
        return fallback
    end
    return v
end

function NS.Fn.LayoutRows()
    if not ui.body or DB.minimized then
        return
    end
    local h, sp = DB.barHeight, DB.barSpacing
    local icons = DB.showIcons and true or false
    local growth = DB.barGrowth == "up" and "up" or "down"
    local bodyH = NS.Fn.SafeNum(ui.body:GetHeight(), 0)
    local denom = h + sp
    if denom < 1 then
        denom = 1
    end
    local n = floor((bodyH + sp) / denom)
    if n < 1 then
        n = 1
    elseif n > C.MAX_ROWS then
        n = C.MAX_ROWS
    end
    if ui.layoutH == h and ui.layoutSp == sp and ui.layoutIcons == icons and ui.layoutGrowth == growth and ui.numRows == n then
        return
    end
    ui.numRows = n
    ui.layoutH = h
    ui.layoutSp = sp
    ui.layoutIcons = icons
    ui.layoutGrowth = growth
    for i = 1, n do
        NS.Fn.LayoutRow(ui.rows[i] or NS.Fn.CreateRow(i), i)
    end
    for i = n + 1, #ui.rows do
        local row = ui.rows[i]
        if row:IsShown() then
            row:Hide()
        end
    end
end

function NS.Fn.SetRowIcon(row, e)
    if not DB.showIcons then
        return
    end
    if e.isPet then
        local key = e.unit or "pet"
        if e.iconID and not NS.Fn.IsSecret(e.iconID) then
            key = e.iconID
        end
        local vis = false
        if e.unit and SetPortraitTexture then
            if UnitIsVisible then
                local okVis, v = pcall(UnitIsVisible, e.unit)
                vis = okVis and not NS.Fn.IsSecret(v) and v and true or false
            elseif UnitExists then
                local okExists, exists = pcall(UnitExists, e.unit)
                vis = okExists and not NS.Fn.IsSecret(exists) and exists and true or false
            end
        end
        if row.iconPet ~= key or row.iconPetSerial ~= e.petSerial or (vis and not row.iconPetVis) then
            local drawn = false
            if vis then
                drawn = pcall(SetPortraitTexture, row.icon, e.unit)
            end
            if drawn then
                row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            else
                row.icon:SetTexture("Interface\\Icons\\Ability_Hunter_BeastCall")
                row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            end
            row.iconPet = key
            row.iconPetSerial = e.petSerial
            row.iconPetVis = drawn
            row.iconClass = nil
        end
        return
    end
    local classKey = false
    if not NS.Fn.IsSecret(e.class) then
        classKey = e.class or false
    end
    if row.iconClass ~= classKey then
        local coords = classKey and ((CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[classKey]) or NS.Data.CLASS_COORDS[classKey])
        if coords then
            row.icon:SetTexture(NS.Data.CLASS_TEXTURE)
            NS.Fn.CropIcon(row.icon, coords)
        else
            row.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
            row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        end
        row.iconClass = classKey
        row.iconPet = nil
        row.iconPetVis = nil
    end
end

function NS.Fn.PaintSecretText(fs, showValues, value, pct)
    local plainPct = (not NS.Fn.IsSecret(pct) and type(pct) == "number") and floor(pct + 0.5) or nil
    if showValues and NS.Fn.IsNumberLike(value) and NS.Fn.IsNumberLike(pct) then
        local abbr = _G.AbbreviateNumbers
        local abbrVal = nil
        if type(abbr) == "function" then
            local okA, resA = pcall(abbr, value)
            if okA and resA ~= nil then
                abbrVal = resA
            end
        end
        if plainPct then
            if abbrVal ~= nil and pcall(fs.SetFormattedText, fs, "%s (%d%%)", abbrVal, plainPct) then
                return
            end
            if pcall(fs.SetFormattedText, fs, "%.0f (%d%%)", value, plainPct) then
                return
            end
            if pcall(fs.SetFormattedText, fs, "%s (%d%%)", value, plainPct) then
                return
            end
        end
        if abbrVal ~= nil and pcall(fs.SetFormattedText, fs, "%s (%.0f%%)", abbrVal, pct) then
            return
        end
        if pcall(fs.SetFormattedText, fs, "%.0f (%.0f%%)", value, pct) then
            return
        end
        if pcall(fs.SetFormattedText, fs, "%s (%s%%)", value, pct) then
            return
        end
    end
    if plainPct then
        fs:SetText(PCT_TEXT[plainPct] or (tostring(plainPct) .. "%"))
        return
    end
    if NS.Fn.IsNumberLike(pct) and pcall(fs.SetFormattedText, fs, "%.0f%%", pct) then
        return
    end
    if NS.Fn.IsNumberLike(pct) and pcall(fs.SetFormattedText, fs, "%s%%", pct) then
        return
    end
    if NS.Fn.IsNumberLike(pct) then
        pcall(fs.SetText, fs, pct)
    end
end

NS.Data.RANGED_CLASSES = {
    HUNTER = true,
    MAGE = true,
    PRIEST = true,
    WARLOCK = true,
}

function NS.Fn.GetPullThreshold()
    local mode = DB and DB.pullThresholdMode
    if mode == "melee" then
        return 1.10
    end
    if mode == "ranged" then
        return 1.30
    end
    local pClass
    if UnitClass then
        local okC, _, cls = pcall(UnitClass, "player")
        if okC and not NS.Fn.IsSecret(cls) and type(cls) == "string" then
            pClass = cls
        end
    end
    if pClass and NS.Data.RANGED_CLASSES[pClass] then
        return 1.30
    end
    if pClass == "DRUID" or pClass == "SHAMAN" then
        local mob = NS.Fn.GetMobUnit and NS.Fn.GetMobUnit()
        if mob and CheckInteractDistance then
            local okR, near = pcall(CheckInteractDistance, mob, 3)
            if okR and not NS.Fn.IsSecret(near) and near == false then
                return 1.30
            end
        end
    end
    return 1.10
end

function NS.Fn.SetRowGlow(row, mode)
    if not row or not row.warnGlow then
        return
    end
    if row.glowMode == mode then
        return
    end
    row.glowMode = mode
    if mode == "hot" then
        row.warnGlow:SetVertexColor(1, 0.22, 0.18, 0.34)
        row.warnGlow:Show()
        if row.warnPulse and not row.warnPulse:IsPlaying() then
            row.warnPulse:Play()
        end
    elseif mode == "warm" then
        row.warnGlow:SetVertexColor(1, 209 / 255, 0, 0.24)
        row.warnGlow:Show()
        if row.warnPulse and row.warnPulse:IsPlaying() then
            row.warnPulse:Stop()
        end
        row.warnGlow:SetAlpha(1)
    else
        if row.warnPulse and row.warnPulse:IsPlaying() then
            row.warnPulse:Stop()
        end
        row.warnGlow:Hide()
    end
end

function NS.Fn.SetRowTankIndicator(row, state, showShield)
    if not row or not row.tankBorder then
        return
    end
    local wantShield = (state ~= nil) and (showShield and true or false)
    if row.tankIndState == state and row.tankShieldShown == wantShield then
        return
    end
    row.tankIndState = state
    if row.tankShieldShown ~= wantShield then
        row.tankShieldShown = wantShield
        if row.tankShield then
            row.tankShield:SetShown(wantShield)
        end
        if row.name and row.barSlot then
            row.name:ClearAllPoints()
            row.name:SetPoint("LEFT", row.barSlot, "LEFT", wantShield and 17 or 4, 0)
            row.name:SetPoint("RIGHT", row.value, "LEFT", -4, 0)
        end
    end
    if not state then
        if row.tankBorderPulse and row.tankBorderPulse:IsPlaying() then
            row.tankBorderPulse:Stop()
        end
        row.tankBorder:Hide()
        return
    end
    local r, g, b, a, thick, flash
    if state == "red" then
        local c = COLOR.tankRed
        r, g, b, a, thick, flash = c[1], c[2], c[3], 1.0, 2, true
        if row.tankShield and wantShield then
            row.tankShield:SetVertexColor(1, 0.35, 0.30, 1)
        end
    elseif state == "amber" then
        local c = COLOR.tankAmber
        r, g, b, a, thick, flash = c[1], c[2], c[3], 0.96, 2, true
        if row.tankShield and wantShield then
            row.tankShield:SetVertexColor(1, 0.80, 0.22, 1)
        end
    else
        local c = COLOR.tankSafeBorder
        r, g, b, a, thick, flash = c[1], c[2], c[3], c[4] or 0.62, 1, false
        if row.tankShield and wantShield then
            row.tankShield:SetVertexColor(1, 0.92, 0.55, 0.95)
        end
    end
    local edges = row.tankBorderEdges
    if edges then
        edges[1]:SetHeight(thick)
        edges[2]:SetHeight(thick)
        edges[3]:SetWidth(thick)
        edges[4]:SetWidth(thick)
        for idx = 1, 4 do
            edges[idx]:SetVertexColor(r, g, b, a)
        end
    end
    row.tankBorder:Show()
    if flash then
        if row.tankBorderPulse and not row.tankBorderPulse:IsPlaying() then
            row.tankBorderPulse:Play()
        end
    else
        if row.tankBorderPulse and row.tankBorderPulse:IsPlaying() then
            row.tankBorderPulse:Stop()
        end
        row.tankBorder:SetAlpha(1)
    end
end

function NS.Fn.Render()
    if not ui.body or not ui.frame or not ui.frame:IsShown() or DB.minimized then
        return
    end
    NS.Fn.LayoutRows()
    local top = 0
    local tankThreat = 0
    for i = 1, #data do
        local entry = data[i]
        if entry and not entry.secret and not NS.Fn.IsSecret(entry.value) and type(entry.value) == "number" then
            if entry.value > top then
                top = entry.value
            end
            if entry.isTanking and entry.value > tankThreat then
                tankThreat = entry.value
            end
        end
    end
    if tankThreat <= 0 then
        tankThreat = top
    end
    local actingTank = NS.Fn.ActingAsTank()
    local pullMult = NS.Fn.GetPullThreshold()
    local showPullTick = (not actingTank) and (DB.showPullTick ~= false)
    local tankHighlight = actingTank and (DB.tankModeHighlight ~= false)
    local tankFillOverride = tankHighlight and (DB.tankModeFillOverride == true)
    local barMax = top > 0 and top or 100
    if showPullTick and tankThreat > 0 then
        -- Leave slight 5% headroom past 110% / 130% pull line so the tick sits crisply inside the bar.
        local scaledMax = tankThreat * (pullMult + 0.05)
        if scaledMax > barMax then
            barMax = scaledMax
        end
    end

    -- Tank Mode lead calculation: highest rival threat relative to your threat (>85% amber, >=95% or lost aggro red)
    local tankState = nil
    if tankHighlight and playerEntry then
        local lostAggro = not playerEntry.isTanking
        local maxRivalRatio = 0
        local rawPVal = playerEntry.value
        local pVal
        if not playerEntry.secret and not NS.Fn.IsSecret(rawPVal) and type(rawPVal) == "number" and rawPVal > 0 then
            pVal = rawPVal
        end
        for i = 1, #data do
            local other = data[i]
            if other and other ~= playerEntry and other ~= petEntry and not other.isPullAggro then
                if other.isTanking then
                    lostAggro = true
                end
                if pVal and not other.secret and not NS.Fn.IsSecret(other.value) and type(other.value) == "number" then
                    local ratio = other.value / pVal
                    if ratio > maxRivalRatio then
                        maxRivalRatio = ratio
                    end
                elseif not other.secret then
                    local opct = NS.Fn.PlainPct(other)
                    if opct and (opct / 100) > maxRivalRatio then
                        maxRivalRatio = opct / 100
                    end
                elseif (other.status or 0) >= 1 and maxRivalRatio < 0.90 then
                    maxRivalRatio = 0.90
                end
            end
        end
        if playerEntry.secret and canaccessvalue(playerEntry.status) and playerEntry.status == 2 and maxRivalRatio < 0.88 then
            maxRivalRatio = 0.88
        end
        if lostAggro or maxRivalRatio >= 0.95 then
            tankState = "red"
        elseif maxRivalRatio > 0.85 then
            tankState = "amber"
        else
            tankState = "safe"
        end
    end

    local showValues = DB.showValues and true or false
    local showTPS = DB.showTPS ~= false
    local useClassColors = DB.classColors ~= false
    local warnThreshold = DB.warnThreshold or 90
    local n = ui.numRows
    -- Pin local player to bottom visible row if ranked outside top N (20-40m raids)
    local pinnedPlayerRank = nil
    if playerEntry and n > 0 and #data > n then
        for idx = n + 1, #data do
            if data[idx] == playerEntry then
                pinnedPlayerRank = idx
                break
            end
        end
    end
    for i = 1, n do
        local row = ui.rows[i]
        local rankNum = i
        local e = data[i]
        if pinnedPlayerRank and i == n then
            e = playerEntry
            rankNum = pinnedPlayerRank
        end
        if row and e then
            local nameChanged = false
            local r, g, b
            local glowMode = nil
            local rowTankState = nil
            if e.isPullAggro then
                r, g, b = e.r or 0.86, e.g or 0.20, e.b or 0.18
            elseif tankHighlight and e.isPlayer and tankState then
                rowTankState = tankState
            end
            if e.isPullAggro then
                -- Keep synthetic Pull Aggro bar crisp crimson
            elseif tankFillOverride and e.isPlayer and tankState then
                if tankState == "safe" then
                    r, g, b = COLOR.tankSafe[1], COLOR.tankSafe[2], COLOR.tankSafe[3]
                elseif tankState == "amber" then
                    r, g, b = COLOR.tankAmber[1], COLOR.tankAmber[2], COLOR.tankAmber[3]
                    glowMode = "warm"
                else
                    r, g, b = COLOR.tankRed[1], COLOR.tankRed[2], COLOR.tankRed[3]
                    glowMode = "hot"
                end
            elseif e.isPet then
                r, g, b = e.r or 0.35, e.g or 0.75, e.b or 0.35
            elseif useClassColors then
                r, g, b = e.r or 0.6, e.g or 0.6, e.b or 0.6
            else
                local pct = NS.Fn.PlainPct(e)
                if e.isTanking then
                    r, g, b = 0.85, 0.22, 0.20
                elseif pct and pct >= warnThreshold then
                    r, g, b = 0.95, 0.55, 0.12
                elseif e.isPlayer then
                    r, g, b = 0.92, 0.76, 0.24
                else
                    r, g, b = 0.42, 0.58, 0.78
                end
            end
            if row.cr ~= r or row.cg ~= g or row.cb ~= b then
                row.cr, row.cg, row.cb = r, g, b
                row.bar:SetStatusBarColor(r * C.BAR_FILL, g * C.BAR_FILL, b * C.BAR_FILL, 1)
                row.bar.bg:SetVertexColor(r * C.BAR_BACK, g * C.BAR_BACK, b * C.BAR_BACK, 1)
            end

            -- Non-tank pull-aggro glow warning (works for both plain and secret threat values)
            if not actingTank and DB.warnEnabled and DB.warnVisual ~= false and not e.isTanking and (e.isPlayer or (DB.warnPets ~= false and e == petEntry)) then
                if e.secret then
                    if e.status == 1 then
                        glowMode = "hot"
                    end
                else
                    local pct = NS.Fn.PlainPct(e) or 0
                    local pullRatio = (tankThreat > 0 and type(e.value) == "number") and (e.value / (tankThreat * pullMult)) or (pct / 100)
                    if pct >= warnThreshold or pullRatio >= 0.92 then
                        glowMode = "hot"
                    elseif pct >= (warnThreshold - 15) or pullRatio >= 0.78 then
                        glowMode = "warm"
                    end
                end
            end
            NS.Fn.SetRowGlow(row, glowMode)
            NS.Fn.SetRowTankIndicator(row, rowTankState, e.isTanking)

            -- Position 110% (melee) / 130% (ranged) pull-aggro tick line on the bar
            if row.pullTick then
                if showPullTick and not e.isTanking then
                    local barW = NS.Fn.SafeNum(row.bar:GetWidth(), 0)
                    local frac
                    if e.secret then
                        frac = 0.95
                    elseif tankThreat > 0 and barMax > 0 then
                        frac = (tankThreat * pullMult) / barMax
                    end
                    if frac and barW > 12 and frac > 0.05 and frac <= 1.0 then
                        local tickX = floor(barW * frac + 0.5)
                        if row.lastTickX ~= tickX then
                            row.lastTickX = tickX
                            row.pullTick:ClearAllPoints()
                            row.pullTick:SetPoint("TOP", row.bar, "TOPLEFT", tickX, 0)
                            row.pullTick:SetPoint("BOTTOM", row.bar, "BOTTOMLEFT", tickX, 0)
                        end
                        if glowMode == "hot" then
                            row.pullTick:SetVertexColor(1, 0.25, 0.20, 1)
                        else
                            row.pullTick:SetVertexColor(1, 209 / 255, 0, 0.92)
                        end
                        row.pullTick:Show()
                    else
                        row.pullTick:Hide()
                    end
                else
                    row.pullTick:Hide()
                end
            end
            if e.secret then
                if not row.secretMode then
                    row.secretMode = true
                    row.maxThreat = nil
                    row.barValue = nil
                    row.pctInt = nil
                    row.rawValue = nil
                    row.valueText = nil
                    row.unitName = nil
                    row.bar:SetMinMaxValues(0, 100)
                end
                if NS.Fn.IsNumberLike(e.pct) then
                    pcall(row.bar.SetValue, row.bar, e.pct)
                end
                if NS.Fn.IsSecret(e.name) or row.rank ~= rankNum or row.unitName ~= e.name then
                    row.rank = rankNum
                    nameChanged = true
                    if NS.Fn.IsSecret(e.name) then
                        row.unitName = nil
                        if not pcall(row.name.SetFormattedText, row.name, "%d. %s", rankNum, e.name) then
                            pcall(row.name.SetText, row.name, e.name)
                        end
                    else
                        row.unitName = e.name
                        row.name:SetFormattedText("%d. %s", rankNum, e.name or "")
                    end
                end
                NS.Fn.PaintSecretText(row.value, showValues, e.value, e.pct)
            else
                if row.secretMode then
                    row.secretMode = false
                    row.maxThreat = nil
                    row.barValue = nil
                    row.pctInt = nil
                    row.rawValue = nil
                    row.valueText = nil
                    row.unitName = nil
                end
                local maxChanged = row.maxThreat ~= barMax
                if maxChanged then
                    row.maxThreat = barMax
                    -- Never feed StatusBar a zero max (stuck / NaN fill).
                    row.bar:SetMinMaxValues(0, barMax > 0 and barMax or 100)
                end
                local fillVal
                if top > 0 and type(e.value) == "number" then
                    fillVal = e.value
                elseif type(e.pct) == "number" then
                    fillVal = e.pct
                else
                    fillVal = e.isTanking and 100 or 0
                end
                if maxChanged or row.barValue ~= fillVal then
                    row.barValue = fillVal
                    row.bar:SetValue(fillVal)
                end
                if NS.Fn.IsSecret(e.name) then
                    row.rank = rankNum
                    row.unitName = nil
                    nameChanged = true
                    if not pcall(row.name.SetFormattedText, row.name, "%d. %s", rankNum, e.name) then
                        pcall(row.name.SetText, row.name, e.name)
                    end
                elseif e.isPullAggro then
                    if row.rank ~= 0 or row.unitName ~= e.name then
                        row.rank = 0
                        row.unitName = e.name
                        row.name:SetText(e.name or "Pull Aggro")
                        nameChanged = true
                    end
                elseif row.rank ~= rankNum or row.unitName ~= e.name then
                    row.rank = rankNum
                    row.unitName = e.name
                    row.name:SetFormattedText("%d. %s", rankNum, e.name or "")
                    nameChanged = true
                end
                local plainPct = (type(e.pct) == "number") and e.pct or 0
                local pctInt = floor(plainPct + 0.5)
                local qVal = showValues and NS.Fn.QuantizeValue(e.value) or nil
                local qTps = showTPS and NS.Fn.QuantizeValue(e.tps or 0) or nil
                if row.pctInt ~= pctInt or row.valueMode ~= showValues or row.tpsMode ~= showTPS or (showValues and row.rawValue ~= qVal) or (showTPS and row.rawTps ~= qTps) then
                    local pctText = PCT_TEXT[pctInt] or (tostring(pctInt) .. "%")
                    row.pctInt = pctInt
                    row.rawValue = qVal
                    row.rawTps = qTps
                    row.valueMode = showValues
                    row.tpsMode = showTPS
                    if showValues and showTPS then
                        row.value:SetFormattedText("%s (%s) %s", NS.Fn.FormatValue(e.value), NS.Fn.FormatValue(e.tps or 0), pctText)
                    elseif showValues then
                        row.value:SetFormattedText("%s %s", NS.Fn.FormatValue(e.value), pctText)
                    elseif showTPS then
                        row.value:SetFormattedText("(%s) %s", NS.Fn.FormatValue(e.tps or 0), pctText)
                    else
                        row.value:SetText(pctText)
                    end
                    row.valueText = pctText
                end
            end
            NS.Fn.SetRowIcon(row, e)
            row.entry = e
            if not row:IsShown() then
                row:Show()
            end
            if e.secret then
                if hoveredRow == row then
                    NS.Fn.Row_OnEnter(row)
                end
            elseif hoveredRow == row and (nameChanged or row.tipValue ~= e.value or row.tipPct ~= e.pct or row.tipRaw ~= e.rawPct or row.tipTank ~= e.isTanking) then
                row.tipValue, row.tipPct, row.tipRaw, row.tipTank = e.value, e.pct, e.rawPct, e.isTanking
                NS.Fn.Row_OnEnter(row)
            else
                row.tipValue, row.tipPct, row.tipRaw, row.tipTank = e.value, e.pct, e.rawPct, e.isTanking
            end
        elseif row then
            row.entry = nil
            NS.Fn.SetRowGlow(row, nil)
            NS.Fn.SetRowTankIndicator(row, nil, false)
            if row.pullTick then
                row.pullTick:Hide()
            end
            if hoveredRow == row then
                hoveredRow = nil
                NS.Fn.HideTooltip()
            end
            if row:IsShown() then
                row:Hide()
            end
        end
    end
    for i = n + 1, #ui.rows do
        local row = ui.rows[i]
        if row:IsShown() then
            row.entry = nil
            NS.Fn.SetRowGlow(row, nil)
            NS.Fn.SetRowTankIndicator(row, nil, false)
            if row.pullTick then
                row.pullTick:Hide()
            end
            if hoveredRow == row then
                hoveredRow = nil
                NS.Fn.HideTooltip()
            end
            row:Hide()
        end
    end
end

----------------------------------------------------------------------
-- Window state
----------------------------------------------------------------------

-- Always stored as the window's top-left corner so minimizing collapses upward.
function NS.Fn.SavePosition()
    if _G.XiusCore.Mover:Defer("threatSave", NS.Fn.SavePosition) then return end
    local f = ui.frame
    local left, top = NS.Fn.SafeNum(f:GetLeft()), NS.Fn.SafeNum(f:GetTop())
    if not left or not top then
        return
    end
    DB.point = { "TOPLEFT", "BOTTOMLEFT", left, top }
    if f.SetDontSavePosition then
        pcall(f.SetDontSavePosition, f, true)
    end
    if f.SetUserPlaced then
        pcall(f.SetUserPlaced, f, false)
    end
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
    _G.XiusCore.Mover:CapturePosition("threat")
end

function NS.Fn.RestorePosition()
    if _G.XiusCore.Mover:Defer("threatRestore", NS.Fn.RestorePosition) then return end
    local f = ui.frame
    if f.SetDontSavePosition then
        pcall(f.SetDontSavePosition, f, true)
    end
    if f.SetUserPlaced then
        pcall(f.SetUserPlaced, f, false)
    end
    local p = DB.point
    f:SetSize(DB.width, DB.height)
    f:ClearAllPoints()
    f:SetPoint(p[1] or "CENTER", UIParent, p[2] or "CENTER", p[3] or 0, p[4] or 0)
    _G.XiusCore.Mover:CapturePosition("threat")
end

function NS.Fn.ShouldShow()
    if DB.hidden then
        return false
    end
    if testMode then
        return true
    end
    if not NS.Fn.IsRosterAllowed() then
        return false
    end
    if DB.hideOutOfCombat and not inCombat then
        return false
    end
    if DB.hideWhileResting and not inCombat and NS.Fn.PlayerIsResting() then
        return false
    end
    if DB.onlyWithThreat and #data == 0 then
        return false
    end
    return true
end

function NS.UpdateVisibility()
    if not ui.frame then
        return
    end
    local frame = ui.frame
    if NS.Fn.ShouldShow() then
        if not frame:IsShown() then
            frame:Show()
        end
    else
        if frame:IsShown() then
            frame:Hide()
        end
        if ui.menu and ui.menu:IsShown() then
            ui.menu:Hide()
        end
    end
end

function NS.Fn.IsTopLeftAnchored(f)
    local point, relativeTo, relativePoint = f:GetPoint(1)
    if point ~= "TOPLEFT" or relativePoint ~= "BOTTOMLEFT" then
        return false
    end
    if relativeTo == nil or relativeTo == UIParent then
        return true
    end
    return relativeTo.GetName and relativeTo:GetName() == "UIParent"
end

-- Re-anchor once so minimize collapses upward. Repeating this on every
-- settings change walks the window because GetLeft/GetTop shift with scale.
function NS.Fn.EnsureTopLeftAnchor()
    local f = ui.frame
    if NS.Fn.IsTopLeftAnchored(f) then
        return
    end
    NS.Fn.SavePosition()
end

function NS.Fn.UpdateGrip()
    local show = not DB.locked and not DB.minimized
    if show then
        if not ui.grip:IsShown() then
            ui.grip:Show()
        end
    elseif ui.grip:IsShown() then
        ui.grip:Hide()
    end
end

function NS.Fn.ApplyMinimized()
    local f = ui.frame
    NS.Fn.EnsureTopLeftAnchor()
    local btn = ui.minimizeBtn
    local minimized = DB.minimized and true or false
    if ui.minState ~= minimized then
        ui.minState = minimized
        if minimized then
            ui.body:Hide()
            if f.bgTex then f.bgTex:Hide() end
        else
            ui.body:Show()
            if f.bgTex then f.bgTex:Show() end
        end
        if NS.SetMinimizeButtonAtlas then
            NS.SetMinimizeButtonAtlas(btn, minimized)
        end
    end
    local wantH = minimized and C.FRAME_CHROME or DB.height
    local curH = NS.Fn.SafeNum(f:GetHeight(), 0)
    if abs(curH - wantH) > 0.5 then
        f:SetHeight(wantH)
    end
    NS.Fn.UpdateGrip()
end

function NS.Fn.UpdateModeButton()
    if not ui.modeBtn then
        return
    end
    local letter = DB.mode == "focus" and "F" or "T"
    if ui.modeLetter ~= letter then
        ui.modeLetter = letter
        ui.modeBtn.icon:SetText(letter)
        ui.modeBtn.icon:SetTextColor(1, 209 / 255, 0, 1)
    end
end

function NS.Fn.SetTargetLabel(text)
    if ui.targetLabel ~= text then
        ui.targetLabel = text
        ui.targetText:SetText(text)
    end
end

function NS.ApplySettings(reanchor)
    if _G.XiusCore.Mover:Defer("threatSettings", function() NS.ApplySettings(reanchor) end) then return end
    if not ui.frame then
        return
    end
    if NS.BindCoreDB then
        DB = NS.BindCoreDB()
        NS.db = DB
    end
    if NS.EnsureDefaults then
        NS.EnsureDefaults(DB)
    end
    NS.Fn.SanitizeDB()
    local f = ui.frame
    ui.applying = true
    if reanchor == true and NS.Fn.RestorePosition then
        NS.Fn.RestorePosition()
    end
    if ui.appliedScale ~= DB.scale then
        local prevScale = ui.appliedScale
        f:SetScale(DB.scale)
        ui.appliedScale = DB.scale
        if prevScale and prevScale > 0 and NS.Fn.IsTopLeftAnchored(f) and type(DB.point) == "table" and type(DB.point[3]) == "number" and type(DB.point[4]) == "number" then
            local ratio = prevScale / DB.scale
            local newX = DB.point[3] * ratio
            local newY = DB.point[4] * ratio
            DB.point[3] = newX
            DB.point[4] = newY
            f:ClearAllPoints()
            f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", newX, newY)
        end
    end
    NS.SetWindowAlpha(f, DB.bgAlpha)
    local curW = NS.Fn.SafeNum(f:GetWidth(), 0)
    if abs(curW - DB.width) > 0.5 then
        f:SetWidth(DB.width)
    end
    NS.Fn.ApplyMinimized()
    ui.applying = false
    NS.Fn.UpdateModeButton()
    NS.Fn.ApplyAllRowChrome()
    if DB.minimized then
        ui.layoutH = nil
    else
        NS.Fn.LayoutRows()
    end
    if ui.menu and ui.appliedMenuScale ~= DB.scale then
        ui.menu:SetScale(DB.scale)
        ui.appliedMenuScale = DB.scale
    end
    if NS.ApplyAbilityThreatSettings then
        NS.ApplyAbilityThreatSettings()
    end
    -- Pets and visibility rules need a fresh scan. Sliders that only change
    -- the look (scale, opacity, bar size) do not.
    local sortBits = (DB.sortOrder == "asc" and 256) or (DB.sortOrder == "tank" and 512) or 0
    local sig = (DB.showPets and 1 or 0)
        + (DB.warnPets ~= false and 2 or 0)
        + (DB.onlyWithThreat and 4 or 0)
        + (DB.hideOutOfCombat and 8 or 0)
        + (DB.showSolo ~= false and 16 or 0)
        + (DB.showParty ~= false and 32 or 0)
        + (DB.showRaid ~= false and 64 or 0)
        + (DB.showTPS ~= false and 128 or 0)
        + (DB.hideWhileResting and 1024 or 0)
        + sortBits
    if ui.settingsSig ~= sig then
        ui.settingsSig = sig
        NS.Update()
        return
    end
    NS.UpdateVisibility()
    NS.Fn.CheckWarning()
    if f:IsShown() and not DB.minimized then
        NS.Fn.Render()
    end
    NS.Fn.SyncDriver()
end

function NS.SetMode(mode)
    local newMode = (mode == "focus") and "focus" or "target"
    if DB.mode == newMode then
        NS.Fn.UpdateModeButton()
        return
    end
    DB.mode = newMode
    NS.Fn.UpdateModeButton()
    NS.Update()
end

function NS.SetLocked(locked)
    DB.locked = locked and true or false
    local core = _G.XiusCore
    if core and core.NoteLock then
        core:NoteLock("threat", DB.locked)
    end
    NS.Fn.UpdateGrip()
    if NS.RefreshOptions then
        NS.RefreshOptions()
    end
end

function NS.ToggleLock()
    NS.SetLocked(not DB.locked)
    NS.Print(DB.locked and "Window locked." or "Window unlocked.")
end

function NS.ToggleMinimized()
    DB.minimized = not DB.minimized
    ui.layoutH = nil
    ui.applying = true
    NS.Fn.ApplyMinimized()
    ui.applying = false
    if not DB.minimized then
        NS.Fn.LayoutRows()
        NS.Fn.Render()
    end
end

function NS.SetHidden(hidden)
    DB.hidden = hidden and true or false
    if DB.hidden then
        local combat = NS.Fn.PlayerInCombat()
        if combat ~= nil then
            inCombat = combat
        end
        NS.UpdateVisibility()
        NS.Fn.SyncDriver()
        if NS.RefreshOptions then
            NS.RefreshOptions()
        end
        NS.Print("Window hidden. Use /xthreat show or the settings window to show it again.")
    else
        NS.Update()
        if NS.RefreshOptions then
            NS.RefreshOptions()
        end
        if not ui.frame:IsShown() then
            NS.Print("Window enabled, but one of your settings is hiding it right now (combat, group or threat). Type /xthreat to change that.")
        end
    end
end

function NS.SetTestMode(on)
    testMode = on and true or false
    testPhase = 0
    if testMode then
        DB.hidden = false
    else
        NS.Fn.ClearData()
        testPlayerName = nil
        testPlayerClass = nil
    end
    if NS.RefreshOptions then
        NS.RefreshOptions()
    end
    NS.Update()
end

function NS.ToggleTestMode()
    NS.SetTestMode(not testMode)
end

function NS.IsTestMode()
    return testMode
end

function NS.ResetPosition()
    NS.ResetLayout()
    NS.Fn.RestorePosition()
    NS.ApplySettings()
    if NS.RefreshOptions then
        NS.RefreshOptions()
    end
    NS.Print("Window position and size reset.")
end

function NS.ResetAllSettings()
    if NS.ResetDefaults then
        NS.ResetDefaults()
    end
    NS.Fn.SanitizeDB()
    NS.Fn.RestorePosition()
    NS.ApplySettings()
    if NS.RefreshOptions then
        NS.RefreshOptions()
    end
    NS.Print("All settings reset to defaults.")
end

----------------------------------------------------------------------
-- Aggro warning
----------------------------------------------------------------------

function NS.Fn.ActingAsTank()
    local mode = DB.roleMode
    if mode == "tank" then
        return true
    end
    if mode == "dps" then
        return false
    end
    if UnitGroupRolesAssigned then
        local ok, role = pcall(UnitGroupRolesAssigned, "player")
        if ok and canaccessvalue(role) then
            if role == "TANK" then
                return true
            end
            if role == "HEALER" or role == "DAMAGER" then
                return false
            end
        end
    end
    if GetPartyAssignment then
        local ok, assigned = pcall(GetPartyAssignment, "MAINTANK", "player")
        if ok and not NS.Fn.IsSecret(assigned) and assigned then
            return true
        end
    end
    return false
end

function NS.Fn.PlayWarning()
    local id = (SOUNDKIT and SOUNDKIT.RAID_WARNING) or 8959
    if pcall(PlaySound, id, "Master") then
        return
    end
    pcall(PlaySound, id)
end

NS.TestWarningSound = NS.Fn.PlayWarning

function NS.Fn.WarningSource(tank)
    if not DB.warnEnabled then
        return nil
    end
    if tank == nil then
        tank = NS.Fn.ActingAsTank()
    end
    if tank then
        local rival
        local rivalPct
        local rivalStatus = -1
        for i = 1, #data do
            local entry = data[i]
            if entry ~= playerEntry and entry ~= petEntry then
                if entry.isTanking then
                    return entry
                end
                local pct = NS.Fn.PlainPct(entry)
                if pct and pct >= (DB.warnThreshold or 90) and (not rivalPct or pct > rivalPct) then
                    rival = entry
                    rivalPct = pct
                elseif pct == nil and (entry.status or -1) > rivalStatus and (entry.status or -1) >= 1 then
                    rival = entry
                    rivalStatus = entry.status or -1
                end
            end
        end
        return rival
    end
    if playerEntry and playerEntry.isTanking then
        return nil
    end
    local best
    if playerEntry then
        best = playerEntry
    end
    if DB.warnPets ~= false and petEntry and not petEntry.isTanking then
        if not best then
            best = petEntry
        else
            local petPct = NS.Fn.PlainPct(petEntry)
            local bestPct = NS.Fn.PlainPct(best)
            if petPct ~= nil and bestPct ~= nil then
                if petPct > bestPct then
                    best = petEntry
                end
            elseif petEntry.secret or best.secret then
                local petStatus = canaccessvalue(petEntry.status) and petEntry.status or -1
                local bestStatus = canaccessvalue(best.status) and best.status or -1
                if petStatus > bestStatus then
                    best = petEntry
                end
            elseif petPct and not bestPct then
                best = petEntry
            end
        end
    end
    return best
end

function NS.Fn.PaintTitle(state)
    if ui.titleState == state then
        return
    end
    ui.titleState = state
    if state == "hot" then
        ui.title:SetTextColor(COLOR.warn[1], COLOR.warn[2], COLOR.warn[3])
    elseif state == "warm" then
        ui.title:SetTextColor(1, 0.62, 0.12)
    else
        ui.title:SetTextColor(1, 0.86, 0.18)
    end
end

function NS.Fn.CheckWarning()
    if not ui.title then
        return
    end
    local tank = NS.Fn.ActingAsTank()
    local me = NS.Fn.WarningSource(tank)
    local hot = false
    local warm = false
    local pct = NS.Fn.PlainPct(me)
    local threshold = DB.warnThreshold or 90
    if me and pct == nil then
        -- Status 1 is the client's "about to pull" state. The percent slider
        -- cannot be read while the threat percent is secret.
        if tank then
            hot = me.isTanking or (me.status or 0) >= 1
        else
            hot = me.status == 1
        end
        if hot then
            if not warned then
                warned = true
                if not testMode and DB.warnSound ~= false then
                    NS.Fn.PlayWarning()
                end
            end
        else
            warned = false
        end
    else
        pct = pct or 0
        hot = me and pct >= threshold and true or false
        if hot then
            if not warned then
                warned = true
                -- Test mode still turns the title red. The sound is reserved for a real fight.
                if not testMode and DB.warnSound ~= false then
                    NS.Fn.PlayWarning()
                end
            end
        else
            if me and not tank and pct >= (threshold - 15) then
                warm = true
            end
            if not me or pct < threshold - 10 then
                warned = false
            end
        end
    end
    if DB.warnVisual == false then
        NS.Fn.PaintTitle("ok")
    elseif hot then
        NS.Fn.PaintTitle("hot")
    elseif warm then
        NS.Fn.PaintTitle("warm")
    else
        NS.Fn.PaintTitle("ok")
    end
end

----------------------------------------------------------------------
-- Update
----------------------------------------------------------------------

function NS.Fn.DoUpdate()
    local combat = NS.Fn.PlayerInCombat()
    if combat ~= nil then
        inCombat = combat
    end
    NS.Fn.RefreshRoster()

    if testMode then
        NS.Fn.BuildTestData()
        lastMobGUID = nil
        lastMobName = "Training Dummy"
        NS.Fn.SetTargetLabel(lastMobName)
    else
        local groupOk = NS.Fn.IsRosterAllowed()
        local restHide = DB.hideWhileResting and not inCombat and NS.Fn.PlayerIsResting()
        local canShow = not DB.hidden and groupOk and (not DB.hideOutOfCombat or inCombat) and not restHide
        local warnActive = DB.warnEnabled and inCombat and groupOk
        if not canShow and not warnActive then
            if lastMobGUID or #data > 0 or playerEntry or petEntry then
                NS.Fn.ClearData()
            end
            lastMobGUID = nil
            lastMobName = nil
            warned = false
            NS.Fn.SetTargetLabel("")
            NS.UpdateVisibility()
            NS.Fn.CheckWarning()
            return
        end
        local mob = NS.Fn.GetMobUnit()
        if mob then
            local guid = NS.Fn.PlainGuid(mob)
            if not guid then
                -- Reuse preallocated token strings; never concatenate per scan.
                guid = NS.Data.MOB_TOKEN_GUID[mob] or NS.Data.MOB_TOKEN_GUID.target
            end
            if guid ~= lastMobGUID then
                -- New mob: drop TPS samples so the previous fight's rate never bleeds in.
                NS.Fn.ClearThreatRates()
                lastMobGUID = guid
                warned = false
                lastMobName = nil
            end
            local barsHidden = DB.hidden or (DB.minimized and not DB.onlyWithThreat)
            if barsHidden and not warnActive then
                if #data > 0 or playerEntry or petEntry then
                    NS.Fn.ClearData()
                end
            else
                local playerOnly = barsHidden and warnActive and not NS.Fn.ActingAsTank()
                NS.Fn.CollectThreat(mob, playerOnly)
            end
            local name
            if UnitName then
                local okName, nameResult = pcall(UnitName, mob)
                if okName then
                    name = nameResult
                end
            end
            if NS.Fn.IsSecret(name) then
                lastMobName = nil
                ui.targetLabel = nil
                pcall(ui.targetText.SetText, ui.targetText, name)
            else
                if not canaccessvalue(name) then
                    name = UNKNOWN or "Unknown"
                elseif not name or name == "" then
                    name = UNKNOWN or "Unknown"
                end
                if canaccessvalue(name) and name ~= lastMobName then
                    lastMobName = name
                    NS.Fn.SetTargetLabel(name)
                end
            end
        else
            if lastMobGUID or #data > 0 or playerEntry or petEntry then
                NS.Fn.ClearData()
            end
            lastMobGUID = nil
            lastMobName = nil
            warned = false
            NS.Fn.SetTargetLabel("")
        end
    end

    NS.UpdateVisibility()
    if ui.frame:IsShown() and not DB.minimized then
        NS.Fn.Render()
    end
    NS.Fn.CheckWarning()
end

function NS.Update()
    if not ui.frame then
        return
    end
    if updating then
        threatDirty = true
        return
    end
    updating = true
    threatDirty = false
    local ok, err = pcall(NS.Fn.DoUpdate)
    updating = false
    if ok then
        scriptError = false
    elseif not scriptError then
        scriptError = true
        NS.Print("Hit an error and kept running (" .. tostring(err) .. "). If the bars look wrong, type /reload.")
    end
    tickElapsed = 0
    NS.Fn.SyncDriver(true)
end

-- Coalesce bursty threat events so we refresh quickly without scanning
-- on every single UNIT_THREAT_* fire. Out of combat never keeps an OnUpdate
-- ticker: flush immediately (or on the next event).
function NS.Fn.RequestUpdate(immediate)
    if not ui.frame then
        return
    end
    if updating then
        threatDirty = true
        return
    end
    if immediate or not inCombat or tickElapsed >= C.EVENT_THROTTLE then
        NS.Update()
        return
    end
    if threatDirty and usingOnUpdate then
        return
    end
    threatDirty = true
    NS.Fn.SyncDriver()
end

----------------------------------------------------------------------
-- Header menu
----------------------------------------------------------------------

local MENU_ITEMS = {
    {
        text = "Threat on Target",
        func = function()
            NS.SetMode("target")
        end,
    },
    {
        text = "Threat on Focus",
        func = function()
            NS.SetMode("focus")
        end,
    },
    { divider = true },
    {
        text = "Hide While Resting",
        func = function()
            DB.hideWhileResting = not DB.hideWhileResting
            NS.ApplySettings()
        end,
    },
    { func = NS.ToggleTestMode },
    { func = NS.ToggleLock },
    {
        text = "Settings",
        func = function()
            if NS.ToggleOptions then
                NS.ToggleOptions()
            end
        end,
    },
    {
        text = "Hide Window",
        func = function()
            NS.SetHidden(true)
        end,
    },
}

function NS.Fn.BuildMenuItems()
    MENU_ITEMS[1].checked = DB.mode == "target"
    MENU_ITEMS[2].checked = DB.mode == "focus"
    MENU_ITEMS[4].checked = DB.hideWhileResting and true or false
    MENU_ITEMS[5].text = testMode and "Stop Test Mode" or "Test Mode"
    MENU_ITEMS[6].text = DB.locked and "Unlock Window" or "Lock Window"
    return MENU_ITEMS
end

function NS.Fn.Menu_OnEvent(self, _, button)
    if button == "RightButton" and ui.titleBar and ui.titleBar:IsMouseOver() then
        return
    end
    if not self:IsMouseOver() and not ui.menuBtn:IsMouseOver() then
        self:Hide()
    end
end

function NS.Fn.Menu_OnUpdate(self, elapsed)
    if NS.Fn.IsSecret(elapsed) or type(elapsed) ~= "number" then
        return
    end
    self._checkAccum = (self._checkAccum or 0) + elapsed
    if self._checkAccum < 0.05 then
        return
    end
    local dt = self._checkAccum
    self._checkAccum = 0
    if self:IsMouseOver() or ui.menuBtn:IsMouseOver() then
        self.idle = 0
        return
    end
    self.idle = (self.idle or 0) + dt
    if self.idle > 3 then
        self:Hide()
    end
end

function NS.Fn.CreateMenuButton(menu)
    local b = CreateFrame("Button", nil, menu)
    b:SetHeight(18)

    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetTexture(WHITE)
    hl:SetAllPoints()
    hl:SetVertexColor(1, 0.82, 0, 0.15)

    b.check = b:CreateTexture(nil, "ARTWORK")
    b.check:SetTexture(NS.Data.CHECK_TEXTURE)
    b.check:SetSize(16, 16)
    b.check:SetPoint("LEFT", 2, 0)

    b.text = b:CreateFontString(nil, "OVERLAY")
    NS.SetFont(b.text, 12)
    b.text:SetPoint("LEFT", 20, 0)
    b.text:SetJustifyH("LEFT")
    b.text:SetTextColor(1, 1, 1)

    b.line = b:CreateTexture(nil, "ARTWORK")
    b.line:SetTexture(WHITE)
    b.line:SetHeight(1)
    b.line:SetPoint("LEFT", 6, 0)
    b.line:SetPoint("RIGHT", -6, 0)
    b.line:SetVertexColor(COLOR.goldLine[1], COLOR.goldLine[2], COLOR.goldLine[3], 0.5)

    b:SetScript("OnClick", function(self)
        menu:Hide()
        if self.func then
            self.func()
        end
    end)
    return b
end

function NS.Fn.ShowMenu()
    local menu = ui.menu
    if menu:IsShown() then
        menu:Hide()
        return
    end
    local items = NS.Fn.BuildMenuItems()
    local y = -6
    for i, item in ipairs(items) do
        local b = menu.buttons[i] or NS.Fn.CreateMenuButton(menu)
        menu.buttons[i] = b
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", menu, "TOPLEFT", 4, y)
        b:SetPoint("RIGHT", menu, "RIGHT", -4, 0)
        if item.divider then
            b:SetHeight(9)
            b:EnableMouse(false)
            b.text:SetText("")
            b.check:Hide()
            b.line:Show()
            b.func = nil
            y = y - 9
        else
            b:SetHeight(18)
            b:EnableMouse(true)
            b.text:SetText(item.text)
            if item.checked then
                b.check:Show()
            else
                b.check:Hide()
            end
            b.line:Hide()
            b.func = item.func
            y = y - 18
        end
        b:Show()
    end
    for i = #items + 1, #menu.buttons do
        menu.buttons[i]:Hide()
    end
    menu:SetSize(170, -y + 6)
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", ui.menuBtn, "BOTTOMLEFT", 0, -2)
    menu:SetScale(DB.scale)
    menu.idle = 0
    menu:Show()
end

function NS.Fn.CreateMenu()
    local menu = CreateFrame("Frame", "XiusThreatMeterMenu", UIParent, TEMPLATE)
    menu:SetFrameStrata("DIALOG")
    menu:SetClampedToScreen(true)
    menu:EnableMouse(true)
    if not (NS.ApplyDarkBackdrop and NS.ApplyDarkBackdrop(menu, true)) then
        NS.ApplyBackdrop(menu, NS.BACKDROP_MENU, COLOR.menuBg, NS.HUD_BORDER)
    end
    menu.buttons = {}
    menu:Hide()
    menu:SetScript("OnShow", function(self)
        self.idle = 0
        self._checkAccum = 0
        self:SetScript("OnUpdate", NS.Fn.Menu_OnUpdate)
        pcall(self.RegisterEvent, self, "GLOBAL_MOUSE_DOWN")
    end)
    menu:SetScript("OnHide", function(self)
        self:SetScript("OnUpdate", nil)
        pcall(self.UnregisterEvent, self, "GLOBAL_MOUSE_DOWN")
    end)
    menu:SetScript("OnEvent", NS.Fn.Menu_OnEvent)
    ui.menu = menu
end

----------------------------------------------------------------------
-- Window construction
----------------------------------------------------------------------

function NS.Fn.CreateHeaderButton(parent, kind)
    -- Plain Button (no BackdropTemplate) — dimensions stay under our control.
    local b = CreateFrame("Button", nil, parent)
    local sz = (NS.Data.DM_CHROME and NS.Data.DM_CHROME.BUTTON_SIZE) or C.BUTTON_SIZE
    b:SetSize(sz, sz)
    NS.StyleHeaderButton(b, kind)

    b:SetScript("OnMouseDown", function(self)
        if self._ShowAtlas and self._atlasPressed then
            self._ShowAtlas(self._atlasPressed)
        end
        if self.lockIcon or not self.icon or not self.icon.ClearAllPoints then
            return
        end
        self.icon:ClearAllPoints()
        self.icon:SetPoint("CENTER", self, "CENTER", 1 + (self.iconX or 0), -1 + (self.iconY or 0))
    end)
    b:SetScript("OnMouseUp", function(self)
        if self._ShowAtlas then
            if self:IsMouseOver() and self._atlasHover then
                self._ShowAtlas(self._atlasHover)
            elseif self._atlasNormal then
                self._ShowAtlas(self._atlasNormal)
            end
        end
        if self.lockIcon or not self.icon or not self.icon.ClearAllPoints then
            return
        end
        self.icon:ClearAllPoints()
        self.icon:SetPoint("CENTER", self, "CENTER", self.iconX or 0, self.iconY or 0)
    end)
    b:SetScript("OnEnter", function(self)
        if self._ShowAtlas and self._atlasHover then
            self._ShowAtlas(self._atlasHover)
        end
        if self.tipTitle then
            NS.Fn.ShowTooltip(self, self.tipTitle, self.tipText)
        end
    end)
    b:SetScript("OnLeave", function(self)
        if self._ShowAtlas and self._atlasNormal then
            self._ShowAtlas(self._atlasNormal)
        end
        NS.Fn.HideTooltip()
    end)
    return b
end

function NS.Fn.TitleBar_OnDragStart()
    if not DB.locked and not (InCombatLockdown and InCombatLockdown()) then
        ui.moving = true
        ui.frame:StartMoving()
    end
end

function NS.Fn.TitleBar_OnDragStop()
    if _G.XiusCore.Mover:Defer("threatStop", NS.Fn.TitleBar_OnDragStop) then return end
    if not ui.moving then
        return
    end
    ui.moving = false
    ui.frame:StopMovingOrSizing()
    NS.Fn.SavePosition()
end

function NS.Fn.Grip_OnMouseDown(self, button)
    if button == "LeftButton" and not DB.locked and not DB.minimized then
        ui.frame:StartSizing("BOTTOMRIGHT")
        ui.sizing = true
    end
end

function NS.Fn.Grip_OnMouseUp()
    if not ui.sizing then
        return
    end
    ui.sizing = false
    ui.frame:StopMovingOrSizing()
    local w = NS.Fn.ClampDB(floor((NS.Fn.SafeNum(ui.frame:GetWidth(), DB.width)) + 0.5), C.MIN_WIDTH, C.MAX_WIDTH, DB.width)
    local h = NS.Fn.ClampDB(floor((NS.Fn.SafeNum(ui.frame:GetHeight(), DB.height)) + 0.5), C.MIN_HEIGHT, C.MAX_HEIGHT, DB.height)
    DB.width = w
    DB.height = h
    ui.frame:SetSize(w, h)
    NS.Fn.SavePosition()
    NS.Fn.LayoutRows()
    NS.Fn.Render()
    if NS.RefreshOptions then
        NS.RefreshOptions()
    end
end

-- Clone Blizzard DamageMeter header/fonts/button atlases onto our window.
-- Until the live window is ready, NS.Data.DM_CHROME atlas fallbacks stay visible.
function NS.Fn.SyncBlizzardChrome()
    if ui.dmSynced or not ui.frame or not NS.SyncDamageMeterChrome then
        return ui.dmSynced and true or false
    end
    local prevH = C.TITLE_HEIGHT
    local ok, cloned = pcall(NS.SyncDamageMeterChrome, ui, C)
    if ok and ui.title then
        ui.title:SetTextColor(1, 209 / 255, 0)
    end
    if ok and not cloned and C.TITLE_HEIGHT ~= prevH then
        -- Header height matched even though the texture isn't ready yet.
        if DB and DB.minimized then
            NS.Fn.ApplyMinimized()
        else
            ui.layoutH = nil
            NS.Fn.LayoutRows()
        end
        NS.Fn.Render()
    end
    if ok and cloned then
        ui.dmSynced = true
        if DB and DB.minimized then
            NS.Fn.ApplyMinimized()
        else
            ui.layoutH = nil
            NS.Fn.LayoutRows()
        end
        NS.Fn.Render()
        return true
    end
    return false
end

function NS.Fn.CreateWindow()
    -- Plain Frame (no BackdropTemplate) — size is SavedVariables-driven, never a secret unit size.
    local f = CreateFrame("Frame", "XiusThreatMeterFrame", UIParent)
    f:SetFrameStrata("MEDIUM")
    f:SetMovable(true)
    f:SetResizable(true)
    f:SetClampedToScreen(true)
    if f.SetDontSavePosition then
        pcall(f.SetDontSavePosition, f, true)
    end
    if f.SetUserPlaced then
        pcall(f.SetUserPlaced, f, false)
    end
    if f.SetResizeBounds then
        f:SetResizeBounds(C.MIN_WIDTH, C.MIN_HEIGHT, C.MAX_WIDTH, C.MAX_HEIGHT)
    else
        if f.SetMinResize then
            f:SetMinResize(C.MIN_WIDTH, C.MIN_HEIGHT)
        end
        if f.SetMaxResize then
            f:SetMaxResize(C.MAX_WIDTH, C.MAX_HEIGHT)
        end
    end
    NS.CreateWindowBackground(f, C.TITLE_HEIGHT)
    NS.ApplyHudChrome(f)
    f:SetSize(DB.width, DB.height)
    ui.frame = f

    -- Translucent DamageMeter header sits flush (0px inset). Body below uses texture fill + hairline.
    local titleBar = NS.CreateTitleBar(f, C.TITLE_HEIGHT)
    titleBar:EnableMouse(true)
    titleBar:RegisterForDrag("LeftButton")
    titleBar:SetScript("OnDragStart", NS.Fn.TitleBar_OnDragStart)
    titleBar:SetScript("OnDragStop", NS.Fn.TitleBar_OnDragStop)
    titleBar:SetScript("OnMouseUp", function(_, button)
        if button == "RightButton" then
            NS.Fn.ShowMenu()
        end
    end)
    ui.titleBar = titleBar

    -- All four header buttons are uniform 16x16 (Damage Done pixel match), 3px gaps.
    local minimizeBtn = NS.Fn.CreateHeaderButton(titleBar, "red")
    minimizeBtn:SetPoint("RIGHT", titleBar, "RIGHT", -C.SIDE_PAD, 0)
    minimizeBtn.lockIcon = true
    minimizeBtn.tipTitle = "Minimize"
    minimizeBtn.tipText = "Collapse or expand the window."
    minimizeBtn:SetScript("OnClick", NS.ToggleMinimized)
    ui.minimizeBtn = minimizeBtn

    -- [v]: WowStyle1 arrow atlas (~10x10 glyph inside 16x16)
    local menuBtn = NS.Fn.CreateHeaderButton(titleBar, "arrow")
    menuBtn:SetPoint("LEFT", titleBar, "LEFT", C.SIDE_PAD, 0)
    menuBtn.lockIcon = true
    menuBtn.tipTitle = "Threat Meter"
    menuBtn.tipText = "Choose what to track and open window options."
    menuBtn:SetScript("OnClick", NS.Fn.ShowMenu)
    ui.menuBtn = menuBtn

    -- Settings: Blizzard settings-dropdown atlas (full chrome + gold gear ~13x13)
    local gearBtn = NS.Fn.CreateHeaderButton(titleBar, "settings")
    gearBtn:SetPoint("RIGHT", minimizeBtn, "LEFT", -C.BUTTON_GAP, 0)
    gearBtn.lockIcon = true
    gearBtn.tipTitle = "Settings"
    gearBtn.tipText = "Open the threat meter settings."
    gearBtn:SetScript("OnClick", function()
        if NS.ToggleOptions then
            NS.ToggleOptions()
        end
    end)
    ui.gearBtn = gearBtn

    -- [T]/[F]: 12pt gold #FFD100, true CENTER like Damage Done's [C]
    local modeBtn = NS.Fn.CreateHeaderButton(titleBar, "square")
    modeBtn:SetPoint("RIGHT", gearBtn, "LEFT", -C.BUTTON_GAP, 0)
    modeBtn.icon = modeBtn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    local modeFont = (NS.Data.DM_CHROME and NS.Data.DM_CHROME.MODE_FONT) or 12
    NS.SetFont(modeBtn.icon, modeFont, "")
    modeBtn.icon:SetTextColor(1, 209 / 255, 0, 1)
    modeBtn.icon:SetJustifyH("CENTER")
    if modeBtn.icon.SetJustifyV then
        modeBtn.icon:SetJustifyV("MIDDLE")
    end
    if modeBtn.icon.SetShadowColor then
        modeBtn.icon:SetShadowColor(0, 0, 0, 1)
        modeBtn.icon:SetShadowOffset(1, -1)
    end
    modeBtn.icon:ClearAllPoints()
    modeBtn.icon:SetPoint("CENTER", modeBtn, "CENTER", 0, 0)
    modeBtn.iconX, modeBtn.iconY = 0, 0
    modeBtn.tipTitle = "Target / Focus"
    modeBtn.tipText = "T = threat on your target.\nF = threat on your focus.\nClick to switch."
    modeBtn:SetScript("OnClick", function()
        NS.SetMode(DB.mode == "focus" and "target" or "focus")
    end)
    ui.modeBtn = modeBtn

    -- Gold GameFontNormal title, vertically centered next to [v]
    local title = titleBar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    NS.SetFont(title, 13, "")
    title:SetTextColor(1, 209 / 255, 0)
    title:SetPoint("LEFT", menuBtn, "RIGHT", 8, 0)
    title:SetText("Threat")
    ui.title = title

    local targetText = titleBar:CreateFontString(nil, "OVERLAY")
    NS.SetFont(targetText, 10, "OUTLINE")
    targetText:SetTextColor(0.88, 0.89, 0.92)
    targetText:SetJustifyH("LEFT")
    targetText:SetWordWrap(false)
    targetText:SetPoint("LEFT", title, "RIGHT", 4, -1)
    targetText:SetPoint("RIGHT", modeBtn, "LEFT", -4, 0)
    ui.targetText = targetText

    -- Bar area
    local body = CreateFrame("Frame", nil, f)
    body:SetPoint("TOPLEFT", f, "TOPLEFT", C.HUD_INSET, -(C.TITLE_HEIGHT + C.HUD_INSET))
    body:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -C.HUD_INSET, C.HUD_INSET)
    if body.SetClipsChildren then
        body:SetClipsChildren(true)
    end
    ui.body = body

    -- Resize grip
    local grip = CreateFrame("Button", nil, f)
    grip:SetSize(14, 14)
    grip:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -3, 3)
    grip:SetFrameLevel(f:GetFrameLevel() + 20)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    grip:SetAlpha(0.6)
    grip:SetScript("OnMouseDown", NS.Fn.Grip_OnMouseDown)
    grip:SetScript("OnMouseUp", NS.Fn.Grip_OnMouseUp)
    ui.grip = grip

    f:SetScript("OnSizeChanged", function()
        if ui.applying or not ui.body or DB.minimized then
            return
        end
        NS.Fn.LayoutRows()
        NS.Fn.Render()
    end)
    f:SetScript("OnHide", function()
        if ui.moving then
            NS.Fn.TitleBar_OnDragStop()
        end
        if ui.sizing then
            NS.Fn.Grip_OnMouseUp()
        end
        if hoveredRow then
            hoveredRow = nil
            NS.Fn.HideTooltip()
        end
    end)

    NS.Fn.CreateMenu()
    -- Pre-create the full bar pool out of combat so UNIT_THREAT_* never
    -- allocates frames during heavy AoE.
    for i = 1, C.MAX_ROWS do
        if not ui.rows[i] then
            NS.Fn.CreateRow(i)
        end
    end
    NS.Fn.RestorePosition()
    NS.ApplySettings()
    -- Clone DamageMeter chrome now, and retry while Blizzard's window finishes loading.
    NS.Fn.SyncBlizzardChrome()
    if not ui.dmSynced and C_Timer and C_Timer.After then
        C_Timer.After(1, NS.Fn.SyncBlizzardChrome)
        C_Timer.After(3, NS.Fn.SyncBlizzardChrome)
        C_Timer.After(8, NS.Fn.SyncBlizzardChrome)
    end
    local core = _G.XiusCore
    if core and core.RegisterMover then
        core:RegisterMover("threat", f, "Threat Meter", nil, function()
            NS.ResetPosition()
        end, function()
            NS.Fn.SavePosition()
        end)
    end
end

----------------------------------------------------------------------
-- Driver
-- Threat events set a dirty flag; combat OnUpdate paints at C.RENDER_INTERVAL
-- (~0.16s) and keeps a C.COMBAT_REFRESH safety poll. Out of combat the
-- OnUpdate script is always removed — target/threat events call Update
-- directly. No COMBAT_LOG_EVENT_UNFILTERED handler on purpose.
----------------------------------------------------------------------

local driver = CreateFrame("Frame")
local pollInterval = C.COMBAT_REFRESH

function NS.Fn.OnUpdate(_, elapsed)
    if NS.Fn.IsSecret(elapsed) or type(elapsed) ~= "number" then
        return
    end
    tickElapsed = tickElapsed + elapsed
    if threatDirty and tickElapsed >= C.RENDER_INTERVAL then
        NS.Update()
        return
    end
    if tickElapsed < pollInterval then
        return
    end
    tickElapsed = 0
    NS.Update()
end

function NS.Fn.StopDriver()
    if usingOnUpdate then
        usingOnUpdate = false
        driver:SetScript("OnUpdate", nil)
    end
end

function NS.Fn.StartDriver(interval)
    pollInterval = interval or C.COMBAT_REFRESH
    if not usingOnUpdate then
        usingOnUpdate = true
        driver:SetScript("OnUpdate", NS.Fn.OnUpdate)
    end
end

function NS.Fn.SyncDriver(skipCombatRefresh)
    if not ui.frame or not DB then
        return
    end
    if not skipCombatRefresh then
        local combat = NS.Fn.PlayerInCombat()
        if combat ~= nil then
            inCombat = combat
        end
    end
    NS.Fn.RefreshRoster()
    if testMode then
        NS.Fn.StartDriver(C.TEST_REFRESH)
        return
    end
    -- Combat only: coalesced redraw + quiet-fight safety poll.
    if inCombat then
        if DB.hidden and not DB.warnEnabled then
            threatDirty = false
            NS.Fn.StopDriver()
            return
        end
        NS.Fn.StartDriver(C.COMBAT_REFRESH)
        return
    end
    -- Out of combat: never leave an OnUpdate ticker running.
    NS.Fn.StopDriver()
end

local EVENTS = {
    "PLAYER_ENTERING_WORLD",
    "ZONE_CHANGED_NEW_AREA",
    "PLAYER_TARGET_CHANGED",
    "PLAYER_FOCUS_CHANGED",
    "UNIT_THREAT_LIST_UPDATE",
    "UNIT_THREAT_SITUATION_UPDATE",
    "GROUP_ROSTER_UPDATE",
    "UNIT_PET",
    "UNIT_NAME_UPDATE",
    "PLAYER_REGEN_DISABLED",
    "PLAYER_REGEN_ENABLED",
    "PLAYER_UPDATE_RESTING",
}

function NS.OnCoreCombatEnter()
    if not ui.frame then
        return
    end
    inCombat = true
    -- Ability Threat is out-of-combat only; close and clear so combat never
    -- keeps the estimator window or its OnUpdate debounce alive.
    if NS.OnEnterCombatAbilityThreat then
        NS.OnEnterCombatAbilityThreat()
    elseif NS.HideAbilityThreatWindow then
        NS.HideAbilityThreatWindow()
    end
    if testMode then
        NS.SetTestMode(false)
    else
        NS.Fn.RequestUpdate(true)
    end
    inCombat = true
    NS.Fn.SyncDriver()
end

function NS.OnCoreCombatLeave()
    if not ui.frame then
        return
    end
    -- Clear before RequestUpdate so secret UnitAffectingCombat cannot stick combat on.
    inCombat = false
    NS.Fn.StopDriver()
    NS.Fn.RequestUpdate(true)
    NS.Fn.SyncDriver()
end

function NS.OnCoreRosterUpdated()
    if not ui.frame then
        return
    end
    NS.Fn.WipeIdentity()
    NS.Fn.RequestUpdate(not inCombat)
end

driver:RegisterEvent("ADDON_LOADED")
driver:RegisterEvent("PLAYER_LOGIN")
driver:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 == ADDON then
            NS.InitDB()
            DB = NS.db
            NS.Fn.SanitizeDB()
            self:UnregisterEvent("ADDON_LOADED")
        end
        return
    end

    if event == "PLAYER_LOGIN" then
        if not DB then
            NS.InitDB()
            DB = NS.db
        end
        NS.Fn.SanitizeDB()
        local combat = NS.Fn.PlayerInCombat()
        if combat ~= nil then
            inCombat = combat
        end
        NS.Fn.CreateWindow()
        if NS.InitAbilityThreat then
            NS.InitAbilityThreat()
        end
        local busBound = type(XiusCore.RegisterCallback) == "function"
        if busBound then
            XiusCore:RegisterCallback("XIUS_COMBAT_ENTER", NS, NS.OnCoreCombatEnter)
            XiusCore:RegisterCallback("XIUS_COMBAT_LEAVE", NS, NS.OnCoreCombatLeave)
            XiusCore:RegisterCallback("XIUS_ROSTER_UPDATED", NS, NS.OnCoreRosterUpdated)
        end
        for _, e in ipairs(EVENTS) do
            if not busBound or (e ~= "GROUP_ROSTER_UPDATE" and e ~= "PLAYER_REGEN_DISABLED" and e ~= "PLAYER_REGEN_ENABLED") then
                pcall(self.RegisterEvent, self, e)
            end
        end
        if not (self.RegisterUnitEvent and pcall(self.RegisterUnitEvent, self, "UNIT_TARGET", "player", "target", "focus")) then
            pcall(self.RegisterEvent, self, "UNIT_TARGET")
        end
        NS.Print("v" .. NS.VERSION .. " loaded. Type |cffffd100/xthreat|r for options or |cffffd100/xthreat help|r for commands.")
        return
    end

    if not ui.frame then
        return
    end

    if event == "PLAYER_ENTERING_WORLD" and not ui.dmSynced then
        NS.Fn.SyncBlizzardChrome()
    end

    if event == "PLAYER_REGEN_DISABLED" then
        NS.OnCoreCombatEnter()
        return
    end

    if event == "PLAYER_REGEN_ENABLED" then
        NS.OnCoreCombatLeave()
        return
    end

    if event == "PLAYER_TARGET_CHANGED" or event == "PLAYER_FOCUS_CHANGED" then
        lastMobGUID = nil
        lastMobName = nil
        NS.Fn.ClearThreatRates()
        warned = false
        NS.Fn.RequestUpdate(true)
        return
    end

    if event == "UNIT_TARGET" then
        if arg1 ~= nil and not NS.Fn.IsSecret(arg1) and (arg1 == "player" or arg1 == "target" or arg1 == "focus") then
            lastMobGUID = nil
            lastMobName = nil
            -- Immediate refresh so bars clear as soon as the mob token drops.
            NS.Fn.RequestUpdate(true)
        end
        return
    end

    if event == "UNIT_NAME_UPDATE" then
        if arg1 == nil or NS.Fn.IsSecret(arg1) or type(arg1) ~= "string" then
            return
        end
        local tracked = identity[arg1] ~= nil
            or arg1 == "target" or arg1 == "focus"
            or arg1 == "targettarget" or arg1 == "focustarget"
            or arg1 == "player" or arg1 == "pet"
        if not tracked then
            return
        end
        local stale = identity[arg1]
        if stale then
            wipe(stale)
            NS.Fn.ReleaseToPool(idPool, stale, C.ID_POOL_CAP)
            identity[arg1] = nil
        end
        if arg1 == "target" or arg1 == "focus" or arg1 == "targettarget" or arg1 == "focustarget" then
            lastMobName = nil
        end
        NS.Fn.RequestUpdate(false)
        return
    end

    if event == "UNIT_PET" then
        petSerial = petSerial + 1
        local function dropPetIdentity(u)
            local stale = identity[u]
            if stale then
                wipe(stale)
                NS.Fn.ReleaseToPool(idPool, stale, C.ID_POOL_CAP)
                identity[u] = nil
            end
        end
        dropPetIdentity("pet")
        dropPetIdentity("playerpet")
        for i = 1, 4 do
            dropPetIdentity(PARTYPET[i])
        end
        for i = 1, 40 do
            dropPetIdentity(RAIDPET[i])
        end
        if arg1 and not NS.Fn.IsSecret(arg1) and type(arg1) == "string" then
            dropPetIdentity(arg1)
        end
        NS.Fn.RequestUpdate(not inCombat)
        return
    end

    if event == "UNIT_THREAT_LIST_UPDATE" then
        if testMode or (DB.hidden and not DB.warnEnabled) then
            return
        end
        -- Already queued inside the combat render window: skip extra work.
        if inCombat and threatDirty and usingOnUpdate and tickElapsed < C.RENDER_INTERVAL then
            return
        end
        -- LIST_UPDATE's unit is the mob. Ignore unrelated nameplates.
        -- arg1 can be nil on some clients; treat that as "unknown mob, still refresh".
        local mob = NS.Fn.GetMobUnit()
        if mob and arg1 and not NS.Fn.IsSecret(arg1) then
            if NS.Fn.SameUnit(arg1, mob) == false then
                return
            end
        elseif not mob then
            -- Target dropped with leftover bars: force a clear pass instead of early-out.
            if lastMobGUID or #data > 0 or playerEntry or petEntry then
                NS.Fn.RequestUpdate(true)
            end
            return
        end
        local combat = NS.Fn.PlayerInCombat()
        if combat ~= nil then
            inCombat = combat
        end
        NS.Fn.RequestUpdate(not inCombat)
        return
    end

    if event == "UNIT_THREAT_SITUATION_UPDATE" then
        if testMode or (DB.hidden and not DB.warnEnabled) then
            return
        end
        if inCombat and threatDirty and usingOnUpdate and tickElapsed < C.RENDER_INTERVAL then
            return
        end
        -- SITUATION_UPDATE's unit is the player/pet whose status changed.
        -- Guardians/pets fire here too; roster scan already covers pet tokens.
        local combat = NS.Fn.PlayerInCombat()
        if combat ~= nil then
            inCombat = combat
        end
        NS.Fn.RequestUpdate(not inCombat)
        return
    end

    if event == "GROUP_ROSTER_UPDATE" or event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
        NS.Fn.WipeIdentity()
        if event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
            testPlayerName = nil
            testPlayerClass = nil
            lastMobGUID = nil
            lastMobName = nil
            NS.Fn.RequestUpdate(true)
        else
            NS.Fn.RequestUpdate(not inCombat)
        end
        return
    end

    NS.Fn.RequestUpdate(true)
end)

----------------------------------------------------------------------
-- Slash commands
----------------------------------------------------------------------

-- Public slash globals (intentional WoW API registration).
SLASH_XIUSTHREATMETER1 = "/xthreat"
-- Legacy alias stays bound silently so old macros keep working.
SLASH_XIUSTHREATMETER2 = "/xtm"

-- Expose key entry points on ns.Fn for other Xius modules.
NS.Fn.Update = NS.Update
NS.Fn.ApplySettings = NS.ApplySettings
SlashCmdList.XIUSTHREATMETER = function(msg)
    msg = ((msg or ""):match("^%s*(.-)%s*$") or ""):lower()
    if msg == "" or msg == "config" or msg == "options" or msg == "settings" then
        local Lib = _G.XiusCoreSettingsLib
        if Lib and Lib.OpenModule then
            pcall(Lib.OpenModule, Lib, "Threat")
        elseif NS.OpenOptions then
            NS.OpenOptions()
        end
        return
    end
    if msg == "abilities" or msg == "ability" or msg == "breakdown" then
        if NS.OpenAbilityThreatWindow then
            NS.OpenAbilityThreatWindow()
        end
        return
    end
    if not ui.frame then
        return
    end
    if msg == "show" then
        NS.SetHidden(false)
    elseif msg == "hide" then
        NS.SetHidden(true)
    elseif msg == "toggle" then
        NS.SetHidden(not DB.hidden)
    elseif msg == "test" then
        NS.ToggleTestMode()
    elseif msg == "lock" or msg == "unlock" then
        if NS.SetLocked then
            NS.SetLocked(msg == "lock")
        else
            NS.ToggleLock()
        end
    elseif msg == "reset" then
        NS.ResetPosition()
    elseif msg == "resting" then
        DB.hideWhileResting = not DB.hideWhileResting
        NS.ApplySettings()
        NS.Print("Hide while resting " .. (DB.hideWhileResting and "enabled." or "disabled."))
    elseif msg == "target" or msg == "focus" then
        NS.SetMode(msg)
        NS.Print("Now tracking threat on your " .. msg .. ".")
    elseif msg == "check" or msg == "status" then
        NS.Fn.RefreshRoster()
        local mob = NS.Fn.GetMobUnit()
        local mobName = "nobody"
        if mob and UnitName then
            local okName, name = pcall(UnitName, mob)
            if okName and canaccessvalue(name) then
                if type(name) == "string" and name ~= "" then
                    mobName = name
                else
                    mobName = "an enemy"
                end
            else
                mobName = "an enemy"
            end
        end
        local where = "not on screen"
        if DB.hidden then
            where = "hidden by you"
        elseif ui.frame:IsShown() then
            where = DB.minimized and "minimized" or "on screen"
        end
        local why = nil
        if not DB.hidden and not testMode and not ui.frame:IsShown() then
            if not NS.Fn.IsRosterAllowed() then
                if rosterMode == "solo" then
                    why = "Show while solo is off, and you are solo."
                elseif rosterMode == "party" then
                    why = "Show in party is off, and you are in a party."
                elseif rosterMode == "raid" then
                    why = "Show in raid is off, and you are in a raid."
                end
            elseif DB.hideOutOfCombat and not NS.Fn.PlayerInCombat() then
                why = "Hide when out of combat is on."
            elseif DB.hideWhileResting and not NS.Fn.PlayerInCombat() and NS.Fn.PlayerIsResting() then
                why = "Hide while resting is on, and you are resting."
            elseif DB.onlyWithThreat and #data == 0 then
                why = "Only show when there is threat is on, and nobody has threat yet."
            end
        end
        NS.Print("Mode: " .. (DB.mode == "focus" and "focus" or "target") .. ". Window: " .. where .. ". Tracking: " .. mobName .. ".")
        NS.Print("Combat: " .. ((NS.Fn.PlayerInCombat() or inCombat) and "yes" or "no")
            .. ". Group: " .. (rosterMode ~= "solo" and "yes" or "no")
            .. ". Test mode: " .. (testMode and "on" or "off") .. ".")
        NS.Print("Threat readout: " .. (UnitDetailedThreatSituation and "available" or "missing")
            .. ". People on the list: " .. tostring(#data) .. ".")
        if (playerEntry and playerEntry.secret) or (data[1] and data[1].secret) then
            NS.Print("Exact threat numbers are hidden by the client right now. Bars still show aggro percent.")
        end
        NS.Print("Icons " .. (DB.showIcons and "on" or "off")
            .. ", pets " .. (DB.showPets and "on" or "off")
            .. ", numbers " .. (DB.showValues and "on" or "off")
            .. ", lock " .. (DB.locked and "on" or "off") .. ".")
        NS.Print("Only with threat " .. (DB.onlyWithThreat and "on" or "off")
            .. ", hide out of combat " .. (DB.hideOutOfCombat and "on" or "off")
            .. ", only in a group " .. (DB.onlyInGroup and "on" or "off") .. ".")
        NS.Print("Warning " .. (DB.warnEnabled and "on" or "off") .. " at " .. tostring(floor(DB.warnThreshold + 0.5)) .. "%. Role: " .. tostring(DB.roleMode or "auto") .. ".")
        if why then
            NS.Print(why)
        end
    else
        NS.Print("Commands:")
        NS.Print("  /xthreat - open settings")
        NS.Print("  /xthreat show | hide | toggle - show or hide the threat window")
        NS.Print("  /xthreat test - toggle test bars")
        NS.Print("  /xthreat lock - lock or unlock the window")
        NS.Print("  /xthreat target | focus - choose which enemy to track")
        NS.Print("  /xthreat reset - reset window position and size")
        NS.Print("  /xthreat abilities - open the ability threat breakdown window")
        NS.Print("  /xthreat check - show whether each option is on and why the window may be hidden")
    end
end

do
    local core = _G.XiusCore
    if core and core.RegisterModule then
        core:RegisterModule("Threat", NS)
    end
end
