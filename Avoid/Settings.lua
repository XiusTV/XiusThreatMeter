--[[
    Xius Threat Meter — Avoid module Settings
    Lives as labeled sub-tabs on the Threat Meter settings page:
      1. Avoid Alerts (master enable/mute, 4 severity tiers, event filters, thresholds, suppressions)
      2. Avoid Audio (sound channel, per-tier kits, test buttons, screen-edge flash, alert badge)
      3. Avoid Rules (add/override/mute spellIDs without editing Lua)
      4. Avoid Log (25-entry captured hazard buffer with one-click Add/Mute buttons)
]]

local _, rootNS = ...
local ns = rootNS.Avoid
if not ns then
    return
end

local type = type
local pairs = pairs
local ipairs = ipairs
local tostring = tostring
local tonumber = tonumber
local floor = math.floor
local sort = table.sort
local insert = table.insert
local format = string.format

local CreateFrame = CreateFrame
local UIParent = UIParent

local Settings = {}
ns.Settings = Settings

local fallbackFrame = nil
local newSpellID = ""
local newRuleTier = "STD"
local newIgnoreTank = false

local SUB_TABS = {
    { id = "avoid", text = "Avoid Alerts" },
    { id = "avoidAudio", text = "Avoid Audio" },
    { id = "avoidRules", text = "Avoid Rules" },
    { id = "avoidLog", text = "Avoid Log" },
}

local TAB_ALIASES = {
    general = "avoid",
    alerts = "avoid",
    avoid = "avoid",
    audio = "avoidAudio",
    avoidAudio = "avoidAudio",
    rules = "avoidRules",
    avoidRules = "avoidRules",
    log = "avoidLog",
    avoidLog = "avoidLog",
}

local RULE_TIER_CHOICES = {
    { value = "HIGH", text = "High (Critical)" },
    { value = "STD", text = "Standard (Avoid)" },
    { value = "LOW", text = "Low (Minor)" },
    { value = "FF", text = "Friendly Fire" },
    { value = "MUTE", text = "Mute (Ignore Spell)" },
}

local function RefreshSettingsPage()
    local lib = ns.SettingsLib()
    if lib and lib.RefreshPage then
        lib:RefreshPage()
    end
end

local function GTFOLocked()
    return ns.IsPausedByGTFO and ns.IsPausedByGTFO()
end

local function LockOpts(opts)
    local out = {}
    if type(opts) == "table" then
        for k, v in pairs(opts) do
            out[k] = v
        end
    end
    out.disabled = GTFOLocked
    return out
end

local function AddGTFOStatus(api)
    if not (ns.state and ns.state.gtfoActive) then
        return
    end
    api:AddSection("GTFO")
    if GTFOLocked() then
        api:AddNote(ns.L.GTFO_STATUS)
    else
        api:AddNote("GTFO is enabled. Avoid alerts are running because Allow alongside GTFO is on.")
    end
    api:AddCheckbox("Allow alongside GTFO", function()
        return ns.db and ns.db.allowAlongsideGTFO == true
    end, function(v)
        if ns.SetAllowAlongsideGTFO then
            ns.SetAllowAlongsideGTFO(v)
        elseif ns.db then
            ns.db.allowAlongsideGTFO = v and true or false
        end
        RefreshSettingsPage()
    end, "Keep Xius Avoid alerts running even while GTFO is enabled. Leave this off to prevent duplicate warnings.", { width = "half" })
end

local function SoundDropdownItems()
    local out = {}
    if ns.Audio and ns.Audio.SOUND_PRESETS then
        for _, p in ipairs(ns.Audio.SOUND_PRESETS) do
            insert(out, { value = p.id, text = p.label })
        end
    end
    return out
end

---------------------------------------------------------------------------
-- Tab 1: Alerts & Tiers
---------------------------------------------------------------------------

