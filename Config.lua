--[[
    Xius Threat Meter - Config.lua
    Saved settings, colors and shared styling helpers.
]]

local addonName, ns = ...
local ADDON, NS = addonName, ns

-- Canonical ns tables: keep file-scope locals under Lua 5.1's safe budget.
NS.State = NS.State or {}
NS.Fn = NS.Fn or {}
NS.Data = NS.Data or {}
NS.UI = NS.UI or {}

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

NS.VERSION = "1.9.3"
NS.STYLE_VERSION = 15
NS.FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
NS.WHITE = "Interface\\Buttons\\WHITE8X8"
NS.ICON = "Interface\\Icons\\Ability_Warrior_Challenge"

NS.COLOR = {
    gold = { 1, 209 / 255, 0, 1 },
    goldLine = { 0.85, 0.68, 0.20, 0.95 },
    window = { 0, 0, 0 }, -- DamageMeter body fill (0, 0, 0, bgAlpha)
    frameEdge = { 0.08, 0.06, 0.04, 0.95 }, -- subtle 1px dark outer hairline
    hairline = { 0, 0, 0, 0.9 }, -- 1px row hairline
    rowEdge = { 0, 0, 0, 0.9 },
    menuBg = { 0.05, 0.05, 0.06, 0.96 },
    pet = { 0.35, 0.75, 0.35 },
    warn = { 1, 0.25, 0.20, 1 },
    tankSafe = { 0.18, 0.78, 0.36 },
    tankSafeBorder = { 1, 0.85, 0.25, 0.62 },
    tankAmber = { 0.96, 0.62, 0.12 },
    tankRed = { 0.90, 0.20, 0.18 },
}

NS.DEFAULTS = {
    point = { "CENTER", "CENTER", 300, 0 },
    width = 250,
    height = 190,
    hidden = false,
    locked = false,
    minimized = false,
    mode = "target",
    scale = 1,
    bgAlpha = 0.96,
    barHeight = 19,
    barSpacing = 1,
    showIcons = true,
    classColors = true,
    showPets = true,
    warnPets = true,
    showValues = true,
    showTPS = true,
    barGrowth = "down",
    sortOrder = "desc",
    showSolo = true,
    showParty = true,
    showRaid = true,
    hideOutOfCombat = false,
    hideWhileResting = false,
    onlyWithThreat = false,
    onlyInGroup = false,
    warnEnabled = true,
    warnThreshold = 90,
    warnVisual = true,
    warnSound = true,
    fontSize = 10,
    barTexture = "blizzard",
    roleMode = "auto",
    pullThresholdMode = "auto",
    showPullTick = true,
    tankModeHighlight = true,
    tankModeFillOverride = false,
    enableAbilityThreatEstimator = true,
    abilityWindowShown = false,
    abilityWindowPoint = { "CENTER", "CENTER", 0, 40 },
    abilityWindowWidth = 540,
    abilityWindowHeight = 360,
    abilityHighestRankOnly = true,
}

NS.HUD_BORDER = { 0, 0, 0, 0 }
-- Main window: solid black fill only. The 1px outer hairline is an overlay
-- (NS.ApplyHudChrome) so the header can sit flush at 0px inset.
NS.HAIRLINE_BACKDROP = {
    bgFile = NS.WHITE,
    tile = false,
    insets = { left = 0, right = 0, top = 0, bottom = 0 },
}
NS.HEADER_BACKDROP = {
    bgFile = NS.WHITE,
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = false,
    edgeSize = 10,
    insets = { left = 2, right = 2, top = 2, bottom = 2 },
}
-- Rounded Blizzard-style beveled header buttons ([v], [T], [Gear], [-]).
NS.HEADER_BUTTON_BACKDROP = {
    bgFile = NS.WHITE,
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = false,
    edgeSize = 9,
    insets = { left = 2, right = 2, top = 2, bottom = 2 },
}
NS.BUTTON_BORDER = { 0.78, 0.76, 0.72, 0.95 }
NS.BUTTON_BORDER_RED = { 0.64, 0.56, 0.50, 0.92 }
NS.BACKDROP_MENU = {
    bgFile = NS.WHITE,
    edgeFile = NS.WHITE,
    tile = false,
    edgeSize = 1,
    insets = { left = 1, right = 1, top = 1, bottom = 1 },
}

NS.BACKDROP_TEMPLATE = BackdropTemplateMixin and "BackdropTemplate" or nil

local function CopyValue(v)
    if type(v) ~= "table" then
        return v
    end
    local t = {}
    for k, val in pairs(v) do
        t[k] = CopyValue(val)
    end
    return t
end

-- Xius Core keeps this addon's settings on XiusUIDB.threat and copies that
-- table when a profile changes. Saved variables then replace the global, so
-- rejoin the two tables here. The meter table is what the last session saved.
function NS.BindCoreDB()
    if type(XiusThreatMeterDB) ~= "table" then
        XiusThreatMeterDB = {}
    end
    if type(XiusUIDB) ~= "table" then
        return XiusThreatMeterDB
    end
    if type(XiusUIDB.threat) ~= "table" then
        XiusUIDB.threat = {}
    end
    local core = XiusUIDB.threat
    local live = XiusThreatMeterDB
    if live ~= core then
        local coreHas = next(core) ~= nil
        local liveHas = next(live) ~= nil
        if liveHas or not coreHas then
            for key in pairs(core) do
                core[key] = nil
            end
            for key, value in pairs(live) do
                core[key] = value
            end
        end
        XiusThreatMeterDB = core
    end
    return XiusThreatMeterDB
end

-- Merge defaults only into missing keys. Never overwrite a saved 0/false/"" with nil.
function NS.EnsureDefaults(db)
    db = db or NS.db
    if type(db) ~= "table" then
        return
    end
    for k, v in pairs(NS.DEFAULTS) do
        if db[k] == nil then
            db[k] = CopyValue(v)
        end
    end
end

function NS.InitDB()
    local db = NS.BindCoreDB()
    if type(db) ~= "table" then
        db = {}
        XiusThreatMeterDB = db
    end
    -- Legacy: onlyInGroup true with no showSolo key means solo was off.
    if db.showSolo == nil and db.onlyInGroup == true then
        db.showSolo = false
    end
    NS.EnsureDefaults(db)
    if (db.styleVersion or 0) < NS.STYLE_VERSION or not db.migratedDamageDoneV11 then
        -- Migrate prior flat-grey / 1.0 / 0.82 defaults cleanly to DamageMeter pure-black (0,0,0,0.85) look
        if type(db.bgAlpha) ~= "number" or db.bgAlpha >= 0.99 or math.abs(db.bgAlpha - 0.82) < 0.005 then
            db.bgAlpha = NS.DEFAULTS.bgAlpha
        end
        db.bgOpacity = nil
        db.bgColor = nil
        db.borderColor = nil
        db.styleVersion = NS.STYLE_VERSION
        db.migratedDamageDoneV11 = true
    end
    -- v14: translucent DamageMeter header + rounded atlas buttons (visual knobs only).
    if not db.migratedRoundedV14 then
        db.bgAlpha = NS.DEFAULTS.bgAlpha
        db.barHeight = NS.DEFAULTS.barHeight
        db.barSpacing = NS.DEFAULTS.barSpacing
        db.fontSize = NS.DEFAULTS.fontSize
        db.migratedRoundedV14 = true
    end
    -- v15: 22px header / 16x16 buttons / softer gold edges (visual knobs only).
    if not db.migratedPixelV15 then
        db.migratedPixelV15 = true
        db.styleVersion = NS.STYLE_VERSION
    end
    NS.db = db
    NS.State.db = db
