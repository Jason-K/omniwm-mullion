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

-- With the volume unknown, a scroll shows no made-up number.
do
    local unknown = host.ctx({})
    local node = host.find(controls.render(unknown), "volume")
    node.onScroll(unknown, { dy = 1 })
    host.check("volume unknown: no hud", host.find(controls.render(unknown), "volume-hud"), nil)
    host.reset()
end

-- Middle-click mutes or unmutes without opening the panel; click opens it.
do
    host.reset()
    local clickCtx = host.ctx({ volume = 40 })
    local tile = host.find(controls.render(clickCtx), "volume")
    tile.onClick(clickCtx, { button = "middle", phase = "up" })
    host.check("volume middle-click: one command", #host.calls, 1)
    host.check("volume middle-click: mutes", host.calls[1] and host.calls[1][2], "volume mute")
    host.check("volume middle-click: no panel", controls.popout(clickCtx), nil)
    host.reset()
    tile.onClick(clickCtx, { button = "left", phase = "up" })
    host.check("volume click: no command", #host.calls, 0)
    host.check("volume click: sound panel", clickCtx.state.panel, "volume")
    host.reset()
end

-- On a vertical bar the layout keycap's tile is as tall as the volume tile,
-- so it sits as far from the capsule's top as the speaker does from its
-- bottom (it was shorter, and hugged the top).
do
    local sources = { { id = "us", name = "U.S.", short = "US" }, { id = "de", name = "German", short = "DE" } }
    local tree = controls.render(host.ctx({ inputSource = { id = "us", name = "U.S.", short = "US", sources = sources } }))
    local layout, volume = host.find(tree, "layout"), host.find(tree, "volume")
    assert(layout and volume, "no layout or volume tile")
    host.check("layout tile: as tall as volume", layout.h, volume.h)
end

-- Triggers select the panel on every bar and toggle controls once.
do
    host.reset()
    host.clock = 100
    for _, panel in { "wifi", "bluetooth", "batteries", "volume", "extras" } do
        local barA, barB = host.ctx({}), host.ctx({})
        controls.trigger(barA, { name = panel })
        controls.trigger(barB, { name = panel })
        host.fire()
        host.check("trigger " .. panel .. ": bar A panel", barA.state.panel, panel)
        host.check("trigger " .. panel .. ": bar B panel", barB.state.panel, panel)
        host.check("trigger " .. panel .. ": toggles once", #host.calls, 1)
        host.check("trigger " .. panel .. ": command", host.calls[1][2], "shell toggle controls")
        host.reset()
        host.clock += 1
    end
end

-- With several displays the panel opens on the one with focus, whichever bar
-- hears of the shortcut first; with none focused, on one of them.
do
    local function bar(focused: boolean): any
        return host.ctx({ bar = { style = {}, workspaces = { { id = "1", focused = true } } },
            workspaces = { { id = "1", focused = focused } } })
    end
    host.clock += 10
    host.reset()
    local other, focused = bar(false), bar(true)
    -- Drawn last, so the focused bar toggles at once (see togglePanel).
    other.state.panel = "wifi"
    controls.popout(other)
    controls.trigger(other, { name = "wifi" })
    host.check("displays: not on the other one", #host.calls, 0)
    controls.trigger(focused, { name = "wifi" })
    host.check("displays: on the focused one", #host.calls, 1)
    host.fire()
    host.check("displays: once", #host.calls, 1)

    host.clock += 10
    host.reset()
    controls.trigger(bar(false), { name = "wifi" })
    controls.trigger(bar(false), { name = "wifi" })
    host.fire()
    host.check("displays: none focused, once", #host.calls, 1)
    host.reset()

    -- Another panel's shortcut while one is open switches it: the open panel
    -- redraws with the new one, and a toggle would close it. The bar with
    -- the panel is drawn before the focused one hears of the shortcut.
    host.clock += 10
    other.state.panel = "wifi"
    controls.popout(other)
    host.clock += 10
    controls.trigger(other, { name = "volume" })
    controls.popout(other)
    controls.trigger(focused, { name = "volume" })
    host.fire()
    host.check("open panel: switched, not closed", #host.calls, 0)
    host.check("open panel: the new one", other.state.panel, "volume")
    -- The same shortcut again closes it.
    host.clock += 10
    controls.trigger(other, { name = "volume" })
    controls.popout(other)
    controls.trigger(focused, { name = "volume" })
    host.fire()
    host.check("open panel: same shortcut closes", #host.calls, 1)
    -- Closed (nothing redraws), another one opens.
    host.clock += 10
    host.reset()
    controls.trigger(other, { name = "batteries" })
    controls.trigger(focused, { name = "batteries" })
    host.fire()
    host.check("closed panel: another opens", #host.calls, 1)
    host.reset()
end

-- Bluetooth icon in the System capsule: off splits the rune around a diagonal
-- slash; on-idle keeps the full rune dimmed; connected adds the dot.
do
    local glass = host.lib("mullion/glass")
    local pills = host.lib("mullion/pills")
    local btLib = host.lib("bluetooth")
    local prevBtState = btLib.state
    local prevBtIcon = host.look.bluetoothIcon
    host.look.bluetoothIcon = pills.bluetoothIcon
    local function renderBt(state: { power: boolean, connected: number, help: string })
        btLib.state = function()
            return state
        end
        local tree = controls.render(host.ctx({}))
        return host.find(tree, "bluetooth")
    end

    local off = renderBt({ power = false, connected = 0, help = "Bluetooth: Off" })
    local offRune = host.find(off, "bt-rune")
    local offSlash = host.find(off, "bt-slash")
    host.check("bluetooth off: gapped rune", offRune and offRune.d, glass.BT_RUNE_OFF)
    host.check("bluetooth off: slash present", offSlash and offSlash.d, glass.BT_SLASH)
    host.check("bluetooth off: no connected dot", host.find(off, "bt-connected-dot"), nil)

    local idle = renderBt({ power = true, connected = 0, help = "Bluetooth: On" })
    local idleRune = host.find(idle, "bt-rune")
    host.check("bluetooth on-idle: full rune", idleRune and idleRune.d, glass.BT_RUNE)
    host.check("bluetooth on-idle: dimmed color", idleRune and idleRune.border, "foreground/0.8")
    host.check("bluetooth on-idle: no slash", host.find(idle, "bt-slash"), nil)
    host.check("bluetooth on-idle: no connected dot", host.find(idle, "bt-connected-dot"), nil)

    local conn = renderBt({ power = true, connected = 1, help = "Bluetooth: 1 connected" })
    local connRune = host.find(conn, "bt-rune")
    host.check("bluetooth connected: full rune", connRune and connRune.d, glass.BT_RUNE)
    host.check("bluetooth connected: full vibrancy", connRune and connRune.border, "foreground/0.96")
    host.check("bluetooth connected: no slash", host.find(conn, "bt-slash"), nil)
    host.check("bluetooth connected: dot present", host.find(conn, "bt-connected-dot") ~= nil, true)

    btLib.state = prevBtState
    host.look.bluetoothIcon = prevBtIcon
end

-- AirPods listening modes: the tick moves only when OmniWM took the Flex
-- command, which it refuses with an error after too many.
do
    host.reset()
    local noise = host.lib("mullion/noise-control")
    local listening = host.lib("mullion/listening")
    local pods = host.ctx({ outputs = { { id = "1", name = "AirPods Pro", default = true, transport = "bluetooth",
        kind = "airpodspro" } }, vars = {
        ["mullion.airpods"] = host.encode({ device = "AirPods Pro", mode = "off", modes = { "off", "transparency" },
            at = host.now }),
        ["mullion.airpodsCommands"] = host.encode({ version = 2, at = host.now }) } })
    pods.state.listeningOpen = true
    local row = host.find(noise.section(pods, 300), "mode:transparency")
    host.flexLeft = 0
    host.check("noise: refused command", (pcall(row.onClick, pods)), false)
    host.check("noise: refused, no tick", listening.shown(pods, noise.reading(pods), "mode"), "off")
    host.reset()
    row.onClick(pods)
    host.check("noise: taken, ticked", listening.shown(pods, noise.reading(pods), "mode"), "transparency")
end

-- The clock's rule above the date is as firm as the bar's other rules, also
-- over app windows (auto-hide).
do
    local glass = host.lib("mullion/glass")
    local bar = host.ctx({ clock = "09:41", date = "Thu 17 Dec", bar = { style = { vertical = true, autoHide = true } } })
    local pills = host.lib("mullion/pills")
    local rule = nil
    local shown = pills.clockBar(bar, { time = "09:41", date = "Thu 17 Dec", hour = "09", minute = "41", showDate = true })
    local function walk(node)
        if type(node) ~= "table" then
            return
        end
        if node.decorative and node.fill then
            rule = node
        end
        for _, child in ipairs(node) do
            walk(child)
        end
    end
    walk(shown)
    host.check("clock: over a window", glass.overWindow(bar), true)
    host.check("clock: rule", rule and rule.fill, glass.separatorFor(bar))
end

host.done("controls-widget")
