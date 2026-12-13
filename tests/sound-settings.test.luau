-- SPDX-License-Identifier: GPL-2.0-only
-- Copyright (C) 2026 olujicz
--
-- Tests for styles/mullion/lib/mullion/sound-settings.luau: OmniWM calls a
-- click handler with the click's context and event, which must not be taken
-- for a tab name.
-- Run: luau tests/sound-settings.test.luau
--
-- OmniShell's omniwm global is stood in for as in tests/power.test.luau.

local soundSettings = require("../styles/mullion/lib/mullion/sound-settings")

local opened: { string } = {}
local env = setmetatable({
    omniwm = {
        open = function(url: string)
            opened[#opened + 1] = url
        end,
    },
}, { __index = _G })
setfenv(soundSettings.output, env)
setfenv(soundSettings.input, env)

local failures = 0
local function check(name: string, got, want)
    if got ~= want then
        failures += 1
        print(string.format("FAIL %s: got %s, want %s", name, tostring(got), tostring(want)))
    end
end

local SOUND = "x-apple.systempreferences:com.apple.Sound-Settings.extension?"
local ctx, event = { state = {} }, { button = "left", phase = "up" }

local ok, err = pcall(soundSettings.output :: any, ctx, event)
check("Sound Settings… as a click handler", ok, true)
if not ok then print(err) end
check("opens Output", opened[#opened], SOUND .. "output")

ok, err = pcall(soundSettings.input :: any, ctx, event)
check("Input settings as a click handler", ok, true)
check("opens Input", opened[#opened], SOUND .. "input")

if failures > 0 then
    error(string.format("%d sound settings test(s) failed", failures))
end
print("sound settings: ok")
