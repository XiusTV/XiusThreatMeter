--[[
    Xius Threat Meter — Avoid module Core
    Nested namespace, localization defaults, SavedVariables migration
    (XiusAvoidDB -> XiusThreatMeterDB.avoid), secret-safe helpers,
    spell metadata lookup, and /xavoid dispatcher.
]]

local addonName, rootNS = ...

rootNS.Avoid = rootNS.Avoid or {}
local ns = rootNS.Avoid
ns.root = rootNS

local type = type
local pairs = pairs
local pcall = pcall
local tostring = tostring
local tonumber = tonumber
local floor = math.floor
local format = string.format
local lower = string.lower
local gsub = string.gsub
local match = string.match
local date = date
local time = time

local CreateFrame = CreateFrame
local InCombatLockdown = InCombatLockdown
local C_Spell = C_Spell
local C_AddOns = C_AddOns
local UnitName = UnitName
local IsAddOnLoaded = IsAddOnLoaded
local GetAddOnEnableState = GetAddOnEnableState

ns.ADDON_NAME = addonName
ns.TITLE = "Xius Avoid"
ns.VERSION = "1.0.0"

ns.L = {
    ADDON_TITLE = "Xius Avoid",
    PREFIX = "|cffFFD100Xius Avoid:|r ",
    TIER_HIGH = "High (Critical)",
    TIER_STD = "Standard (Avoid)",
    TIER_LOW = "Low (Minor)",
    TIER_FF = "Friendly Fire",
    TIER_MUTE = "Muted",
    MUTED_ON = "Alerts muted.",
    MUTED_OFF = "Alerts unmuted.",
    ENABLED_ON = "Hazard detection enabled.",
    ENABLED_OFF = "Hazard detection disabled.",
    RESET_DONE = "Settings reset to defaults.",
    LOG_EMPTY = "Recent hazard log is empty.",
    LOG_CLEARED = "Recent hazard log cleared.",
    UNKNOWN_SPELL = "Unknown Hazard",
    TEST_TRIGGERED = "Triggered %s test alert.",
    SLASH_HELP = "Commands: /xavoid (options), /xavoid config, /xavoid test [high|std|low|ff], /xavoid mute, /xavoid unmute, /xavoid log",
    GTFO_PAUSED = "Avoid alerts paused because GTFO is active.",
    GTFO_STATUS = "Avoid features automatically disabled because GTFO is enabled.",
    GTFO_OVERRIDE_ON = "Avoid alerts running alongside GTFO.",
}

ns.SEVERITY = {
    HIGH = "HIGH",
    STD = "STD",
    LOW = "LOW",
    FF = "FF",
}

ns.TIER_ORDER = { "HIGH", "STD", "LOW", "FF" }

ns.TIER_META = {
    HIGH = {
        label = ns.L.TIER_HIGH,
        short = "High",
        r = 1.00, g = 0.16, b = 0.16,
        hex = "ffFF2929",
        defaultSound = 8959, -- SOUNDKIT.RAID_WARNING
    },
    STD = {
        label = ns.L.TIER_STD,
        short = "Standard",
        r = 1.00, g = 0.68, b = 0.10,
        hex = "ffFFAD1A",
        defaultSound = 12867, -- SOUNDKIT.ALARM_CLOCK_WARNING_3
    },
    LOW = {
        label = ns.L.TIER_LOW,
        short = "Low",
        r = 0.95, g = 0.85, b = 0.25,
        hex = "ffF2D940",
        defaultSound = 3175, -- SOUNDKIT.MAP_PING
    },
    FF = {
        label = ns.L.TIER_FF,
        short = "Friendly Fire",
        r = 0.25, g = 0.62, b = 1.00,
        hex = "ff409EFF",
        defaultSound = 12889, -- SOUNDKIT.ALARM_CLOCK_WARNING_2
    },
}