local function BuildGeneralTab(api)
    local db = ns.db

    AddGTFOStatus(api)

    api:AddSection("General Status")
    api:AddCheckbox("Enable Xius Avoid", function()
        return db.enabled == true
    end, function(v)
        ns.SetEnabled(v)
        RefreshSettingsPage()
    end, "Master toggle. When disabled, all combat and aura listeners are unregistered.", LockOpts({ width = "half" }))

    api:AddCheckbox("Mute All Alerts", function()
        return db.muted == true
    end, function(v)
        ns.SetMuted(v)
    end, "Temporarily silence audio and visual alerts without disabling settings.", LockOpts({ width = "half" }))

    local modeText = (ns.Detector and ns.Detector.IsCLEUActive())
        and "Detection Mode: Combat Log + Player Aura"
        or "Detection Mode: Player Aura & Combat Fallback (Restricted Combat Log)"
    if GTFOLocked() then
        modeText = "Detection Mode: Paused (GTFO is enabled)"
    end
    api:AddNote(modeText)

    api:AddSection("Severity Tiers")
    for _, tier in ipairs(ns.TIER_ORDER) do
        local meta = ns.TIER_META[tier]
        if meta then
            api:AddCheckbox(meta.label, function()
                return db.tiers[tier] == true
            end, function(v)
                db.tiers[tier] = v and true or false
                if ns.Detector and ns.Detector.SyncEvents then
                    ns.Detector.SyncEvents()
                end
            end, "Enable or disable alerts in the " .. meta.label .. " severity category.", LockOpts({ width = "half" }))
        end
    end

    api:AddSection("Detection Events")
    api:AddCheckbox("Direct Spell Damage", function()
        return db.events.damage == true
    end, function(v)
        db.events.damage = v and true or false
        if ns.Detector then ns.Detector.SyncEvents() end
    end, "Detect direct avoidable spell hits (cleaves, breaths, explosions).", LockOpts({ width = "half" }))

    api:AddCheckbox("Periodic Ground / AoE Ticks", function()
        return db.events.periodic == true
    end, function(v)
        db.events.periodic = v and true or false
        if ns.Detector then ns.Detector.SyncEvents() end
    end, "Detect standing in fire, poison clouds, void zones, and periodic AoE.", LockOpts({ width = "half" }))

    api:AddCheckbox("Environmental Damage", function()
        return db.events.environmental == true
    end, function(v)
        db.events.environmental = v and true or false
        if ns.Detector then ns.Detector.SyncEvents() end
    end, "Detect lava, fire, slime, drowning, and fatigue damage.", LockOpts({ width = "half" }))

    api:AddCheckbox("Hazard Debuffs & Stacks", function()
        return db.events.aura == true
    end, function(v)
        db.events.aura = v and true or false
        if ns.Detector then ns.Detector.SyncEvents() end
    end, "Detect tracked ground/raid debuffs and stack thresholds.", LockOpts({ width = "half" }))

    api:AddCheckbox("Avoidable Spell Misses / Absorbs", function()
        return db.events.missed == true
    end, function(v)
        db.events.missed = v and true or false
        if ns.Detector then ns.Detector.SyncEvents() end
    end, "Alert even when a tracked hazard is absorbed, resisted, or immune.", LockOpts({ width = "half" }))

    api:AddSection("Thresholds & Throttling")
    api:AddSlider("Minimum % HP Threshold", 0, 25, 0.5, function()
        return db.minHpPercent or 1.0
    end, function(v)
        db.minHpPercent = v
        if ns.Detector and ns.Detector.SyncEvents then
            ns.Detector.SyncEvents()
        end
    end, "Ignore damage ticks smaller than this percentage of your maximum health.", LockOpts())

    api:AddSlider("Per-Spell Cooldown (sec)", 0.4, 3.0, 0.1, function()
        return db.throttle or 1.0
    end, function(v)
        db.throttle = v
        if ns.Detector and ns.Detector.SyncEvents then
            ns.Detector.SyncEvents()
        end
    end, "Minimum delay between repeated alerts for the same spell.", LockOpts())

    api:AddSection("Smart Suppression")
    api:AddCheckbox("Mute While Dead / Ghost", function()
        return db.suppress.dead == true
    end, function(v)
        db.suppress.dead = v and true or false
    end, "Suppress alerts while you are dead or a ghost.", LockOpts({ width = "half" }))

    api:AddCheckbox("Mute Out of Combat", function()
        return db.suppress.outOfCombat == true
    end, function(v)
        db.suppress.outOfCombat = v and true or false
    end, "Only trigger alerts while actively in combat.", LockOpts({ width = "half" }))

    api:AddCheckbox("Mute On Flight Path", function()
        return db.suppress.onTaxi == true
    end, function(v)
        db.suppress.onTaxi = v and true or false
    end, "Suppress alerts while traveling on a taxi flight path.", LockOpts({ width = "half" }))

    api:AddCheckbox("Mute In Safe / Resting Zones", function()
        return db.suppress.resting == true
    end, function(v)
        db.suppress.resting = v and true or false
    end, "Suppress alerts while resting in inns and sanctuary cities.", LockOpts({ width = "half" }))

    api:AddCheckbox("Exempt Tank Mechanics", function()
        return db.suppress.tankExempt == true
    end, function(v)
        db.suppress.tankExempt = v and true or false
    end, "Suppress frontal cleave/breath alerts marked tank-exempt when you are tanking.", LockOpts({ width = "half" }))

    api:AddSection("Avoid Defaults")
    api:AddButtonRow("Reset Avoid Defaults", "Reset", function()
        ns.ResetDefaults()
        RefreshSettingsPage()
    end, "Restore Avoid alert, audio, visual, and custom-rule settings to their original defaults.", LockOpts())
