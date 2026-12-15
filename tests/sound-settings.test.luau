-- SPDX-License-Identifier: GPL-2.0-only
-- Copyright (C) 2026 olujicz
--
-- Tests for audio.openSoundSettings and audio.openInputSettings in
-- styles/mullion/lib/audio.luau: OmniWM calls a click handler with the
-- click's context and event, so neither may read them as a tab name.
-- Run: zsh tests/sources.zsh && luau tests/sound-settings.test.luau

local host = require("./host")
local audio = host.lib("audio")

local failures = 0
local function check(name: string, got, want)
    if got ~= want then
        failures += 1
        print(string.format("FAIL %s: got %s, want %s", name, tostring(got), tostring(want)))
    end
end

local SOUND = "x-apple.systempreferences:com.apple.Sound-Settings.extension?"
local ctx, event = { state = {} }, { button = "left", phase = "up" }

local function opened(): string?
    local last = host.calls[#host.calls]
    return if last and last[1] == "open" then last[2] else nil
end

local ok, err = pcall(audio.openSoundSettings, ctx, event)
check("Sound Settings… as a click handler", ok, true)
if not ok then print(err) end
check("opens Output", opened(), SOUND .. "output")

ok, err = pcall(audio.openInputSettings, ctx, event)
check("Input settings as a click handler", ok, true)
check("opens Input", opened(), SOUND .. "input")

if failures > 0 then
    error(string.format("%d sound settings test(s) failed", failures))
end
print("sound settings: ok")