ns.DEFAULTS = {
    enabled = true,
    muted = false,
    tiers = {
        HIGH = true,
        STD = true,
        LOW = true,
        FF = true,
    },
    events = {
        damage = true,
        periodic = true,
        missed = false,
        environmental = true,
        aura = true,
    },
    throttle = 1.0,
    minHpPercent = 1.0,
    suppress = {
        dead = true,
        outOfCombat = false,
        onTaxi = true,
        resting = true,
        tankExempt = true,
    },
    audio = {
        enabled = true,
        channel = "Master",
        tiers = {
            HIGH = true,
            STD = true,
            LOW = true,
            FF = true,
        },
        sounds = {
            HIGH = 8959,
            STD = 12867,
            LOW = 3175,
            FF = 12889,
        },
    },
    visual = {
        flashEnabled = true,
        flashAlpha = 0.35,
        badgeEnabled = true,
        badgeDuration = 2.5,
        chatAlert = false,
    },
    customRules = {}, -- [spellID] = { tier = "HIGH"|"STD"|"LOW"|"FF"|"MUTE", name = "...", ignoreIfTank = false, minStacks = 1 }
    positions = {},
    allowAlongsideGTFO = false,
}

ns.state = {
    initialized = false,
    spellCache = {},
    gtfoActive = false,
    gtfoNoticeShown = false,
}

---------------------------------------------------------------------------
-- XiusCore integration & logging helpers
---------------------------------------------------------------------------

function ns.Core()
    local core = _G.XiusCore or _G.XiusUI
    if type(core) == "table" then
        return core
    end
    return nil
end

function ns.SettingsLib()
    local lib = _G.XiusCoreSettingsLib or _G.XiusUISettingsLib
    if type(lib) == "table" then
        return lib
    end
    return nil
end

function ns.Log(msg, isError)
    local text = ns.L.PREFIX .. tostring(msg or "")
    if isError then
        text = "|cffFF5555" .. ns.L.PREFIX .. "|r" .. tostring(msg or "")
    end
    if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
        DEFAULT_CHAT_FRAME:AddMessage(text)
    end
end

function ns.InCombat()
    if not InCombatLockdown then
        return false
    end
    local ok, locked = pcall(InCombatLockdown)
    if not ok then
        return true
    end
    return locked and true or false
end

---------------------------------------------------------------------------
-- Secret-value safe helpers
---------------------------------------------------------------------------

function ns.IsSecret(value)
    local core = ns.Core()
    if core and core.Hidden then
        return core:Hidden(value)
    end
    local isSecVal = _G.issecretvalue
    if isSecVal then
        local ok, sec = pcall(isSecVal, value)
        if ok and sec then
            return true
        end
    end
    local isSecTbl = _G.issecrettable
    if isSecTbl then
        local ok, sec = pcall(isSecTbl, value)
        if ok and sec then
            return true
        end
    end
    local canAccess = _G.canaccessvalue
    if canAccess then
        local ok, can = pcall(canAccess, value)
        if ok and not can then
            return true
        end
    end
    return false
end

function ns.SafeString(value, fallback)
    local core = ns.Core()
    if core and core.SafeString then
        return core:SafeString(value, fallback)
    end
    if ns.IsSecret(value) then
        return fallback
    end
    local ok, kind = pcall(type, value)
    if not ok or kind ~= "string" then
        return fallback
    end
    return value
end

function ns.SafeNumber(value, fallback)
    local core = ns.Core()
    if core and core.SafeNumber then
        return core:SafeNumber(value, fallback)
    end
    if ns.IsSecret(value) then
        return fallback
    end
    local ok, kind = pcall(type, value)
    if not ok or kind ~= "number" then
        return fallback
    end
    return value
end

function ns.SafeBool(value)
    local core = ns.Core()
    if core and core.SafeBool then
        return core:SafeBool(value)
    end
    if ns.IsSecret(value) then
        return false
    end
    return value and true or false
end

function ns.Trim(str)
    if type(str) ~= "string" then
        return ""
    end
    return gsub(gsub(str, "^%s+", ""), "%s+$", "")
end

function ns.TimestampShort()
    if date then
        return date("%H:%M:%S")
    end
    return tostring(time and time() or 0)
end

