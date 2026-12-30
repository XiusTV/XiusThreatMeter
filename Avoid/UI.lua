--[[
    Xius Avoid — Visual Warnings & Screen-Edge Flash
    - Color-coded screen-edge vignette pulse (on-demand C_Timer ticker, zero idle OnUpdate)
    - Compact Mover-registered Avoid Alert Badge with live Blizzard Modern / Classic theming
    - Optional combat-log / chat warning output
]]

local _, rootNS = ...
local ns = rootNS.Avoid
if not ns then
    return
end

local type = type
local pcall = pcall
local tostring = tostring
local tonumber = tonumber
local floor = math.floor
local max = math.max
local min = math.min
local format = string.format

local CreateFrame = CreateFrame
local UIParent = UIParent
local C_Timer = C_Timer
local CreateColor = CreateColor

local UI = {}
ns.UI = UI

local flashFrame = nil
local flashTicker = nil
local flashStep = 0
local flashTotalSteps = 14
local flashMaxAlpha = 0.35

local badgeFrame = nil
local badgeTimer = nil
local moversRegistered = false
local moverUnlocked = false

local FLASH_EDGE_SIZE = 72
local DEFAULT_ICON = "Interface\\Icons\\Spell_Fire_Incinerate"

---------------------------------------------------------------------------
-- Theme & Position Helpers (XiusCore + Standalone Fallback)
---------------------------------------------------------------------------

local function BackdropTemplate()
    if _G.BackdropTemplateMixin then
        return "BackdropTemplate"
    end
    return nil
end

local function ApplyTheme(frame, role, opts)
    if not frame then
        return
    end
    local lib = ns.SettingsLib()
    if lib and lib.ApplyFrameTheme then
        lib:ApplyFrameTheme(frame, role or "compact", opts)
        return
    end
    if frame.SetBackdrop then
        frame:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            tile = false,
            edgeSize = 1,
            insets = { left = 1, right = 1, top = 1, bottom = 1 },
        })
        frame:SetBackdropColor(0.06, 0.06, 0.08, (opts and opts.alpha) or 0.85)
        frame:SetBackdropBorderColor(0.29, 0.29, 0.31, 0.95)
    end
end

local function SavePos(key, frame)
    if not ns.db or not frame or not frame.GetPoint then
        return
    end
    ns.db.positions = ns.db.positions or {}
    local ok, pt, _, relPt, x, y = pcall(frame.GetPoint, frame, 1)
    if ok and type(pt) == "string" and not ns.IsSecret(pt) then
        local nx = ns.SafeNumber(x, 0) or 0
        local ny = ns.SafeNumber(y, 0) or 0
        ns.db.positions[key] = {
            point = pt,
            relPoint = (type(relPt) == "string" and not ns.IsSecret(relPt)) and relPt or pt,
            x = floor(nx + 0.5),
            y = floor(ny + 0.5),
        }
    end
end

local function RestorePos(key, frame, defPoint, defX, defY)
    if not frame or ns.InCombat() then
        return
    end
    local saved = ns.db and ns.db.positions and ns.db.positions[key]
    frame:ClearAllPoints()
    if type(saved) == "table" and type(saved.point) == "string" then
        frame:SetPoint(saved.point, UIParent, saved.relPoint or saved.point, saved.x or 0, saved.y or 0)
    else
        frame:SetPoint(defPoint or "CENTER", UIParent, defPoint or "CENTER", defX or 0, defY or 0)
    end
end

---------------------------------------------------------------------------
-- Screen-Edge Vignette Flash (zero idle OnUpdate)
---------------------------------------------------------------------------

local function PaintEdgeTexture(tex, orientation, r, g, b, innerFirst)
    tex:SetTexture("Interface\\Buttons\\WHITE8X8")
    if tex.SetGradient and CreateColor then
        local cEdge = CreateColor(r, g, b, 1)
        local cClear = CreateColor(r, g, b, 0)
        local ok
        if innerFirst then
            ok = pcall(tex.SetGradient, tex, orientation, cClear, cEdge)
        else
            ok = pcall(tex.SetGradient, tex, orientation, cEdge, cClear)
        end
        if ok then
            return
        end
    end
    if tex.SetColorTexture then
        tex:SetColorTexture(r, g, b, 0.55)
    else
        tex:SetVertexColor(r, g, b, 0.55)
    end
end

