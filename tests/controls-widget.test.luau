-- SPDX-License-Identifier: GPL-2.0-only
-- Copyright (C) 2026 olujicz
--
-- Tests for the tooltips of the Controls capsule (styles/mullion/widgets/
-- controls): each says the state, then what a click or scroll does, in at
-- most 75 characters (HIG > Offering help).
-- Run: zsh tests/sources.zsh && luau tests/controls-widget.test.luau

local host = require("./host")
local controls = host.widget("controls")

local MAX = 75

local function help(data: { [string]: any }, key: string): string
    local tree = controls.render(host.ctx(data))
    local tile = host.find(tree, key)
    assert(tile, "no tile " .. key)
    local text = tile.help
    host.check(key .. ": help is short", #text <= MAX, true)
    return text
end

local ctx = host.ctx()
local pct80 = ctx.format.percent(0.8)
local pct60 = ctx.format.percent(0.6)
local pct40 = ctx.format.percent(0.4)

-- The Mac's own battery: level, and charging when it is.
host.check("battery charging", help({ battery = 80, charging = true }, "battery"), "Battery " .. pct80 .. ", charging")
host.check("battery", help({ battery = 80 }, "battery"), "Battery " .. pct80)

-- A peripheral on a Mac without a battery, by its name.
local airpods = { { name = "AirPods", connected = true, battery = 60 } }
host.check("peripheral", help({ bluetooth = { devices = airpods } }, "battery"), "AirPods " .. pct60)

-- Volume: the level, then what scroll and right-click do.
local ACTION = "Scroll to change, right-click for outputs"
host.check("volume known", help({ volume = 40 }, "volume"), "Volume " .. pct40 .. ". " .. ACTION)
host.check("volume unknown", help({}, "volume"), "Volume. " .. ACTION)
host.check("volume muted", help({ volume = 40, muted = true }, "volume"), "Muted. " .. ACTION)
host.check("volume bluetooth", help({ volume = 40,
    outputs = { { id = "1", name = "Beats", default = true, transport = "bluetooth" } } }, "volume"),
    "Beats · Volume " .. pct40 .. ". " .. ACTION)
host.check("volume bluetooth muted", help({ volume = 40, muted = true,
    outputs = { { id = "1", name = "Beats", default = true, transport = "bluetooth" } } }, "volume"),
    "Beats · Muted. " .. ACTION)

-- A long device name is cut, not the action.
do
    local long = string.rep("Zoran's very long headphones ", 3)
    local text = help({ volume = 40,
        outputs = { { id = "1", name = long, default = true, transport = "bluetooth" } } }, "volume")
    host.check("long name: action kept", string.find(text, ACTION, 1, true) ~= nil, true)
    local batt = help({ bluetooth = { devices = { { name = long, connected = true, battery = 60 } } } }, "battery")
    host.check("long battery name: cut", string.find(batt, "…", 1, true) ~= nil, true)
end

-- While the scroll HUD shows the number, the same action.
do
    local hudCtx = host.ctx({ volume = 40 })
    local node = host.find(controls.render(hudCtx), "volume")
    node.onScroll(hudCtx, { dy = 1 })
    local shown = host.find(controls.render(hudCtx), "volume")
    host.check("volume hud: action", string.find(shown.help or "", ACTION, 1, true) ~= nil, true)
    host.check("volume hud: short", #shown.help <= MAX, true)
end

-- Triggers select the panel on every bar and toggle controls once.
do
    host.reset()
    host.clock = 100
    for _, panel in { "wifi", "bluetooth", "batteries", "volume" } do
        local barA, barB = host.ctx({}), host.ctx({})
        controls.trigger(barA, { name = panel })
        controls.trigger(barB, { name = panel })
        host.check("trigger " .. panel .. ": bar A panel", barA.state.panel, panel)
        host.check("trigger " .. panel .. ": bar B panel", barB.state.panel, panel)
        host.check("trigger " .. panel .. ": toggles once", #host.calls, 1)
        host.check("trigger " .. panel .. ": command", host.calls[1][2], "shell toggle controls")
        host.reset()
        host.clock += 1
    end
end

host.done("controls-widget")