function ns.FormatNumber(n)
    n = floor(tonumber(n) or 0)
    if n >= 1000000 then
        return format("%.1fm", n / 1000000)
    elseif n >= 1000 then
        return format("%.1fk", n / 1000)
    end
    return tostring(n)
end

---------------------------------------------------------------------------
-- Spell metadata helper (WoW: Forever C_Spell safe)
---------------------------------------------------------------------------

local DEFAULT_ICON = "Interface\\Icons\\Spell_Fire_Incinerate"

function ns.GetSpellMeta(spellID, fallbackName)
    local id = ns.SafeNumber(spellID, nil)
    if id and id > 0 then
        id = floor(id)
        local cached = ns.state.spellCache[id]
        if cached then
            return cached.name, cached.icon
        end
        local name = nil
        local icon = nil
        if C_Spell and C_Spell.GetSpellInfo then
            local ok, info = pcall(C_Spell.GetSpellInfo, id)
            if ok and type(info) == "table" and not ns.IsSecret(info) then
                name = ns.SafeString(info.name, nil)
                icon = ns.SafeNumber(info.iconID, nil) or ns.SafeString(info.iconID, nil)
            end
        end
        if not icon and C_Spell and C_Spell.GetSpellTexture then
            local okT, tex = pcall(C_Spell.GetSpellTexture, id)
            if okT then
                icon = ns.SafeNumber(tex, nil) or ns.SafeString(tex, nil)
            end
        end
        local finalName = name or ns.SafeString(fallbackName, nil) or (ns.L.UNKNOWN_SPELL .. " #" .. tostring(id))
        local finalIcon = icon or DEFAULT_ICON
        if name or icon then
            ns.state.spellCache[id] = { name = finalName, icon = finalIcon }
        end
        return finalName, finalIcon
    end
    return ns.SafeString(fallbackName, ns.L.UNKNOWN_SPELL), DEFAULT_ICON
end

---------------------------------------------------------------------------
-- SavedVariables management
---------------------------------------------------------------------------

local function DeepCopy(src)
    if type(src) ~= "table" then
        return src
    end
    local out = {}
    for k, v in pairs(src) do
        out[k] = DeepCopy(v)
    end
    return out
end

local function ApplyDefaults(target, defaults)
    if type(target) ~= "table" then
        target = {}
    end
    for k, v in pairs(defaults) do
        if target[k] == nil then
            target[k] = DeepCopy(v)
        elseif type(v) == "table" and type(target[k]) == "table" then
            ApplyDefaults(target[k], v)
        end
    end
    return target
end

local function HostDB()
    local root = ns.root
    if root and root.InitDB and type(root.db) ~= "table" then
        root.InitDB()
    end
    if root and type(root.db) == "table" then
        return root.db
    end
    if type(_G.XiusThreatMeterDB) ~= "table" then
        _G.XiusThreatMeterDB = {}
    end
    return _G.XiusThreatMeterDB
end

function ns.InitDB()
    local host = HostDB()
    -- One-time migration: copy standalone XiusAvoidDB only when avoid
    -- settings have not been initialized on XiusThreatMeterDB yet.
    if type(host.avoid) ~= "table" then
        if type(_G.XiusAvoidDB) == "table" then
            host.avoid = DeepCopy(_G.XiusAvoidDB)
            host.avoidMigratedFromXiusAvoidDB = true
        else
            host.avoid = {}
        end
    end
    ns.db = ApplyDefaults(host.avoid, ns.DEFAULTS)
    host.avoid = ns.db
    if type(_G.XiusThreatMeterDB) == "table" and _G.XiusThreatMeterDB ~= host then
        _G.XiusThreatMeterDB.avoid = ns.db
    end
    return ns.db
end