end

function NS.ResetLayout()
    local db = NS.db
    db.point = CopyValue(NS.DEFAULTS.point)
    db.width = NS.DEFAULTS.width
    db.height = NS.DEFAULTS.height
    db.minimized = false
    db.hidden = false
end

function NS.ResetDefaults()
    local db = NS.db
    if not db then
        return
    end
    for k, v in pairs(NS.DEFAULTS) do
        db[k] = CopyValue(v)
    end
    db.styleVersion = NS.STYLE_VERSION
end

----------------------------------------------------------------------
-- Drawing helpers
----------------------------------------------------------------------

local function SettingsLib()
    return _G.XiusCoreSettingsLib or _G.XiusUISettingsLib
end

-- Shared charcoal + gold chrome from XiusCore (XiusUISettingsLib).
function NS.ApplyDarkBackdrop(frame, withGoldBorder)
    local lib = SettingsLib()
    if lib and lib.ApplyDarkBackdrop then
        return lib:ApplyDarkBackdrop(frame, withGoldBorder and true or false)
    end
    if not frame or not frame.SetBackdrop then
        return false
    end
    if withGoldBorder then
        frame:SetBackdrop({
            bgFile = NS.WHITE,
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = false,
            edgeSize = 12,
            insets = { left = 3, right = 3, top = 3, bottom = 3 },
        })
        frame:SetBackdropColor(0.07, 0.06, 0.06, 0.96)
        frame:SetBackdropBorderColor(1, 209 / 255, 0, 0.85)
    else
        frame:SetBackdrop(NS.BACKDROP_MENU)
        frame:SetBackdropColor(0.06, 0.06, 0.08, 0.98)
        frame:SetBackdropBorderColor(0.45, 0.35, 0.16, 0.9)
    end
    return true
end

function NS.ApplyBackdrop(frame, backdrop, bg, border)
    if not frame or not frame.SetBackdrop then
        return
    end
    -- Prefer shared dark chrome when the caller asks for the suite menu look.
    if backdrop == NS.BACKDROP_MENU or backdrop == NS.HEADER_BACKDROP then
        if NS.ApplyDarkBackdrop(frame, true) then
            return
        end
    end
    frame:SetBackdrop(backdrop)
    if bg then
        frame:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 1)
    end
    if border then
        frame:SetBackdropBorderColor(border[1], border[2], border[3], border[4] or 1)
    end
end

-- Blizzard DamageMeter atlas fallbacks (used before the live window is ready).
-- Button atlases are the FULL chrome (frame + glyph) from WowStyle1/2 / quest-tracker.
-- Pixel fallbacks match DamageMeterSessionWindow1: 22px header, 16x16 buttons, 3px gaps.
NS.Data.DM_CHROME = {
    HEADER_ATLAS = "ui-damagemeters-header-bar",
    BODY_ATLAS = "damagemeters-background",
    HEADER_ALPHA = 0.42,
    HEADER_HEIGHT = 22,
    EDGE_ALPHA = 0.65,
    BUTTON_SIZE = 16,
    BUTTON_GAP = 3,
    GEAR_ICON = 13,
    ARROW_ICON = 10,
    MODE_FONT = 12,
    -- WowStyle1ArrowDropdown (left [v]) — prefer shadowless (no bloom)
    ARROW = "common-dropdown-a-button-shadowless",
    ARROW_HOVER = "common-dropdown-a-button-hover-shadowless",
    ARROW_PRESSED = "common-dropdown-a-button-pressed-shadowless",
    ARROW_FALLBACK = "common-dropdown-a-button",
    -- WowStyle2 session/icon button ([T]/[C]) — needs >=28px width (9-slice L/R=12)
    SQUARE = "common-dropdown-c-button",
    SQUARE_HOVER = "common-dropdown-c-button-hover-1",
    SQUARE_PRESSED = "common-dropdown-c-button-pressed-1",
    SQUARE_SIZE = 28,
    -- Settings gear (DamageMeterSettingsDropdownButton) — try shadowless then plain
    SETTINGS = "common-dropdown-a-button-settings-shadowless",
    SETTINGS_HOVER = "common-dropdown-a-button-settings-hover-shadowless",
    SETTINGS_PRESSED = "common-dropdown-a-button-settings-pressed-shadowless",
    SETTINGS_ALT = "common-dropdown-a-button-settings",
    SETTINGS_ALT_HOVER = "common-dropdown-a-button-settings-hover",
    SETTINGS_ALT_PRESSED = "common-dropdown-a-button-settings-pressed",
    -- Minimize / expand (perfect match on Forever)
    MINIMIZE = "ui-questtrackerbutton-collapse-all",
    MINIMIZE_PRESSED = "ui-questtrackerbutton-collapse-all-pressed",
    EXPAND = "ui-questtrackerbutton-expand-all",
    EXPAND_PRESSED = "ui-questtrackerbutton-expand-all-pressed",
}

-- Safe atlas apply: returns true only when SetAtlas succeeds.
function NS.TrySetAtlas(tex, atlas, useSize)
    if not tex or type(atlas) ~= "string" or atlas == "" or not tex.SetAtlas then
        return false
    end
    return pcall(tex.SetAtlas, tex, atlas, useSize and true or false) and true or false
end