local function EnsureFlashFrame()
    if flashFrame then
        return flashFrame
    end
    local f = CreateFrame("Frame", "XiusAvoidFlashFrame", UIParent)
    f:SetAllPoints(UIParent)
    f:SetFrameStrata("BACKGROUND")
    f:SetFrameLevel(1)
    f:EnableMouse(false)

    local top = f:CreateTexture(nil, "BACKGROUND")
    top:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
    top:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
    top:SetHeight(FLASH_EDGE_SIZE)

    local bottom = f:CreateTexture(nil, "BACKGROUND")
    bottom:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
    bottom:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
    bottom:SetHeight(FLASH_EDGE_SIZE)

    local left = f:CreateTexture(nil, "BACKGROUND")
    left:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -FLASH_EDGE_SIZE)
    left:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, FLASH_EDGE_SIZE)
    left:SetWidth(FLASH_EDGE_SIZE)

    local right = f:CreateTexture(nil, "BACKGROUND")
    right:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -FLASH_EDGE_SIZE)
    right:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, FLASH_EDGE_SIZE)
    right:SetWidth(FLASH_EDGE_SIZE)

    f.edges = { top = top, bottom = bottom, left = left, right = right }
    f:SetAlpha(0)
    f:Hide()
    flashFrame = f
    return f
end

local function StopFlashTicker()
    if flashTicker and flashTicker.Cancel then
        flashTicker:Cancel()
    end
    flashTicker = nil
end

function UI.Flash(tier, force)
    if ns.IsPausedByGTFO and ns.IsPausedByGTFO() then
        return
    end
    local db = ns.db
    if not db then
        return
    end
    if not force and not (db.visual and db.visual.flashEnabled) then
        return
    end
    local meta = ns.TIER_META[tier] or ns.TIER_META.STD
    local f = EnsureFlashFrame()
    PaintEdgeTexture(f.edges.top, "VERTICAL", meta.r, meta.g, meta.b, true)
    PaintEdgeTexture(f.edges.bottom, "VERTICAL", meta.r, meta.g, meta.b, false)
    PaintEdgeTexture(f.edges.left, "HORIZONTAL", meta.r, meta.g, meta.b, false)
    PaintEdgeTexture(f.edges.right, "HORIZONTAL", meta.r, meta.g, meta.b, true)

    flashMaxAlpha = (db.visual and tonumber(db.visual.flashAlpha)) or 0.35
    flashMaxAlpha = max(0.08, min(0.85, flashMaxAlpha))
    flashStep = 0
    flashTotalSteps = 14

    StopFlashTicker()
    f:SetAlpha(flashMaxAlpha)
    f:Show()

    if C_Timer and C_Timer.NewTicker then
        flashTicker = C_Timer.NewTicker(0.035, function(ticker)
            flashStep = flashStep + 1
            local remain = 1 - (flashStep / flashTotalSteps)
            if remain <= 0 then
                f:SetAlpha(0)
                f:Hide()
                ticker:Cancel()
                flashTicker = nil
            else
                f:SetAlpha(flashMaxAlpha * remain)
            end
        end, flashTotalSteps)
    elseif C_Timer and C_Timer.After then
        C_Timer.After(0.45, function()
            f:SetAlpha(0)
            f:Hide()
        end)
    end
end

---------------------------------------------------------------------------
-- Compact Mover-Registered Avoid Alert Badge
---------------------------------------------------------------------------

local function CancelBadgeTimer()
    if badgeTimer and badgeTimer.Cancel then
        badgeTimer:Cancel()
    end
    badgeTimer = nil
end

local function EnsureBadgeFrame()
    if badgeFrame then
        return badgeFrame
    end
    local f = CreateFrame("Frame", "XiusAvoidAlertBadge", UIParent, BackdropTemplate())
    f:SetSize(268, 44)
    f:SetFrameStrata("HIGH")
    f:SetClampedToScreen(true)
    f:EnableMouse(false)
    f:SetMovable(true)
    ApplyTheme(f, "compact", { alpha = 0.85 })
    RestorePos("alertBadge", f, "CENTER", 0, 175)

    local accent = f:CreateTexture(nil, "ARTWORK")
    accent:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
    accent:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 1, 1)
    accent:SetWidth(4)
    if accent.SetColorTexture then
        accent:SetColorTexture(1.0, 0.68, 0.10, 1.0)
    end
    f.accent = accent

    local icon = f:CreateTexture(nil, "ARTWORK")
    icon:SetSize(30, 30)
    icon:SetPoint("LEFT", f, "LEFT", 10, 0)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon:SetTexture(DEFAULT_ICON)
    f.icon = icon

    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT", icon, "TOPRIGHT", 8, -1)
    title:SetPoint("RIGHT", f, "RIGHT", -8, 0)
    title:SetJustifyH("LEFT")
    title:SetWordWrap(false)
    title:SetShadowOffset(1, -1)
    title:SetShadowColor(0, 0, 0, 0.9)
    title:SetText("Xius Avoid")
    f.title = title

    local sub = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sub:SetPoint("BOTTOMLEFT", icon, "BOTTOMRIGHT", 8, 1)
    sub:SetPoint("RIGHT", f, "RIGHT", -8, 0)
    sub:SetJustifyH("LEFT")
    sub:SetWordWrap(false)
    sub:SetShadowOffset(1, -1)
    sub:SetShadowColor(0, 0, 0, 0.9)
    sub:SetText("Move out of hazard")
    f.sub = sub

    f:Hide()
    badgeFrame = f
    return f