function ns.ResetDefaults()
    local saved = DeepCopy(ns.DEFAULTS)
    local host = HostDB()
    host.avoid = saved
    ns.db = saved
    if type(_G.XiusThreatMeterDB) == "table" and _G.XiusThreatMeterDB ~= host then
        _G.XiusThreatMeterDB.avoid = saved
    end
    if ns.ApplyGTFOState then
        ns.ApplyGTFOState()
    elseif ns.Detector and ns.Detector.SyncEvents then
        ns.Detector.SyncEvents()
    end
    if ns.UI and ns.UI.RefreshLayout then
        ns.UI.RefreshLayout()
    end
    ns.Log(ns.L.RESET_DONE)
end

function ns.SetEnabled(enabled)
    if not ns.db then
        return
    end
    ns.db.enabled = enabled and true or false
    if ns.Detector and ns.Detector.SyncEvents then
        ns.Detector.SyncEvents()
    end
end

function ns.SetMuted(muted)
    if not ns.db then
        return
    end
    ns.db.muted = muted and true or false
end

---------------------------------------------------------------------------
-- GTFO coexistence
---------------------------------------------------------------------------

local function LoadedFlag(loadedOrLoading, isLoaded)
    local flag = (isLoaded ~= nil) and isLoaded or loadedOrLoading
    if ns.IsSecret(flag) then
        return false
    end
    return flag and true or false
end

local function GTFOLoaded()
    if C_AddOns and C_AddOns.IsAddOnLoaded then
        local ok, loadedOrLoading, isLoaded = pcall(C_AddOns.IsAddOnLoaded, "GTFO")
        if ok and LoadedFlag(loadedOrLoading, isLoaded) then
            return true
        end
    end
    if IsAddOnLoaded then
        local ok, loadedOrLoading, isLoaded = pcall(IsAddOnLoaded, "GTFO")
        if ok and LoadedFlag(loadedOrLoading, isLoaded) then
            return true
        end
    end
    return false
end

local function GTFOEnabledForPlayer()
    local player = ns.SafeString(UnitName and UnitName("player"), nil)
    if not player then
        return false
    end
    if C_AddOns and C_AddOns.GetAddOnEnableState then
        local ok, state = pcall(C_AddOns.GetAddOnEnableState, "GTFO", player)
        local value = ok and ns.SafeNumber(state, 0) or 0
        if value and value > 0 then
            return true
        end
    end
    if GetAddOnEnableState then
        local ok, state = pcall(GetAddOnEnableState, player, "GTFO")
        local value = ok and ns.SafeNumber(state, 0) or 0
        if value and value > 0 then
            return true
        end
    end
    return false
end

function ns.IsGTFOActive()
    if GTFOLoaded() then
        return true
    end
    if GTFOEnabledForPlayer() then
        return true
    end
    if type(_G.GTFO) == "table" then
        return true
    end
    return false
end

function ns.IsPausedByGTFO()
    if not ns.state.gtfoActive then
        return false
    end
    if ns.db and ns.db.allowAlongsideGTFO then
        return false
    end
    return true
end

function ns.RefreshGTFOState()
    ns.state.gtfoActive = ns.IsGTFOActive()
    return ns.state.gtfoActive
end

function ns.ApplyGTFOState()
    ns.RefreshGTFOState()
    if ns.IsPausedByGTFO() then
        if ns.Detector and ns.Detector.Suspend then
            ns.Detector.Suspend()
        elseif ns.Detector and ns.Detector.SyncEvents then
            ns.Detector.SyncEvents()
        end
        if ns.UI and ns.UI.HideAlerts then
            ns.UI.HideAlerts()
        end
        if not ns.state.gtfoNoticeShown then
            ns.state.gtfoNoticeShown = true
            ns.Log(ns.L.GTFO_PAUSED)
        end
        return true
    end
    if ns.UI and ns.UI.Init then
        ns.UI.Init()
    end
    if ns.Detector and ns.Detector.Init then
        ns.Detector.Init()
    end
    return false
end

function ns.SetAllowAlongsideGTFO(allow)
    if not ns.db then
        return
    end
    ns.db.allowAlongsideGTFO = allow and true or false
    ns.ApplyGTFOState()
    if ns.db.allowAlongsideGTFO and ns.state.gtfoActive then
        ns.Log(ns.L.GTFO_OVERRIDE_ON)
    elseif ns.IsPausedByGTFO() then
        ns.Log(ns.L.GTFO_PAUSED)
    end
