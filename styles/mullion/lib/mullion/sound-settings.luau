--!strict
-- SPDX-License-Identifier: GPL-2.0-only
-- Copyright (C) 2026 olujicz
--
-- Opens System Settings > Sound at its Output or Input tab, for the sound
-- panel's "Sound Settings…" (lib/audio.luau), the Sound menu and the mic's
-- right-click (lib/mullion/devices.luau). Each is a click handler, which
-- OmniWM calls with the click's context and event: neither is a tab name.

local soundSettings = {}

local URL = "x-apple.systempreferences:com.apple.Sound-Settings.extension?"

function soundSettings.output()
    omniwm.open(URL .. "output")
end

function soundSettings.input()
    omniwm.open(URL .. "input")
end

return table.freeze(soundSettings)