end

function UI.ShowBadge(tier, spellName, icon, amount, hpPct, detail, force)
    if ns.IsPausedByGTFO and ns.IsPausedByGTFO() then
        return
    end
    local db = ns.db
    if not db then
        return
    end
    if not force and not (db.visual and db.visual.badgeEnabled) then
        return
    end
    local meta = ns.TIER_META[tier] or ns.TIER_META.STD
    local f = EnsureBadgeFrame()

    if f.accent and f.accent.SetColorTexture then
        f.accent:SetColorTexture(meta.r, meta.g, meta.b, 1.0)
    end
    f.icon:SetTexture(icon or DEFAULT_ICON)
    f.title:SetText(spellName or ns.L.UNKNOWN_SPELL)
    f.title:SetTextColor(meta.r, meta.g, meta.b)

    local subText
    if amount and amount > 0 then
        if hpPct and hpPct > 0 then
            subText = format("%s  |  -%s (%.1f%% HP)", meta.short, ns.FormatNumber(amount), hpPct)
        else
            subText = format("%s  |  -%s", meta.short, ns.FormatNumber(amount))
        end
    elseif detail and detail ~= "" then
        subText = format("%s  |  %s", meta.short, detail)
    else
        subText = meta.label
    end
    f.sub:SetText(subText)
    f:Show()

    CancelBadgeTimer()
    local duration = (db.visual and tonumber(db.visual.badgeDuration)) or 2.5
    duration = max(0.8, min(6.0, duration))
    if C_Timer and C_Timer.NewTimer then
        badgeTimer = C_Timer.NewTimer(duration, function()
            badgeTimer = nil
            if badgeFrame and not moverUnlocked then
                badgeFrame:Hide()
            end
        end)
    end
end

function UI.ChatAlert(tier, spellName, amount, hpPct, detail)
    if ns.IsPausedByGTFO and ns.IsPausedByGTFO() then
        return
    end
    local db = ns.db
    if not (db and db.visual and db.visual.chatAlert) then
        return
    end
    local meta = ns.TIER_META[tier] or ns.TIER_META.STD
    local tag = "|c" .. meta.hex .. "[" .. meta.short .. "]|r "
    local extra = ""
    if amount and amount > 0 then
        if hpPct and hpPct > 0 then
            extra = format(" (-%s, %.1f%% HP)", ns.FormatNumber(amount), hpPct)
        else
            extra = format(" (-%s)", ns.FormatNumber(amount))
        end
    elseif detail and detail ~= "" then
        extra = " (" .. detail .. ")"
    end
    ns.Log(tag .. tostring(spellName or ns.L.UNKNOWN_SPELL) .. extra)
end

function UI.RefreshLayout()
    if badgeFrame then
        ApplyTheme(badgeFrame, "compact", { alpha = 0.85 })
        RestorePos("alertBadge", badgeFrame, "CENTER", 0, 175)
    end
end

function UI.HideAlerts()
    StopFlashTicker()
    if flashFrame then
        flashFrame:SetAlpha(0)
        flashFrame:Hide()
    end
    CancelBadgeTimer()
    if badgeFrame and not moverUnlocked then
        badgeFrame:Hide()
    end
end

function UI.Init()
    if ns.IsPausedByGTFO and ns.IsPausedByGTFO() then
        UI.HideAlerts()
        return
    end
    local bf = EnsureBadgeFrame()
    if not moversRegistered then
        moversRegistered = true
        local lib = ns.SettingsLib()
        if lib and lib.RegisterMover then
            lib:RegisterMover("XiusAvoid_AlertBadge", bf, "Avoid Alert Badge", function(unlocked)
                moverUnlocked = unlocked and true or false
                if moverUnlocked then
                    bf.title:SetText("Xius Avoid — Alert Badge")
                    bf.title:SetTextColor(1.0, 0.82, 0.0)
                    bf.sub:SetText("Drag to reposition hazard alerts")
                    bf:Show()
                elseif not badgeTimer then
                    bf:Hide()
                end
            end, function()
                RestorePos("alertBadge", bf, "CENTER", 0, 175)
            end, function()
                SavePos("alertBadge", bf)
            end)
        end
        if lib and lib.RegisterThemeCallback then
            lib:RegisterThemeCallback("XiusAvoid", function()
                if badgeFrame then
                    ApplyTheme(badgeFrame, "compact", { alpha = 0.85 })
                end
            end)
        end
    end
end