function NS.ApplyHudChrome(frame)
    -- Texture-only body fill + optional hairline. No SetBackdrop (secret-size safe).
    if not frame then
        return
    end
    local alpha = (NS.db and NS.db.bgAlpha) or NS.DEFAULTS.bgAlpha or 0.96
    local c = NS.COLOR.window
    local e = NS.COLOR.frameEdge
    local lib = _G.XiusCoreSettingsLib or _G.XiusUISettingsLib
    local classic = lib and lib.IsClassicTheme and lib:IsClassicTheme() or false
    if not frame.bodyFill then
        local fill = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
        fill:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
        fill:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
        fill:SetTexture(NS.WHITE)
        frame.bodyFill = fill
        -- Prefer Blizzard body atlas when present; keep solid black underneath as fallback.
        local bodyAtlas = frame:CreateTexture(nil, "BACKGROUND", nil, -7)
        bodyAtlas:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
        bodyAtlas:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
        if not NS.TrySetAtlas(bodyAtlas, NS.Data.DM_CHROME.BODY_ATLAS, false) then
            bodyAtlas:Hide()
        else
            bodyAtlas:SetVertexColor(1, 1, 1, 1)
            bodyAtlas:SetAlpha(alpha)
        end
        frame.bodyAtlas = bodyAtlas
    end
    local hasBodyAtlas = frame.bodyAtlas and frame.bodyAtlas:IsShown()
    frame.bodyFill:SetVertexColor(c[1], c[2], c[3], hasBodyAtlas and (alpha * 0.55) or alpha)
    if hasBodyAtlas then
        frame.bodyAtlas:SetAlpha(alpha)
    end
    frame.appliedAlpha = alpha
    if not frame.hairline then
        local h = CreateFrame("Frame", nil, frame)
        h:SetAllPoints(frame)
        h:SetFrameLevel(frame:GetFrameLevel() + 25)
        local function Line(p1, p2, w, ht)
            local t = h:CreateTexture(nil, "OVERLAY", nil, 7)
            t:SetTexture(NS.WHITE)
            t:SetVertexColor(e[1], e[2], e[3], e[4])
            t:SetPoint(p1, h, p1, 0, 0)
            t:SetPoint(p2, h, p2, 0, 0)
            if w then t:SetWidth(w) end
            if ht then t:SetHeight(ht) end
            return t
        end
        h.bottom = Line("BOTTOMLEFT", "BOTTOMRIGHT", nil, 1)
        h.left = Line("TOPLEFT", "BOTTOMLEFT", 1, nil)
        h.right = Line("TOPRIGHT", "BOTTOMRIGHT", 1, nil)
        frame.hairline = h
    end
    -- In Blizzard Modern, DamageMeter's body atlas already provides the exact edge chrome;
    -- hide the extra overlay hairline so Threat matches Damage Done with zero double border.
    if frame.hairline then
        if classic or not hasBodyAtlas then
            local er, eg, eb, ea = e[1], e[2], e[3], e[4]
            if classic then
                er, eg, eb, ea = 0.86, 0.72, 0.34, 0.85
            end
            if frame.hairline.bottom then frame.hairline.bottom:SetVertexColor(er, eg, eb, ea) end
            if frame.hairline.left then frame.hairline.left:SetVertexColor(er, eg, eb, ea) end
            if frame.hairline.right then frame.hairline.right:SetVertexColor(er, eg, eb, ea) end
            frame.hairline:Show()
        else
            frame.hairline:Hide()
        end
    end
    frame._xiusHudEdge = true
end

function NS.ApplyTitleBarTheme(bar)
    if not bar then
        return
    end
    local lib = _G.XiusCoreSettingsLib or _G.XiusUISettingsLib
    local classic = lib and lib.IsClassicTheme and lib:IsClassicTheme() or false
    local hasAtlas = bar.clonedBg and bar.clonedBg:IsShown()
    local ea = NS.Data.DM_CHROME.EDGE_ALPHA or 0.65

    if not classic and hasAtlas then
        -- Blizzard Modern: let Blizzard's ui-damagemeters-header-bar atlas draw the exact
        -- Damage Done header chrome with zero extra gold top/bottom lines layered over it.
        if bar.fallbackFill then bar.fallbackFill:Hide() end
        if bar.fallbackTop then bar.fallbackTop:Hide() end
        if bar.fallbackGlow then bar.fallbackGlow:Hide() end
        if bar.topEdge then bar.topEdge:Hide() end
        if bar.bottomEdge then bar.bottomEdge:Hide() end
    else
        if bar.fallbackFill then bar.fallbackFill:Show() end
        if bar.fallbackTop then bar.fallbackTop:Show() end
        if bar.fallbackGlow then bar.fallbackGlow:Show() end
        if bar.topEdge then
            bar.topEdge:SetVertexColor(0.86, 0.72, 0.34, classic and 0.90 or ea)
            bar.topEdge:Show()
        end
        if bar.bottomEdge then
            bar.bottomEdge:SetVertexColor(0.78, 0.64, 0.30, classic and 0.85 or ea)
            bar.bottomEdge:Show()
        end
    end
end

function NS.SetFont(fs, size, flags)
    fs:SetFont(NS.FONT, size, flags or "")
    if flags and flags ~= "" then
        fs:SetShadowOffset(0, 0)
    else
        fs:SetShadowColor(0, 0, 0, 1)
        fs:SetShadowOffset(1, -1)
    end
end

function NS.Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cffFFD100[Xius Threat Meter]|r " .. tostring(msg))
end

function NS.SolidTexture(parent, layer, sublevel, c, a)
    local t = parent:CreateTexture(nil, layer, nil, sublevel or 0)
    t:SetTexture(NS.WHITE)
    t:SetVertexColor(c[1], c[2], c[3], a or c[4] or 1)
    return t
end

-- orientation "VERTICAL": c1 = bottom, c2 = top. "HORIZONTAL": c1 = left, c2 = right.
local gradientMode -- 1 = SetGradient(CreateColor), 2 = SetGradientAlpha, 3 = SetVertexColor
local gradC1, gradC2 -- hoisted ColorMixin objects reused across bar renders (zero combat heap churn)

local function ApplyRawGradient(tex, orientation, r1, g1, b1, a1, r2, g2, b2, a2)
    if not gradientMode then
        if CreateColor and tex.SetGradient then
            gradC1 = gradC1 or CreateColor(1, 1, 1, 1)
            gradC2 = gradC2 or CreateColor(1, 1, 1, 1)
            gradC1:SetRGBA(r1, g1, b1, a1)
            gradC2:SetRGBA(r2, g2, b2, a2)
            if pcall(tex.SetGradient, tex, orientation, gradC1, gradC2) then
                gradientMode = 1
                return
            end
        end
        if tex.SetGradientAlpha and pcall(tex.SetGradientAlpha, tex, orientation, r1, g1, b1, a1, r2, g2, b2, a2) then
            gradientMode = 2
            return
        else
            gradientMode = 3
        end
    end
    if gradientMode == 1 then
        gradC1:SetRGBA(r1, g1, b1, a1)
        gradC2:SetRGBA(r2, g2, b2, a2)
        tex:SetGradient(orientation, gradC1, gradC2)
    elseif gradientMode == 2 then
        tex:SetGradientAlpha(orientation, r1, g1, b1, a1, r2, g2, b2, a2)
    else
        tex:SetVertexColor(r2, g2, b2, a2)
    end
end

