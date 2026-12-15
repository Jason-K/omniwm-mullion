-- SPDX-License-Identifier: GPL-2.0-only
-- Copyright (C) 2026 olujicz
--
-- Tests for the Displays detail of Control Center (styles/mullion/widgets/
-- control-center) and its Display pill: OmniWM's own brightness, and with
-- the "dimmerly" option external monitors through Dimmerly's Local Control
-- (lib/mullion/control-center.luau). Dimmerly is optional: with the option
-- off nothing connects to it.
-- Run: zsh tests/sources.zsh && luau tests/control-center-widget.test.luau

local host = require("./host")
local widget = host.widget("control-center")
local controlCenter = host.lib("mullion/control-center")

local PHILIPS = "3F443FF9-07FC-47CC-8AAA-EC03D66242E8"
local BUILT_IN = "11111111-2222-3333-4444-555555555555"
local URL = "http://127.0.0.1:47321/v1/displays"

-- OmniWM's reading on a Mac whose only display is a DDC monitor, which
-- DisplayServices cannot set.
local function clamshell()
    return { available = false, displays = { { id = PHILIPS, name = "PHL 276E8V", value = 0, available = false } } }
end

local function displaysCtx(brightness, settings)
    local ctx = host.ctx({ brightness = brightness, settings = settings })
    ctx.state.overviewDetail = "displays"
    return ctx
end

local function slider(ctx, id: string)
    return host.find(widget.popout(ctx), "display-brightness-" .. id)
end

local function release(node, ctx, value: number)
    node.onChange(ctx, { phase = "began", value = value })
    node.onChange(ctx, { phase = "ended", value = value })
end

local function count(kind: string): number
    local n = 0
    for _, call in host.calls do
        if call[1] == kind then
            n += 1
        end
    end
    return n
end

local function answer(index: number, displays)
    host.http[index]({ ok = true, status = 200, json = { version = 1, displays = displays } })
end

-- Without the option: no request to Dimmerly, and the monitor stays
-- "Unavailable", as macOS alone leaves it.
do
    host.reset()
    local ctx = displaysCtx(clamshell())
    host.check("off: no slider", slider(ctx, PHILIPS), nil)
    host.check("off: no request", count("http"), 0)
end

-- With the option: one read per DIMMERLY_POLL while the sheet is drawn;
-- Dimmerly's answer gives the monitor a slider at its level.
do
    host.reset()
    host.clock = 100
    local ctx = displaysCtx(clamshell(), { dimmerly = true })
    host.check("on: unanswered, no slider yet", slider(ctx, PHILIPS), nil)
    host.check("on: reads Dimmerly", host.calls[1] and host.calls[1][3], URL)
    widget.popout(ctx)
    host.check("on: one read at a time", count("http"), 1)
    answer(1, { { uuid = PHILIPS, name = "PHL 276E8V", brightness = 66, builtIn = false } })
    local node = slider(ctx, PHILIPS)
    host.check("on: slider", node ~= nil, true)
    host.check("on: level", node and node.value, 0.66)

    -- Releasing it sends the level to Dimmerly, not to OmniWM.
    release(node, ctx, 0.4)
    local put = host.calls[#host.calls]
    host.check("release: PUT", put[2], "PUT")
    host.check("release: url", put[3], URL .. "/" .. PHILIPS)
    host.check("release: body", put[4], '{"brightness":40}')
    host.check("release: not OmniWM", count("run"), 0)
    -- Dimmerly's answer is the new level (it keeps displays at 10 % or more).
    host.http[#host.http]({ ok = true, status = 200, json = { uuid = PHILIPS, brightness = 40 } })
    host.clock += 2 -- past the released level's hold
    host.check("release: settles on Dimmerly's answer", slider(ctx, PHILIPS).value, 0.4)

    -- Dimmerly stops answering: after DIMMERLY_STALE the monitor is
    -- "Unavailable" again rather than a slider that does nothing.
    host.clock += 11
    host.check("stale: slider gone", slider(ctx, PHILIPS), nil)
end

-- A display macOS can set stays with OmniWM even when Dimmerly lists it.
do
    host.reset()
    host.clock = 200
    local brightness = { available = true, mainDisplayId = BUILT_IN, value = 50,
        displays = { { id = BUILT_IN, name = "Built-in Retina Display", value = 50, available = true } } }
    local ctx = displaysCtx(brightness, { dimmerly = true })
    widget.popout(ctx)
    answer(1, { { uuid = BUILT_IN, name = "Built-in", brightness = 80, builtIn = true } })
    local node = slider(ctx, BUILT_IN)
    host.check("native: OmniWM's level", node and node.value, 0.5)
    release(node, ctx, 0.7)
    host.check("native: OmniWM sets it", host.calls[#host.calls][2], "brightness display " .. BUILT_IN .. " set 70")
    host.check("native: no PUT", count("http"), 1)
end

-- The Overview's Display pill picks the monitor up from Dimmerly too.
do
    host.reset()
    host.clock = 300
    local ctx = host.ctx({ brightness = clamshell(), settings = { dimmerly = true } })
    local panel = function()
        return controlCenter.panel(host.look, ctx, { w = 308 }, 0, 0)
    end
    host.check("pill: unavailable before an answer", host.find(panel(), "cc-display-brightness-" .. PHILIPS), nil)
    answer(1, { { uuid = PHILIPS, name = "PHL 276E8V", brightness = 30, builtIn = false } })
    local node = host.find(panel(), "cc-display-brightness-" .. PHILIPS)
    host.check("pill: slider", node ~= nil, true)
    release(node, ctx, 0.55)
    host.check("pill: PUT", host.calls[#host.calls][4], '{"brightness":55}')
end

host.done("control-center-widget")