end

---------------------------------------------------------------------------
-- Tab 2: Audio & Visuals
---------------------------------------------------------------------------

local function BuildAudioVisualTab(api)
    local db = ns.db
    local soundItems = SoundDropdownItems()

    AddGTFOStatus(api)

    api:AddSection("Audio Alerts")
    api:AddCheckbox("Enable Audio Alerts", function()
        return db.audio.enabled == true
    end, function(v)
        db.audio.enabled = v and true or false
    end, "Play built-in WoW sound kits when a hazard triggers.", LockOpts())

    api:AddDropdown("Output Channel", ns.Audio and ns.Audio.CHANNELS or {}, function()
        return db.audio.channel or "Master"
    end, function(v)
        db.audio.channel = v
    end, "Audio mixer channel used for hazard alert sounds.", LockOpts())

    for _, tier in ipairs(ns.TIER_ORDER) do
        local meta = ns.TIER_META[tier]
        if meta then
            api:AddCheckbox(meta.short .. " Audio", function()
                return db.audio.tiers[tier] ~= false
            end, function(v)
                db.audio.tiers[tier] = v and true or false
            end, "Enable sound playback for " .. meta.label .. " hazards.", LockOpts({ width = "half" }))

            api:AddDropdown(meta.short .. " Sound", soundItems, function()
                return db.audio.sounds[tier] or meta.defaultSound
            end, function(v)
                db.audio.sounds[tier] = tonumber(v) or meta.defaultSound
                if ns.Audio then ns.Audio.Test(tier) end
            end, "Built-in WoW sound kit for " .. meta.label .. ".", LockOpts({ width = "half" }))
        end
    end

    if GTFOLocked() then
        api:AddNote("Test alerts are unavailable while GTFO is enabled.")
    else
        api:AddButtonGroup({
            gap = 6,
            buttons = {
                { text = "Test High", width = 92, onClick = function() if ns.Detector then ns.Detector.TriggerTest("HIGH") end end },
                { text = "Test Standard", width = 104, onClick = function() if ns.Detector then ns.Detector.TriggerTest("STD") end end },
                { text = "Test Low", width = 88, onClick = function() if ns.Detector then ns.Detector.TriggerTest("LOW") end end },
                { text = "Test Friendly", width = 104, onClick = function() if ns.Detector then ns.Detector.TriggerTest("FF") end end },
            },
        })
    end

    api:AddSection("Visual Warnings")
    api:AddCheckbox("Screen-Edge Vignette Flash", function()
        return db.visual.flashEnabled == true
    end, function(v)
        db.visual.flashEnabled = v and true or false
    end, "Briefly pulse color-coded screen edges on hazard hits (red=High, amber=Std, blue=FF).", LockOpts({ width = "half" }))

    api:AddSlider("Flash Intensity", 0.10, 0.75, 0.05, function()
        return db.visual.flashAlpha or 0.35
    end, function(v)
        db.visual.flashAlpha = v
    end, "Maximum opacity of the screen-edge flash.", LockOpts({ width = "half" }))

    api:AddCheckbox("Avoid Alert Badge", function()
        return db.visual.badgeEnabled == true
    end, function(v)
        db.visual.badgeEnabled = v and true or false
    end, "Show a compact Mover-positioned badge with spell icon and tick damage.", LockOpts({ width = "half" }))

    api:AddSlider("Badge Duration (sec)", 1.0, 5.0, 0.5, function()
        return db.visual.badgeDuration or 2.5
    end, function(v)
        db.visual.badgeDuration = v
    end, "How long the alert badge stays visible after the last hazard tick.", LockOpts({ width = "half" }))

    api:AddCheckbox("Chat / Combat Warning Print", function()
        return db.visual.chatAlert == true
    end, function(v)
        db.visual.chatAlert = v and true or false
    end, "Print a short color-coded hazard line to your chat frame (off by default).", LockOpts())