end

---------------------------------------------------------------------------
-- Slash Command Dispatcher (/xavoid)
---------------------------------------------------------------------------

local TIER_ALIASES = {
    high = "HIGH",
    crit = "HIGH",
    critical = "HIGH",
    std = "STD",
    standard = "STD",
    avoid = "STD",
    low = "LOW",
    minor = "LOW",
    ff = "FF",
    friendly = "FF",
}

function ns.HandleSlash(msg)
    local trimmed = ns.Trim(msg or "")
    local cmd, rest = match(trimmed, "^(%S+)%s*(.-)$")
    cmd = lower(cmd or "")
    rest = ns.Trim(rest or "")

    if cmd == "" or cmd == "config" or cmd == "options" or cmd == "settings" then
        if ns.Settings and ns.Settings.Open then
            ns.Settings.Open()
        end
        return
    end

    if cmd == "test" then
        if ns.IsPausedByGTFO and ns.IsPausedByGTFO() then
            ns.Log(ns.L.GTFO_PAUSED)
            return
        end
        local tier = TIER_ALIASES[lower(rest)] or "STD"
        if ns.Detector and ns.Detector.TriggerTest then
            ns.Detector.TriggerTest(tier)
        end
        return
    end

    if cmd == "mute" then
        ns.SetMuted(true)
        ns.Log(ns.L.MUTED_ON)
        return
    end

    if cmd == "unmute" then
        ns.SetMuted(false)
        ns.Log(ns.L.MUTED_OFF)
        return
    end

    if cmd == "log" then
        if rest == "clear" then
            if ns.Detector and ns.Detector.ClearLog then
                ns.Detector.ClearLog()
            end
            ns.Log(ns.L.LOG_CLEARED)
            return
        end
        if ns.Detector and ns.Detector.GetRecentLog then
            local entries = ns.Detector.GetRecentLog()
            if #entries == 0 then
                ns.Log(ns.L.LOG_EMPTY)
            else
                ns.Log(format("Recent hazards (%d):", #entries))
                local limit = #entries < 10 and #entries or 10
                for i = 1, limit do
                    local e = entries[i]
                    local idText = e.spellID and ("#" .. tostring(e.spellID)) or "ENV"
                    local dmgText = (e.amount and e.amount > 0) and format(" — %s (%.1f%% HP)", ns.FormatNumber(e.amount), e.hpPct or 0) or ""
                    ns.Log(format("[%s] %s (%s) [%s]%s", e.timeStr or "?", e.spellName or "?", idText, e.tier or "UNCAT", dmgText))
                end
            end
        end
        return
    end

    ns.Log(ns.L.SLASH_HELP)
end

---------------------------------------------------------------------------
-- Bootstrap Lifecycle
---------------------------------------------------------------------------

local bootFrame = CreateFrame("Frame")
bootFrame:RegisterEvent("ADDON_LOADED")
bootFrame:RegisterEvent("PLAYER_LOGIN")
bootFrame:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 == addonName then
            ns.InitDB()
            if ns.Settings and ns.Settings.Setup then
                ns.Settings.Setup()
            end
        elseif arg1 == "GTFO" and ns.state.initialized then
            ns.ApplyGTFOState()
        end
        return
    elseif event == "PLAYER_LOGIN" then
        ns.InitDB()
        if ns.Settings and ns.Settings.Setup then
            ns.Settings.Setup()
        end
        ns.ApplyGTFOState()
        ns.state.initialized = true
        self:UnregisterEvent("PLAYER_LOGIN")
    end
end)

-- Register /xavoid cleanly without overwriting any existing SLASH_ entries
if not _G.SlashCmdList["XIUSAVOID"] then
    _G.SLASH_XIUSAVOID1 = "/xavoid"
    _G.SLASH_XIUSAVOID2 = "/xiusavoid"
    _G.SlashCmdList["XIUSAVOID"] = function(msg)
        ns.HandleSlash(msg)
    end
end