function NS.SetGradient(tex, orientation, c1, a1, c2, a2)
    tex:SetTexture(NS.WHITE)
    tex:SetVertexColor(1, 1, 1, 1)
    ApplyRawGradient(tex, orientation, c1[1], c1[2], c1[3], a1, c2[1], c2[2], c2[3], a2)
end

-- bgTex tracks the body region under the header (minimize toggle hides/shows it).
function NS.CreateWindowBackground(frame, headerHeight)
    frame.bgTex = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
    frame.bgTex:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -(headerHeight or 23))
    frame.bgTex:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
    frame.bgTex:SetColorTexture(0, 0, 0, 0)
end

function NS.SetWindowAlpha(frame, alpha)
    if not frame or frame.appliedAlpha == alpha then
        return
    end
    frame.appliedAlpha = alpha
    local c = NS.COLOR.window
    if frame.bodyFill then
        frame.bodyFill:SetVertexColor(c[1], c[2], c[3], alpha)
    end
    if frame.bodyAtlas and frame.bodyAtlas:IsShown() then
        frame.bodyAtlas:SetAlpha(alpha)
    end
end

-- Translucent charcoal header (~0.42 alpha) with soft gold accents (~0.65).
-- Applies Blizzard header atlas immediately so it never looks like an opaque brown box.
-- No BackdropTemplate (secret-size safe).
function NS.CreateTitleBar(frame, height)
    local bar = CreateFrame("Frame", nil, frame)
    bar:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    bar:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
    bar:SetHeight(height or NS.Data.DM_CHROME.HEADER_HEIGHT or 22)

    local ha = NS.Data.DM_CHROME.HEADER_ALPHA
    local ea = NS.Data.DM_CHROME.EDGE_ALPHA or 0.65
    -- Dark translucent charcoal (Damage Done lets terrain show through; not bright bronze)
    local fill = bar:CreateTexture(nil, "BACKGROUND", nil, 0)
    fill:SetAllPoints(bar)
    NS.SetGradient(fill, "VERTICAL", { 0.06, 0.05, 0.05 }, ha, { 0.12, 0.11, 0.10 }, ha)
    bar.fallbackFill = fill

    -- Blizzard header atlas (exact fallback before live clone)
    local clonedBg = bar:CreateTexture(nil, "BACKGROUND", nil, 1)
    clonedBg:SetAllPoints(bar)
    if NS.TrySetAtlas(clonedBg, NS.Data.DM_CHROME.HEADER_ATLAS, false) then
        clonedBg:SetVertexColor(1, 1, 1, 1)
        clonedBg:SetAlpha(ha)
        clonedBg:Show()
    else
        clonedBg:Hide()
    end
    bar.clonedBg = clonedBg

    local topSheen = bar:CreateTexture(nil, "BACKGROUND", nil, 2)
    topSheen:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
    topSheen:SetPoint("TOPRIGHT", bar, "TOPRIGHT", 0, 0)
    topSheen:SetHeight(4)
    NS.SetGradient(topSheen, "VERTICAL", { 0.32, 0.30, 0.26 }, 0.0, { 0.45, 0.40, 0.32 }, 0.10)
    bar.fallbackTop = topSheen

    local bottomGlow = bar:CreateTexture(nil, "BACKGROUND", nil, 2)
    bottomGlow:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 0, 1)
    bottomGlow:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 0, 1)
    bottomGlow:SetHeight(3)
    -- Cool soft edge like Damage Done (not bright gold wash)
    NS.SetGradient(bottomGlow, "VERTICAL", { 0.30, 0.38, 0.46 }, 0.16, { 0.10, 0.10, 0.12 }, 0.0)
    bar.fallbackGlow = bottomGlow

    -- Soft gold top + bottom accents (alpha ~0.65) so they blend into terrain.
    local edgeLayer = CreateFrame("Frame", nil, bar)
    edgeLayer:SetAllPoints(bar)
    edgeLayer:SetFrameLevel(bar:GetFrameLevel() + 30)
    local topEdge = edgeLayer:CreateTexture(nil, "OVERLAY", nil, 7)
    topEdge:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
    topEdge:SetPoint("TOPRIGHT", bar, "TOPRIGHT", 0, 0)
    topEdge:SetHeight(1)
    topEdge:SetTexture(NS.WHITE)
    topEdge:SetVertexColor(0.78, 0.62, 0.28, ea)
    bar.topEdge = topEdge

    local bottomEdge = edgeLayer:CreateTexture(nil, "OVERLAY", nil, 7)
    bottomEdge:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 0, 0)
    bottomEdge:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 0, 0)
    bottomEdge:SetHeight(1)
    bottomEdge:SetTexture(NS.WHITE)
    bottomEdge:SetVertexColor(0.72, 0.58, 0.28, ea)
    bar.bottomEdge = bottomEdge
    bar.edgeLayer = edgeLayer

    NS.ApplyTitleBarTheme(bar)
    local lib = _G.XiusCoreSettingsLib or _G.XiusUISettingsLib
    if lib and lib.RegisterThemeCallback then
        lib:RegisterThemeCallback("ThreatMeterWindow", function()
            NS.ApplyHudChrome(frame)
            NS.ApplyTitleBarTheme(bar)
        end)
    end

    return bar
end

-- Try atlases in order until one sticks.
function NS.TrySetAtlasList(tex, names, useSize)
    if type(names) ~= "table" then
        return NS.TrySetAtlas(tex, names, useSize)
    end
    for i = 1, #names do
        if NS.TrySetAtlas(tex, names[i], useSize) then
            return names[i]
        end
    end
    return nil
end