end

---------------------------------------------------------------------------
-- Tab 3: Custom Spell Rules
---------------------------------------------------------------------------

local function BuildRulesTab(api)
    local db = ns.db

    AddGTFOStatus(api)

    api:AddSection("Add or Override Spell Rule")
    api:AddNote("Override any built-in hazard, mute noisy spells, or add new WoW: Forever mechanics by Spell ID.")

    api:AddEditBox("Spell ID", function()
        return newSpellID
    end, function(v)
        newSpellID = ns.Trim(v or "")
    end, "Numeric WoW Spell ID (e.g., 19695).", LockOpts({ width = "half" }))

    api:AddDropdown("Severity / Action", RULE_TIER_CHOICES, function()
        return newRuleTier
    end, function(v)
        newRuleTier = v or "STD"
    end, "Assign a severity tier or Mute to ignore this spell.", LockOpts({ width = "half" }))

    api:AddCheckbox("Ignore When Tanking", function()
        return newIgnoreTank
    end, function(v)
        newIgnoreTank = v and true or false
    end, "Exempt this spell when you are actively tanking.", LockOpts({ width = "half" }))

    api:AddButtonRow("Save Custom Rule", "Add / Update", function()
        local id = tonumber(newSpellID)
        if not id or id <= 0 then
            ns.Log("Enter a valid numeric Spell ID.", true)
            return
        end
        id = floor(id)
        ns.SetCustomRule(id, newRuleTier, { ignoreIfTank = newIgnoreTank })
        newSpellID = ""
        ns.Log(format("Saved custom rule for #%d (%s).", id, newRuleTier))
        RefreshSettingsPage()
    end, "Add or update the custom rule for the entered Spell ID.", LockOpts())

    api:AddSection("Active Custom Rules")
    local ids = {}
    for id in pairs(db.customRules or {}) do
        insert(ids, id)
    end
    sort(ids)

    if #ids == 0 then
        api:AddNote("No custom spell rules configured yet. Use the form above or promote hits from the Recent Log tab.")
        return
    end

    for _, id in ipairs(ids) do
        local rule = db.customRules[id]
        local spellName = (rule and rule.name) or ns.GetSpellMeta(id)
        local tierLabel = (rule and rule.tier) or "STD"
        local extra = (rule and rule.ignoreIfTank) and " [Tank Exempt]" or ""
        local rowLabel = format("#%d  %s  (%s)%s", id, spellName, tierLabel, extra)
        api:AddButtonRow(rowLabel, "Remove", function()
            ns.RemoveCustomRule(id)
            RefreshSettingsPage()
        end, nil, LockOpts())
    end
end

---------------------------------------------------------------------------
-- Tab 4: Recent Hazard Log (25-Entry Ring Buffer)
---------------------------------------------------------------------------

