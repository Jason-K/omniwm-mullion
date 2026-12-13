--!strict
-- SPDX-License-Identifier: GPL-2.0-only
-- Copyright (C) 2026 olujicz
--
-- Remembers a seek made from Mullion until the player reports again.
--
-- Players such as Spotify and Spotifast move to the new position on
-- "media seek" but never report it to Now Playing: elapsed and sampledAt
-- stay as they were at the last play, pause or track change, so the scrub
-- bar, the times, the lyrics and the Live Activity ring would jump back.
-- A remembered seek stands in for the reported position while the player's
-- report is the one it was made over (same track, same elapsed and
-- sampledAt); any new report wins.
--
-- Each widget has its own state, so the panel that seeks tells the Live
-- Activity tile (widgets/live) with "shell trigger live seek <seconds>".

local seek = {}

local function trackOf(data: any): string
    return tostring(data.title) .. "\0" .. tostring(data.artist)
end

-- Remembers a seek to `target` seconds over `data`, the media reported now
-- (ctx.data.media), in a widget's state.
function seek.remember(state: { [string]: any }, data: any, target: number)
    if type(data) ~= "table" or type(target) ~= "number" or target ~= target then
        return
    end
    state.mediaSeek = { track = trackOf(data), target = math.max(0, target), at = os.clock(),
        elapsed = data.elapsed, sampledAt = data.sampledAt }
end

-- The seek remembered over `data`, or nil (forgetting one the player has
-- since reported over).
local function current(state: { [string]: any }, data: any): any
    local s = state.mediaSeek
    if s == nil then
        return nil
    end
    if type(data) ~= "table" or s.track ~= trackOf(data) or data.elapsed ~= s.elapsed
        or data.sampledAt ~= s.sampledAt then
        state.mediaSeek = nil
        return nil
    end
    return s
end

-- `data` with a remembered seek in place of its timing: elapsed is the seek
-- target plus the time played since, sampled at `now` (the clock its reader
-- extrapolates with, os.time()). Else `data` itself.
function seek.apply(state: { [string]: any }, data: any, now: number): any
    local s = current(state, data)
    if s == nil then
        return data
    end
    local elapsed = s.target
    if data.playing == true then
        local rate = if type(data.rate) == "number" and data.rate > 0 then data.rate else 1
        elapsed += math.max(0, os.clock() - s.at) * rate
    end
    if type(data.duration) == "number" and data.duration > 0 then
        elapsed = math.min(elapsed, data.duration)
    end
    local patched = table.clone(data)
    patched.elapsed = elapsed
    patched.sampledAt = now
    return patched
end

-- Seeks to `target` seconds: runs the seek, remembers it in this widget's
-- state, and tells the Live Activity tile.
function seek.run(state: { [string]: any }, data: any, target: number)
    omniwm.run(string.format("media seek %.1f", target))
    seek.remember(state, data, target)
    omniwm.run(string.format("shell trigger live seek %.1f", target))
end

return table.freeze(seek)