-- Apply Blizzard DamageMeter button atlases as the full button chrome (no custom bevels).
-- All four header buttons share a uniform 16x16 frame (Damage Done pixel match).
-- kind: "arrow" | "square" | "settings" | "red" (minimize) | legacy "dark"/"bronze" -> square
function NS.StyleHeaderButton(b, kind)
    if kind == true or kind == "red" then
        kind = "red"
    elseif kind == "dark" or kind == "bronze" or kind == nil then
        kind = "square"
    end
    local dm = NS.Data.DM_CHROME
    local side = dm.BUTTON_SIZE or 16
    local normalList, hoverList, pressedList
    if kind == "arrow" then
        -- Prefer the fuller triangle atlas; shadowless as fallback.
        normalList = { dm.ARROW_FALLBACK, dm.ARROW }
        hoverList = { "common-dropdown-a-button-hover", dm.ARROW_HOVER }
        pressedList = { "common-dropdown-a-button-pressed", dm.ARROW_PRESSED }
    elseif kind == "settings" then
        normalList = { dm.SETTINGS, dm.SETTINGS_ALT }
        hoverList = { dm.SETTINGS_HOVER, dm.SETTINGS_ALT_HOVER }
        pressedList = { dm.SETTINGS_PRESSED, dm.SETTINGS_ALT_PRESSED }
    elseif kind == "red" then
        normalList = { dm.MINIMIZE }
        hoverList = { dm.MINIMIZE }
        pressedList = { dm.MINIMIZE_PRESSED }
    else
        -- Letter button ([T]): reuse settings chrome (same rounded square as gear),
        -- then cover the baked-in gear so only the letter shows.
        normalList = { dm.SETTINGS, dm.SETTINGS_ALT }
        hoverList = { dm.SETTINGS_HOVER, dm.SETTINGS_ALT_HOVER }
        pressedList = { dm.SETTINGS_PRESSED, dm.SETTINGS_ALT_PRESSED }
    end
    b._btnKind = kind
    b:SetSize(side, side)

    local bg = b:CreateTexture(nil, "BACKGROUND", nil, 0)
    bg:SetAllPoints(b)
    b.bgAtlas = bg

    -- Stretch atlas into the 16x16 frame (native atlas size is larger than Damage Done's chrome).
    local applied = NS.TrySetAtlasList(bg, normalList, false)
    if applied then
        bg:SetVertexColor(1, 1, 1, 1)
        b._atlasNormal = applied
        local hoverName, pressedName
        for i = 1, #hoverList do
            if NS.TrySetAtlas(bg, hoverList[i], false) then
                hoverName = hoverList[i]
                break
            end
        end
        for i = 1, #pressedList do
            if NS.TrySetAtlas(bg, pressedList[i], false) then
                pressedName = pressedList[i]
                break
            end
        end
        b._atlasHover = hoverName or applied
        b._atlasPressed = pressedName or applied
        NS.TrySetAtlas(bg, applied, false)
        -- Zoom glyphs so [v] / gear fill the 16px frame (gear ~13px, arrow ~10px).
        if kind == "arrow" and bg.SetTexCoord then
            pcall(bg.SetTexCoord, bg, 0.05, 0.95, 0.05, 0.95)
        elseif kind == "settings" and bg.SetTexCoord then
            pcall(bg.SetTexCoord, bg, 0.03, 0.97, 0.03, 0.97)
        end

        -- Fully cover the settings-atlas gear (inset 2 hides leftover yellow teeth above [T]).
        if kind == "square" then
            local cover = b:CreateTexture(nil, "ARTWORK", nil, 0)
            cover:SetTexture(NS.WHITE)
            cover:SetPoint("TOPLEFT", b, "TOPLEFT", 2, -2)
            cover:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2)
            cover:SetVertexColor(0.10, 0.10, 0.12, 1)
            b.gearCover = cover
        end
    else
        bg:SetTexture(NS.WHITE)
        if kind == "red" then
            bg:SetVertexColor(0.55, 0.10, 0.08, 0.95)
        else
            bg:SetVertexColor(0.14, 0.14, 0.16, 0.92)
        end
        b._atlasNormal, b._atlasHover, b._atlasPressed = nil, nil, nil
        if kind == "arrow" then
            local ic = b:CreateTexture(nil, "ARTWORK")
            local asz = dm.ARROW_ICON or 10
            ic:SetSize(asz, asz)
            ic:SetPoint("CENTER", b, "CENTER", 0, 0)
            ic:SetTexture("Interface\\Buttons\\Arrow-Down-Up")
            ic:SetTexCoord(0.20, 0.80, 0.25, 0.78)
            ic:SetVertexColor(1, 209 / 255, 0, 1)
            b.icon = ic
        elseif kind == "settings" and NS.CreateGearGlyph then
            b.icon = NS.CreateGearGlyph(b)
        elseif kind == "red" then
            local dash = b:CreateTexture(nil, "ARTWORK")
            dash:SetTexture(NS.WHITE)
            dash:SetVertexColor(1, 209 / 255, 0, 1)
            dash:SetSize(9, 2)
            dash:SetPoint("CENTER", b, "CENTER", 0, 0)
            b.icon = dash
        end
    end

    b._ShowAtlas = function(name)
        if name and NS.TrySetAtlas(bg, name, false) then
            bg:SetVertexColor(1, 1, 1, 1)
            if kind == "arrow" and bg.SetTexCoord then
                pcall(bg.SetTexCoord, bg, 0.05, 0.95, 0.05, 0.95)
            elseif kind == "settings" and bg.SetTexCoord then
                pcall(bg.SetTexCoord, bg, 0.03, 0.97, 0.03, 0.97)
            end
            return true
        end
        return false
    end
end

-- Swap minimize <-> expand atlases when the window collapses.
function NS.SetMinimizeButtonAtlas(btn, minimized)
    if not btn or btn._btnKind ~= "red" then
        return
    end
    local dm = NS.Data.DM_CHROME
    if minimized then
        btn._atlasNormal = dm.EXPAND
        btn._atlasHover = dm.EXPAND
        btn._atlasPressed = dm.EXPAND_PRESSED
    else
        btn._atlasNormal = dm.MINIMIZE
        btn._atlasHover = dm.MINIMIZE
        btn._atlasPressed = dm.MINIMIZE_PRESSED
    end
    if btn._ShowAtlas then
        btn._ShowAtlas(btn._atlasNormal)
    end
end

-- Resolve the live Blizzard DamageMeter session window (secret-safe).
local function FindDamageMeterWindow()
    local win = _G.DamageMeterSessionWindow1
    if type(win) == "table" then
        return win
    end
    local dm = _G.DamageMeter
    if type(dm) ~= "table" then
        return nil
    end
    if type(dm.sessionWindows) == "table" and type(dm.sessionWindows[1]) == "table" then
        return dm.sessionWindows[1]
    end
    if type(dm.primarySessionWindow) == "table" then
        return dm.primarySessionWindow
    end
    if dm.GetSessionWindow then
        local ok, w = pcall(dm.GetSessionWindow, dm, 1)
        if ok and type(w) == "table" then
            return w
        end
    end
    return nil
end

local function SafeGetAtlas(tex, isSecret)
    if not tex or not tex.GetAtlas then
        return nil
    end
    local ok, atlas = pcall(tex.GetAtlas, tex)
    if not ok or atlas == nil or (isSecret and isSecret(atlas)) or type(atlas) ~= "string" or atlas == "" then
        return nil
    end
    return atlas
end

local function SafeGetNum(v, isSecret)
    if v == nil or (isSecret and isSecret(v)) or type(v) ~= "number" or v ~= v then
        return nil
    end
    return v
end

local function SafeGetStr(v, isSecret)
    if v == nil or (isSecret and isSecret(v)) or type(v) ~= "string" or v == "" then
        return nil
    end
    return v
end

-- Probe a live button for a sane outer size (Damage Done chrome is ~16x16).
local function ProbeButtonSide(btn, isSecret)
    if type(btn) ~= "table" or not btn.GetWidth or not btn.GetHeight then
        return nil
    end
    local w = SafeGetNum(select(2, pcall(btn.GetWidth, btn)), isSecret)
    local h = SafeGetNum(select(2, pcall(btn.GetHeight, btn)), isSecret)
    if w and h and w >= 14 and h >= 14 and w <= 22 and h <= 22 then
        return math.floor(math.max(w, h) + 0.5)
    end
    return nil