local function BuildLogTab(api)
    AddGTFOStatus(api)
    api:AddSection("Recent Hazard Log (Last 25 Hits)")
    api:AddNote("Captures triggered hazards and uncategorized periodic/AoE hits so new WoW: Forever mechanics can be added in one click.")

    local entries = ns.Detector and ns.Detector.GetRecentLog() or {}
    api:AddButtonGroup({
        gap = 6,
        buttons = {
            {
                text = "Refresh Log",
                width = 104,
                onClick = function()
                    RefreshSettingsPage()
                end,
            },
            {
                text = "Clear Log",
                width = 96,
                onClick = function()
                    if ns.Detector then ns.Detector.ClearLog() end
                    RefreshSettingsPage()
                end,
            },
        },
    })

    if #entries == 0 then
        api:AddNote("No recent hazard hits recorded this session.")
        return
    end

    for _, e in ipairs(entries) do
        local idStr = e.spellID and ("#" .. tostring(e.spellID)) or "ENV"
        local dmgStr = (e.amount and e.amount > 0)
            and format(" -%s (%.1f%%)", ns.FormatNumber(e.amount), e.hpPct or 0)
            or ""
        local line = format("[%s] %s (%s) [%s]%s", e.timeStr or "?", e.spellName or "?", idStr, e.tier or "UNCAT", dmgStr)
        if e.spellID then
            local sid = e.spellID
            local sname = e.spellName
            api:AddNote(line)
            api:AddButtonGroup({
                gap = 4,
                buttons = {
                    {
                        text = "+ High",
                        width = 68,
                        onClick = function()
                            ns.SetCustomRule(sid, "HIGH", { name = sname })
                            ns.Log(format("Added #%d (%s) as High.", sid, sname or "?"))
                            RefreshSettingsPage()
                        end,
                    },
                    {
                        text = "+ Std",
                        width = 64,
                        onClick = function()
                            ns.SetCustomRule(sid, "STD", { name = sname })
                            ns.Log(format("Added #%d (%s) as Standard.", sid, sname or "?"))
                            RefreshSettingsPage()
                        end,
                    },
                    {
                        text = "Mute",
                        width = 64,
                        onClick = function()
                            ns.SetCustomRule(sid, "MUTE", { name = sname })
                            ns.Log(format("Muted #%d (%s).", sid, sname or "?"))
                            RefreshSettingsPage()
                        end,
                    },
                },
            })
        else
            api:AddNote(line)
        end
    end
end

---------------------------------------------------------------------------
-- Threat Meter page builders & Standalone Fallback
---------------------------------------------------------------------------

function Settings.ResolveTab(tabId)
    if type(tabId) ~= "string" or tabId == "" then
        return "avoid"
    end
    return TAB_ALIASES[tabId] or TAB_ALIASES[string.lower(tabId)] or tabId
end

function Settings.BuildTab(api, tabId)
    if ns.RefreshGTFOState then
        ns.RefreshGTFOState()
    end
    if not ns.db then
        api:AddNote("Xius Avoid is initializing...")
        return
    end
    local tab = Settings.ResolveTab(tabId)
    if tab == "avoidAudio" then
        BuildAudioVisualTab(api)
    elseif tab == "avoidRules" then
        BuildRulesTab(api)
    elseif tab == "avoidLog" then
        BuildLogTab(api)
    else
        BuildGeneralTab(api)
    end
end

function Settings.Setup()
    Settings.registered = true
end

local function EnsureFallback()
    if fallbackFrame then
        return fallbackFrame
    end
    local f = CreateFrame("Frame", "XiusAvoidFallbackOptions", UIParent, _G.BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(370, 190)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    if f.SetBackdrop then
        f:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            edgeSize = 1,
        })
        f:SetBackdropColor(0.06, 0.06, 0.08, 0.90)
        f:SetBackdropBorderColor(0.29, 0.29, 0.31, 0.95)
    end
    local closeBtn = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    closeBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -4, -4)
    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOP", 0, -16)
    title:SetText("Xius Avoid")
    title:SetTextColor(1.0, 0.82, 0.0)
    local note = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    note:SetPoint("TOP", 0, -48)
    note:SetWidth(330)
    note:SetText("Enable XiusCore for the full tabbed settings panel, live theming, and Mover integration.\n\nCommands:\n/xavoid test [high|std|low|ff]\n/xavoid mute | /xavoid unmute | /xavoid log")
    f:Hide()
    fallbackFrame = f
    return f
end

function Settings.Open(subTab)
    local lib = ns.SettingsLib()
    local tab = Settings.ResolveTab(subTab)
    if lib then
        if lib.OpenModule then
            lib:OpenModule("Threat", tab)
            return
        end
        if lib.Open then
            lib:Open("Threat", tab)
            return
        end
    end
    EnsureFallback():Show()
end

Settings.SUB_TABS = SUB_TABS
