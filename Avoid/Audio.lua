--[[
    Xius Avoid — Audio Alerts
    Built-in WoW SoundKit alerts per severity tier with output channel
    selection, volume-safe throttling, and preview/test triggers.
    Zero external .ogg dependencies required.
]]

local _, rootNS = ...
local ns = rootNS.Avoid
if not ns then
    return
end

local type = type
local pcall = pcall
local tonumber = tonumber

local GetTime = GetTime
local PlaySound = PlaySound
local PlaySoundFile = PlaySoundFile
local C_Sound = C_Sound

local Audio = {}
ns.Audio = Audio

local lastPlayAt = 0
local MIN_AUDIO_GAP = 0.25

Audio.CHANNELS = {
    { value = "Master", text = "Master" },
    { value = "SFX", text = "Sound Effects (SFX)" },
    { value = "Ambience", text = "Ambience" },
    { value = "Dialog", text = "Dialog" },
}

-- Distinct built-in WoW SoundKit options (with numeric fallbacks)
Audio.SOUND_PRESETS = {
    { id = 8959,  kit = "RAID_WARNING",          label = "Raid Warning (Horn)" },
    { id = 12867, kit = "ALARM_CLOCK_WARNING_3", label = "Alarm Chime (Urgent)" },
    { id = 12889, kit = "ALARM_CLOCK_WARNING_2", label = "Alarm Pulse (Double)" },
    { id = 3175,  kit = "MAP_PING",              label = "Map Ping (Light)" },
    { id = 8960,  kit = "READY_CHECK",           label = "Ready Check" },
    { id = 3081,  kit = "TELL_MESSAGE",          label = "Alert Ding" },
    { id = 846,   kit = "IG_QUEST_FAILED",       label = "Warning Thud" },
}

local function ResolveSoundKitID(tier)
    local audioDB = ns.db and ns.db.audio
    local configured = audioDB and audioDB.sounds and audioDB.sounds[tier]
    if type(configured) == "number" and configured > 0 then
        return configured
    end
    local meta = ns.TIER_META[tier]
    if meta and meta.defaultSound then
        return meta.defaultSound
    end
    return 8959
end

local function PlaySoundSafe(soundID, channel)
    if type(soundID) == "string" and PlaySoundFile then
        local ok = pcall(PlaySoundFile, soundID, channel)
        if ok then
            return true
        end
    end
    local id = tonumber(soundID)
    if not id or id <= 0 then
        return false
    end
    if PlaySound then
        local ok, played = pcall(PlaySound, id, channel)
        if ok and played then
            return true
        end
        local ok2 = pcall(PlaySound, id)
        if ok2 then
            return true
        end
    end
    if C_Sound and C_Sound.PlaySound then
        local ok = pcall(C_Sound.PlaySound, id)
        if ok then
            return true
        end
    end
    return false
end

function Audio.Play(tier, force)
    if ns.IsPausedByGTFO and ns.IsPausedByGTFO() then
        return false
    end
    local db = ns.db
    if not db then
        return false
    end
    if not force then
        if db.muted then
            return false
        end
        if not (db.audio and db.audio.enabled) then
            return false
        end
        if db.audio.tiers and db.audio.tiers[tier] == false then
            return false
        end
        local now = GetTime and GetTime() or 0
        if now - lastPlayAt < MIN_AUDIO_GAP then
            return false
        end
        lastPlayAt = now
    end

    local channel = (db.audio and db.audio.channel) or "Master"
    local soundID = ResolveSoundKitID(tier)
    return PlaySoundSafe(soundID, channel)
end

function Audio.Test(tier)
    return Audio.Play(tier or "STD", true)
end