end

-- Runtime cloner: copies header atlas/alpha/height + button sizes from the live
-- Blizzard DamageMeter window. Falls back to NS.Data.DM_CHROME atlases when unavailable.
function NS.SyncDamageMeterChrome(ui, C)
    if type(ui) ~= "table" or not ui.titleBar or not ui.frame then
        return false
    end
    local isSecret = NS.Fn and NS.Fn.IsSecret
    local win = FindDamageMeterWindow()
    local bar = ui.titleBar
    local clonedHeader = false
    local dm = NS.Data.DM_CHROME
    local ha = dm.HEADER_ALPHA
    local ea = dm.EDGE_ALPHA or 0.65

    -- Soft gold edges even before the live window is ready.
    if bar.topEdge then
        bar.topEdge:SetVertexColor(0.78, 0.62, 0.28, ea)
    end
    if bar.bottomEdge then
        bar.bottomEdge:SetVertexColor(0.72, 0.58, 0.28, ea)
    end

    -- Ensure fallback atlas is applied even when the live window isn't ready.
    if bar.clonedBg and not bar.clonedBg:IsShown() then
        if NS.TrySetAtlas(bar.clonedBg, dm.HEADER_ATLAS, false) then
            bar.clonedBg:SetAlpha(ha)
            bar.clonedBg:Show()
        end
    end

    if type(win) ~= "table" then
        return false
    end

    local hdr = win.Header
    if not hdr and win.GetHeader then
        local ok, h = pcall(win.GetHeader, win)
        if ok then hdr = h end
    end
    hdr = hdr or win.TitleBar or win.HeaderFrame

    local headerTex
    if type(hdr) == "table" then
        local okT, objType = false, nil
        if hdr.GetObjectType then
            okT, objType = pcall(hdr.GetObjectType, hdr)
        end
        if okT and objType == "Texture" then
            headerTex = hdr
        elseif hdr.Background or hdr.Bg or hdr.Texture then
            headerTex = hdr.Background or hdr.Bg or hdr.Texture
        elseif hdr.GetRegions then
            local regions = { hdr:GetRegions() }
            local bestW, bestHasAtlas = 0, false
            for i = 1, #regions do
                local reg = regions[i]
                if reg and reg.GetObjectType and reg:GetObjectType() == "Texture" then
                    local w = SafeGetNum(select(2, pcall(reg.GetWidth, reg)), isSecret) or 0
                    local hasAtlas = SafeGetAtlas(reg, isSecret) ~= nil
                    if (hasAtlas and not bestHasAtlas) or (hasAtlas == bestHasAtlas and w > bestW) then
                        bestW, bestHasAtlas, headerTex = w, hasAtlas, reg
                    end
                end
            end
        end
    end

    if headerTex then
        local atlas = SafeGetAtlas(headerTex, isSecret)
        if atlas and NS.TrySetAtlas(bar.clonedBg, atlas, false) then
            clonedHeader = true
        elseif headerTex.GetTexture then
            local okTex, tex = pcall(headerTex.GetTexture, headerTex)
            if okTex and tex and not (isSecret and isSecret(tex)) then
                if pcall(bar.clonedBg.SetTexture, bar.clonedBg, tex) then
                    clonedHeader = true
                end
            end
        end
        if clonedHeader then
            local alpha = ha
            if headerTex.GetAlpha then
                local okAl, al = pcall(headerTex.GetAlpha, headerTex)
                al = okAl and SafeGetNum(al, isSecret) or nil
                -- Prefer the live alpha when it's in the translucent Damage Done range.
                if al and al >= 0.30 and al <= 0.70 then
                    alpha = al
                elseif al and al > 0.70 then
                    -- Live value can read high; clamp so terrain still shows through.
                    alpha = math.min(al, 0.50)
                end
            end
            pcall(bar.clonedBg.SetVertexColor, bar.clonedBg, 1, 1, 1, 1)
            bar.clonedBg:SetAlpha(alpha)
            bar.clonedBg:Show()
            NS.ApplyTitleBarTheme(bar)
            NS.ApplyHudChrome(ui.frame)
        end
    end

    -- Header height from Header:GetHeight(), fallback 22px (Damage Done).
    local h
    if type(hdr) == "table" and hdr.GetHeight then
        h = SafeGetNum(select(2, pcall(hdr.GetHeight, hdr)), isSecret)
    end
    if not (h and h >= 18 and h <= 34) and headerTex and headerTex.GetHeight then
        h = SafeGetNum(select(2, pcall(headerTex.GetHeight, headerTex)), isSecret)
    end
    if not (h and h >= 18 and h <= 34) then
        h = dm.HEADER_HEIGHT or 22
    else
        h = math.floor(h + 0.5)
    end
    local inset = (C and C.HUD_INSET) or 0
    bar:SetHeight(h)
    if C then
        C.TITLE_HEIGHT = h
        C.FRAME_CHROME = h + 2 * inset
    end
    if ui.frame.bgTex then
        ui.frame.bgTex:ClearAllPoints()
        ui.frame.bgTex:SetPoint("TOPLEFT", ui.frame, "TOPLEFT", inset, -(h + inset))
        ui.frame.bgTex:SetPoint("BOTTOMRIGHT", ui.frame, "BOTTOMRIGHT", -inset, inset)
    end
    if ui.body then
        ui.body:ClearAllPoints()
        ui.body:SetPoint("TOPLEFT", ui.frame, "TOPLEFT", inset, -(h + inset))
        ui.body:SetPoint("BOTTOMRIGHT", ui.frame, "BOTTOMRIGHT", -inset, inset)
    end

    -- Title font from TypeName / SessionTimer.
    local srcTitle = (win.DamageMeterTypeDropdown and win.DamageMeterTypeDropdown.TypeName)
        or (win.GetDamageMeterTypeNameFontString and select(2, pcall(win.GetDamageMeterTypeNameFontString, win)))
        or (win.SessionTimer)
        or win.Title
        or win.TitleText
    if srcTitle and ui.title then
        if srcTitle.GetFontObject then
            local okFO, fo = pcall(srcTitle.GetFontObject, srcTitle)
            if okFO and fo and ui.title.SetFontObject then
                pcall(ui.title.SetFontObject, ui.title, fo)
            end
        end
        if srcTitle.GetFont then
            local okF, fontPath, fontSize, fontFlags = pcall(srcTitle.GetFont, srcTitle)
            if okF and SafeGetStr(fontPath, isSecret) and SafeGetNum(fontSize, isSecret) then
                pcall(ui.title.SetFont, ui.title, fontPath, fontSize, SafeGetStr(fontFlags, isSecret) or "")
            end
        end
        ui.title:SetTextColor(1, 209 / 255, 0)
    end

    -- Uniform 16x16 for [v], [T], [Gear], [-] — probe live Damage Done buttons.
    local minBtn = win.MinimizeButton or (win.GetMinimizeButton and select(2, pcall(win.GetMinimizeButton, win)))
    local settingsBtn = win.SettingsDropdown or win.SettingsButton or win.OptionsButton
        or (win.GetSettingsButton and select(2, pcall(win.GetSettingsButton, win)))
    local dropBtn = win.DamageMeterTypeDropdown or win.Dropdown or win.FilterDropdown
    local sessionBtn = win.SessionTypeButton or win.SessionButton or win.DisplayModeButton
    local side = dm.BUTTON_SIZE or 16
    local probed = ProbeButtonSide(minBtn, isSecret)
        or ProbeButtonSide(settingsBtn, isSecret)
        or ProbeButtonSide(dropBtn, isSecret)
        or ProbeButtonSide(sessionBtn, isSecret)
    if probed then
        side = probed
        dm.BUTTON_SIZE = side
    end
    local gap = dm.BUTTON_GAP or 3
    if C then
        C.BUTTON_SIZE = side
        C.BUTTON_GAP = gap
        C.TITLE_HEIGHT = h
    end

    if ui.minimizeBtn then
        ui.minimizeBtn:SetSize(side, side)
        ui.minimizeBtn:ClearAllPoints()
        ui.minimizeBtn:SetPoint("RIGHT", bar, "RIGHT", -((C and C.SIDE_PAD) or 4), 0)
    end
    if ui.gearBtn then
        ui.gearBtn:SetSize(side, side)
        ui.gearBtn:ClearAllPoints()
        if ui.minimizeBtn then
            ui.gearBtn:SetPoint("RIGHT", ui.minimizeBtn, "LEFT", -gap, 0)
        end
    end
    if ui.modeBtn then
        ui.modeBtn:SetSize(side, side)
        ui.modeBtn:ClearAllPoints()
        if ui.gearBtn then
            ui.modeBtn:SetPoint("RIGHT", ui.gearBtn, "LEFT", -gap, 0)
        end
        if ui.modeBtn.gearCover then
            ui.modeBtn.gearCover:ClearAllPoints()
            ui.modeBtn.gearCover:SetPoint("TOPLEFT", ui.modeBtn, "TOPLEFT", 2, -2)
            ui.modeBtn.gearCover:SetPoint("BOTTOMRIGHT", ui.modeBtn, "BOTTOMRIGHT", -2, 2)
        end
        if ui.modeBtn.icon and ui.modeBtn.icon.ClearAllPoints then
            ui.modeBtn.icon:ClearAllPoints()
            ui.modeBtn.icon:SetPoint("CENTER", ui.modeBtn, "CENTER", 0, 0)
            ui.modeBtn.iconX, ui.modeBtn.iconY = 0, 0
            local mfont = dm.MODE_FONT or 12
            if NS.SetFont then
                NS.SetFont(ui.modeBtn.icon, mfont, "")
            end
            ui.modeBtn.icon:SetTextColor(1, 209 / 255, 0, 1)
        end
    end
    if ui.menuBtn then
        ui.menuBtn:SetSize(side, side)
        ui.menuBtn:ClearAllPoints()
        ui.menuBtn:SetPoint("LEFT", bar, "LEFT", (C and C.SIDE_PAD) or 4, 0)
    end

    -- Match [C] font from live SessionType button when available.
    local srcLetter = sessionBtn and (sessionBtn.Text or sessionBtn.FontString or sessionBtn.Label)
    if not srcLetter and type(sessionBtn) == "table" and sessionBtn.GetFontString then
        local okFS, fs = pcall(sessionBtn.GetFontString, sessionBtn)
        if okFS then srcLetter = fs end
    end
    if srcLetter and ui.modeBtn and ui.modeBtn.icon and srcLetter.GetFont then
        local okF, fontPath, fontSize, fontFlags = pcall(srcLetter.GetFont, srcLetter)
        if okF and SafeGetStr(fontPath, isSecret) and SafeGetNum(fontSize, isSecret) then
            pcall(ui.modeBtn.icon.SetFont, ui.modeBtn.icon, fontPath, fontSize, SafeGetStr(fontFlags, isSecret) or "")
            if ui.modeBtn.icon.SetShadowColor then
                ui.modeBtn.icon:SetShadowColor(0, 0, 0, 1)
                ui.modeBtn.icon:SetShadowOffset(1, -1)
            end
        end
    end

    return clonedHeader
