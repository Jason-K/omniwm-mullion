-- SPDX-License-Identifier: GPL-2.0-only
-- Copyright (C) 2026 olujicz
--
-- Tests for styles/mullion/lib/mullion/control-center.luau: which detail
-- the one-page sheet shows (controlCenter.detail), and the Dim Inactive
-- Windows tile's state (controlCenter.dimming): the helper's
-- mullion.dimming reading, and a click that holds the tile until the
-- reading changes or DIM_HOLD (10 s) passes.
-- Run: luau tests/control-center.test.luau
--
-- OmniShell's json and omniwm globals are stood in for as in
-- tests/power.test.luau: the CLI's globals are read-only, so the functions
-- under test get them as their environment.

local vars = require("../styles/mullion/lib/mullion/vars")
local controlCenter = require("../styles/mullion/lib/mullion/control-center")

local DECODED = {}
local ran: { string } = {}

local function value(text: string, decoded)
    DECODED[text] = decoded
    return text
end

local env = setmetatable({
    json = {
        decode = function(text)
            local decoded = DECODED[text]
            if decoded == nil then
                error("malformed JSON: " .. text)
            end
            return decoded
        end,
    },
    omniwm = {
        run = function(command: string)
            ran[#ran + 1] = command
        end,
    },
}, { __index = _G })
setfenv(vars.read, env)
setfenv(controlCenter.dimming, env)

local failures = 0
local function check(name: string, got, want)
    if got ~= want then
        failures += 1
        print(string.format("FAIL %s: got %s, want %s", name, tostring(got), tostring(want)))
    end
end

local function context(values)
    local data = { vars = values }
    return { data = data, state = {},
        select = function(key: string, ...)
            local found = data[key]
            for _, part in { ... } do
                if type(found) ~= "table" then
                    return nil
                end
                found = found[part]
            end
            return found
        end }
end

-- The details a module opens; anything else, an old tab name included,
-- is the Overview, and is dropped from the state.
for _, name in { "wifi", "bluetooth", "media", "sound", "displays" } do
    check("detail " .. name, controlCenter.detail({ overviewDetail = name }), name)
end
for _, stale in { "system", "calendar", "weather", "audio", "overview", 3 } do
    local state = { overviewDetail = stale }
    check("stale " .. tostring(stale), controlCenter.detail(state), nil)
    check("stale dropped " .. tostring(stale), state.overviewDetail, nil)
end
check("no detail", controlCenter.detail({}), nil)

-- Pressing the bar button while the popover is closed (the sheet has not
-- rendered for over 1.5 s) resets Control Center to the Overview; a press
-- while it is open (it closes the popover) and the release change nothing.
do
    local owner = { state = { overviewDetail = "sound", ccTitleHover = "sound", ccAliveAt = 100 } }
    controlCenter.reset(owner, { phase = "down" }, 101)
    check("reset: open keeps", owner.state.overviewDetail, "sound")
    controlCenter.reset(owner, { phase = "up" }, 200)
    check("reset: up keeps", owner.state.overviewDetail, "sound")
    controlCenter.reset(owner, { phase = "down" }, 102)
    check("reset: closed clears", owner.state.overviewDetail, nil)
    check("reset: hover cleared", owner.state.ccTitleHover, nil)
    local fresh = { state = { overviewDetail = "displays" } }
    controlCenter.reset(fresh, { phase = "down" }, 5)
    check("reset: never shown clears", fresh.state.overviewDetail, nil)
end

-- No tab to start on: the widget's settings have no tab option.
local settings = require("../styles/mullion/widgets/control-center/settings")
check("no tab option", (settings.options :: any).tab, nil)

local on = value("on", { enabled = true })
local off = value("off", { enabled = false })
local stopped = value("stopped", { off = true, enabled = true })

check("no reading: off", (controlCenter.dimming(context({}))), false)
check("reading on", (controlCenter.dimming(context({ ["mullion.dimming"] = on }))), true)
check("reading off", (controlCenter.dimming(context({ ["mullion.dimming"] = off }))), false)
check("helper stopped: off", (controlCenter.dimming(context({ ["mullion.dimming"] = stopped }))), false)

-- A click flips the tile at once and runs OmniWM's toggle.
do
    local values = { ["mullion.dimming"] = off }
    local ctx = context(values)
    local _, toggle = controlCenter.dimming(ctx)
    toggle(ctx)
    check("toggle runs", ran[#ran], "toggle-inactive-dimming")
    check("flipped at once", (controlCenter.dimming(ctx)), true)
    -- The helper's reading changes: it rules again, and the click ends.
    values["mullion.dimming"] = on
    check("confirmed", (controlCenter.dimming(ctx)), true)
    check("confirmed: click ended", ctx.state.ccDim, nil)
    -- Turned off another way within DIM_HOLD: the reading shows, not the
    -- click, though the reading is back to what it was before the click.
    values["mullion.dimming"] = off
    check("off again", (controlCenter.dimming(ctx)), false)
end

-- A reading that does not change (a helper that stopped without saying so)
-- holds the click for DIM_HOLD (10 s) only, then shows again.
do
    local ctx = context({ ["mullion.dimming"] = off })
    local _, toggle = controlCenter.dimming(ctx)
    toggle(ctx)
    ctx.state.ccDim.at -= 9
    check("held within DIM_HOLD", (controlCenter.dimming(ctx)), true)
    ctx.state.ccDim.at -= 2
    check("hold lapses", (controlCenter.dimming(ctx)), false)
end

-- Without any reading (no helper) the tile follows the clicks.
do
    local ctx = context({})
    local _, toggle = controlCenter.dimming(ctx)
    toggle(ctx)
    ctx.state.ccDim.at -= 60
    check("no reading: click kept", (controlCenter.dimming(ctx)), true)
    local _, again = controlCenter.dimming(ctx)
    again(ctx)
    check("no reading: second click", (controlCenter.dimming(ctx)), false)
end

if failures > 0 then
    error(string.format("%d control-center check(s) failed", failures))
end
print("control-center: ok")