end

-- Button skins: 1px rim with rounded corners, dark inner line, bevelled fill.
local BUTTON_SKINS = {
    bronze = {
        rimTop = { 0.55, 0.42, 0.22 }, rimBottom = { 0.22, 0.15, 0.07 },
        fillTop = { 0.28, 0.20, 0.10 }, fillBottom = { 0.10, 0.07, 0.04 },
        bevelTop = { 0.48, 0.36, 0.16 }, bevelTop2 = { 0.32, 0.23, 0.10 },
        bevelLeftTop = { 0.40, 0.30, 0.14 }, bevelLeftBottom = { 0.16, 0.11, 0.05 },
    },
    red = {
        rimTop = { 0.55, 0.45, 0.34 }, rimBottom = { 0.40, 0.30, 0.20 },
        fillTop = { 0.48, 0.03, 0.02 }, fillBottom = { 0.28, 0.02, 0.02 },
        bevelTop = { 0.26, 0, 0 }, bevelTop2 = { 0.40, 0.02, 0 },
        bevelLeftTop = { 0.26, 0, 0 }, bevelLeftBottom = { 0.18, 0, 0 },
        shadowBottom = { 0.16, 0.01, 0 },
    },
}

local function Strip(b, sublevel)
    local t = b:CreateTexture(nil, "BACKGROUND", nil, sublevel)
    t:SetTexture(NS.WHITE)
    return t
end

-- 1px ring inset by `inset`, with each corner cut by `cut` pixels.
local function Ring(b, inset, cut, sublevel, top, bottom)
    local ring = {}
    ring.top = Strip(b, sublevel)
    ring.top:SetPoint("TOPLEFT", inset + cut, -inset)
    ring.top:SetPoint("TOPRIGHT", -(inset + cut), -inset)
    ring.top:SetHeight(1)
    ring.top:SetVertexColor(top[1], top[2], top[3], 1)

    ring.bottom = Strip(b, sublevel)
    ring.bottom:SetPoint("BOTTOMLEFT", inset + cut, inset)
    ring.bottom:SetPoint("BOTTOMRIGHT", -(inset + cut), inset)
    ring.bottom:SetHeight(1)
    ring.bottom:SetVertexColor(bottom[1], bottom[2], bottom[3], 1)

    ring.left = Strip(b, sublevel)
    ring.left:SetPoint("TOPLEFT", inset, -(inset + cut))
    ring.left:SetPoint("BOTTOMLEFT", inset, inset + cut)
    ring.left:SetWidth(1)
    NS.SetGradient(ring.left, "VERTICAL", bottom, 1, top, 1)

    ring.right = Strip(b, sublevel)
    ring.right:SetPoint("TOPRIGHT", -inset, -(inset + cut))
    ring.right:SetPoint("BOTTOMRIGHT", -inset, inset + cut)
    ring.right:SetWidth(1)
    NS.SetGradient(ring.right, "VERTICAL", bottom, 1, top, 1)

    if cut >= 2 then
        local corners = {
            { "TOPLEFT", inset + 1, -(inset + 1), top },
            { "TOPRIGHT", -(inset + 1), -(inset + 1), top },
            { "BOTTOMLEFT", inset + 1, inset + 1, bottom },
            { "BOTTOMRIGHT", -(inset + 1), inset + 1, bottom },
        }
        for _, c in ipairs(corners) do
            local dot = Strip(b, sublevel)
            dot:SetSize(1, 1)
            dot:SetPoint(c[1], c[2], c[3])
            dot:SetVertexColor(c[4][1], c[4][2], c[4][3], 1)
        end
    end
    return ring
end

-- kind: "bronze" (default), "grey" or "red" (true also means red).
function NS.StyleButton(b, kind)
    if kind == true then
        kind = "red"
    end
    local s = BUTTON_SKINS[kind or "bronze"] or BUTTON_SKINS.bronze

    Ring(b, 0, 2, 0, s.rimTop, s.rimBottom)
    Ring(b, 1, 1, 1, { 0.04, 0.035, 0.03 }, { 0.04, 0.035, 0.03 })

    local fill = Strip(b, 2)
    fill:SetPoint("TOPLEFT", 2, -2)
    fill:SetPoint("BOTTOMRIGHT", -2, 2)
    NS.SetGradient(fill, "VERTICAL", s.fillBottom, 1, s.fillTop, 1)

    local bevel = Strip(b, 3)
    bevel:SetPoint("TOPLEFT", 2, -2)
    bevel:SetPoint("TOPRIGHT", -2, -2)
    bevel:SetHeight(1)
    bevel:SetVertexColor(s.bevelTop[1], s.bevelTop[2], s.bevelTop[3], 1)

    local bevel2 = Strip(b, 3)
    bevel2:SetPoint("TOPLEFT", 3, -3)
    bevel2:SetPoint("TOPRIGHT", -2, -3)
    bevel2:SetHeight(1)
    bevel2:SetVertexColor(s.bevelTop2[1], s.bevelTop2[2], s.bevelTop2[3], 1)

    local bevelLeft = Strip(b, 3)
    bevelLeft:SetPoint("TOPLEFT", 2, -3)
    bevelLeft:SetPoint("BOTTOMLEFT", 2, 2)
    bevelLeft:SetWidth(1)
    NS.SetGradient(bevelLeft, "VERTICAL", s.bevelLeftBottom, 1, s.bevelLeftTop, 1)

    if s.shadowBottom then
        local shadow = Strip(b, 3)
        shadow:SetPoint("BOTTOMLEFT", 2, 2)
        shadow:SetPoint("BOTTOMRIGHT", -2, 2)
        shadow:SetHeight(2)
        shadow:SetVertexColor(s.shadowBottom[1], s.shadowBottom[2], s.shadowBottom[3], 1)
    end

    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetTexture(NS.WHITE)
    hl:SetPoint("TOPLEFT", 2, -2)
    hl:SetPoint("BOTTOMRIGHT", -2, 2)
    hl:SetVertexColor(1, 0.85, 0.4, 0.14)
    hl:SetBlendMode("ADD")
end

----------------------------------------------------------------------
-- Button glyphs (drawn from plain shapes so they stay crisp and gold)
----------------------------------------------------------------------

local CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local GOLD_TOP = { 1, 0.88, 0 }
local GOLD_BOTTOM = { 0.90, 0.60, 0 }

local function ApplyGradient(t, orientation, c1, c2)
    ApplyRawGradient(t, orientation, c1[1], c1[2], c1[3], c1[4] or 1, c2[1], c2[2], c2[3], c2[4] or 1)
end

local function Circle(parent, size, sublevel, bottom, top)
    local t = parent:CreateTexture(nil, "ARTWORK", nil, sublevel)
    t:SetTexture(CIRCLE)
    t:SetSize(size, size)
    t:SetPoint("CENTER", parent, "CENTER", 0, 0)
    ApplyGradient(t, "VERTICAL", bottom, top or bottom)
    return t
end

local function Tooth(parent, w, h, sublevel, angle, radius, color)
    local t = parent:CreateTexture(nil, "ARTWORK", nil, sublevel)
    t:SetTexture(NS.WHITE)
    t:SetVertexColor(color[1], color[2], color[3], color[4] or 1)
    t:SetSize(w, h)
    t:SetPoint("CENTER", parent, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
    if t.SetRotation then
        t:SetRotation(angle - math.pi / 2)
    end
    return t
end

-- Gold cog: 13x13 inside the 16x16 settings button (Damage Done gear fill).
function NS.CreateGearGlyph(button)
    local sz = (NS.Data.DM_CHROME and NS.Data.DM_CHROME.GEAR_ICON) or 13
    local g = CreateFrame("Frame", nil, button)
    g:SetSize(sz, sz)
    g:SetPoint("CENTER", button, "CENTER", 0, 0)
    local shadow = { 0, 0, 0, 0.5 }
    local scale = sz / 12
    for i = 0, 7 do
        local angle = i * math.pi / 4 + math.pi / 2
        local mix = (math.sin(angle) + 1) / 2
        local toothColor = {
            GOLD_BOTTOM[1] + (GOLD_TOP[1] - GOLD_BOTTOM[1]) * mix,
            GOLD_BOTTOM[2] + (GOLD_TOP[2] - GOLD_BOTTOM[2]) * mix,
            0,
        }
        Tooth(g, 2.4 * scale, 1.8 * scale, 0, angle, 4.4 * scale, shadow)
        Tooth(g, 1.8 * scale, 1.3 * scale, 2, angle, 4.4 * scale, toothColor)
    end
    Circle(g, 8.6 * scale, 1, shadow)
    Circle(g, 7.6 * scale, 3, GOLD_BOTTOM, GOLD_TOP)
    Circle(g, 4.6 * scale, 4, { 0.07, 0.07, 0.07 })
    Circle(g, 2.4 * scale, 5, GOLD_BOTTOM, GOLD_TOP)
    return g
end
