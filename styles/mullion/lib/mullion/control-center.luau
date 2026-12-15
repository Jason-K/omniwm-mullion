-- SPDX-License-Identifier: GPL-2.0-only
-- Copyright (C) 2026 olujicz
--
-- Native macOS 27 Golden Gate Control Center: one smoky Liquid Glass sheet,
-- like every other Mullion popover, holding the Overview's modules. A
-- module opens its detail in place (Wi-Fi, Bluetooth, Now Playing, Sound,
-- Displays), with a Back button; there are no tabs.

local glass = require("./glass")
local controls = require("./controls-ui")
local drag = require("./slider-drag")
local media = require("./media-panel")
local networkPanels = require("./network-panels")
local pills = require("./pills")
local power = require("./power")
local vars = require("./vars")
local scrollHud = require("./scroll-hud")
local util = require("./util")

local controlCenter = {}

-- The details a module opens (ctx.state.overviewDetail). Wi-Fi, Bluetooth
-- and Now Playing are drawn here from their models; Sound and Displays are
-- the widget's body (widgets/control-center/init.luau).
local DETAILS = table.freeze({
    wifi = "Wi-Fi",
    bluetooth = "Bluetooth",
    media = "Now Playing",
    sound = "Sound",
    displays = "Displays",
})

-- The detail open, or nil for the Overview: anything else stored is dropped.
function controlCenter.detail(state): string?
    local detail = state.overviewDetail
    if type(detail) == "string" and DETAILS[detail] then
        return detail
    end
    state.overviewDetail = nil
    return nil
end

-- Control Center opens on the Overview, not on the detail it was closed on
-- (OmniWM keeps the widget's state). OmniWM tells a widget neither that its
-- popover is open nor that it closed, and the bar button's click must stay
-- ui.popout (OmniWM opens the popover only for that exact value). So while
-- the sheet shows it renders at least every ALIVE seconds (keepAlive), and
-- a press on the bar button resets the detail only when the sheet has not
-- rendered for longer than that: the popover is closed and this press
-- opens it. A press that closes it leaves the detail alone, so the sheet
-- does not flash back to the Overview on its way out.
local ALIVE = 1
local function keepAlive(ctx)
    local state = ctx.state
    state.ccAliveAt = os.clock()
    if state.ccBeat == nil and omniwm ~= nil and omniwm.after ~= nil then
        state.ccBeat = omniwm.after(ALIVE, function()
            state.ccBeat = nil
            state.ccBeatAt = os.clock()
        end)
    end
end

function controlCenter.reset(owner, event, now: number?)
    if event.phase ~= "down" then
        return
    end
    local state = owner.state
    local alive = state.ccAliveAt
    if type(alive) == "number" and (now or os.clock()) - alive <= ALIVE * 1.5 then
        return -- the popover is open: this press closes it
    end
    state.overviewDetail = nil
    state.ccTitleHover = nil
end

local function opener(detail: string)
    return function(next)
        next.state.overviewDetail = detail
    end
end

-- Lightweight Wi-Fi model for Control Center's inline detail view (avoids a
-- circular require back through default/lib/wifi -> lib/look).
local function inlineWifiModel(ctx)
    local data = ctx.data.wifi
    local connection = ctx.data.connection
    local wired = connection ~= nil and connection.kind == "ethernet"
    if not data and not wired then
        return nil
    end
    local connected = data ~= nil and data.connected == true
    local m: { [string]: any } = {
        wired = wired,
        available = data ~= nil,
        power = data ~= nil and data.power == true,
        connected = connected,
        -- Steadied with the same thresholds and margin as the bar's fan
        -- (pills.steadyWifiLevel); each keeps its own history, so near a
        -- threshold the two can differ.
        level = pills.steadyWifiLevel(ctx, { rssi = if data then data.rssi else nil, connected = connected,
            level = if connected then 0 else -1 }),
        details = {},
        actions = {},
    }
    if data then
        m.status = if data.power then "On" else "Off"
        m.name = data.ssid or "Network name hidden"
        -- The connected row's summary comes from networkPanels.wifiSummary.
        if data.power and data.location ~= "authorized" then
            m.actions[#m.actions + 1] = {
                symbol = "location.fill",
                text = "Allow Location Access to show the network name",
                command = "wifi authorize",
                wrap = true,
                prompt = true,
            }
        end
    end
    m.actions[#m.actions + 1] = { symbol = "gearshape", text = "Wi-Fi Settings…", command = "wifi settings", wrap = true }
    return m
end

-- Lightweight Bluetooth model for Control Center's inline detail view.
-- AirPods report their buds and case instead of one battery; the level
-- shown is the lower bud's (power.budLevel), as in the batteries panel.
local function inlineBluetoothModel(ctx)
    local data = ctx.data.bluetooth
    if not data then
        return nil
    end
    local granted = data.access == "granted"
    local m: { [string]: any } = {
        power = data.power == true,
        granted = granted,
        status = if not granted then nil elseif data.power then "On" else "Off",
        devices = {},
        actions = {},
    }
    if data.power then
        for _, entry in data.devices or {} do
            local battery = if entry.connected then power.budLevel(entry) else nil
            m.devices[#m.devices + 1] = {
                name = entry.name,
                connected = entry.connected == true,
                symbol = power.deviceSymbol(entry.name, entry.kind),
                battery = battery,
                batteryText = if battery then ctx.format.percent(battery / 100) else nil,
                lowBattery = battery ~= nil and battery <= power.LOW,
            }
        end
    end
    if not granted then
        m.actions[#m.actions + 1] = {
            symbol = "lock.fill",
            text = "Allow Bluetooth access to list devices",
            command = "bluetooth authorize",
            wrap = true,
            prompt = true,
        }
    end
    m.actions[#m.actions + 1] = { symbol = "gearshape", text = "Bluetooth Settings…", command = "bluetooth settings" }
    return m
end
controlCenter.bluetoothModel = inlineBluetoothModel

-- The key OmniWM's Default Control Center (widgets/control-center/init.luau)
-- gives each display's brightness slider, followed by the display's id.
local BRIGHTNESS_PREFIX = "display-brightness-"

-- The ctx.state key of a display's brightness drag (lib/mullion/slider-drag),
-- in the Displays detail and the Overview's Display pill alike, so a level
-- dragged or released on one display never shows on another.
function controlCenter.brightnessDragKey(id: string): string
    return "brightnessDrag-" .. id
end

-- Dimmerly (optional): brightness for displays macOS can't dim itself, such
-- as DDC monitors, through Dimmerly's Local Control on 127.0.0.1. Only with
-- the Control Center widget's "dimmerly" option on (off by default); OmniWM's
-- own brightness (DisplayServices) keeps every display it can set. Reads
-- happen only while the sheet is drawn, at most every DIMMERLY_POLL seconds,
-- and an unanswered Dimmerly's displays drop back to "Unavailable" after
-- DIMMERLY_STALE.
local DIMMERLY_URL = "http://127.0.0.1:47321/v1/displays"
local DIMMERLY_POLL, DIMMERLY_STALE = 2, 10
local DIMMERLY_MAX = 16

-- Dimmerly's displays by upper-cased UUID, or nil for an answer that isn't
-- a list of displays.
local function dimmerlyDisplays(list): { [string]: { uuid: string, name: string, value: number } }?
    if type(list) ~= "table" then
        return nil
    end
    local displays = {}
    for index, display in ipairs(list) do
        if index > DIMMERLY_MAX then
            break
        end
        if type(display) == "table" and type(display.uuid) == "string" and type(display.brightness) == "number" then
            displays[string.upper(display.uuid)] = { uuid = display.uuid,
                name = if type(display.name) == "string" then display.name else "Display",
                value = math.clamp(display.brightness, 0, 100) }
        end
    end
    return displays
end

local function pollDimmerly(state)
    local now = os.clock()
    local polled = state.dimmerlyPolledAt
    if state.dimmerlyRequest or (type(polled) == "number" and now - polled < DIMMERLY_POLL) then
        return
    end
    state.dimmerlyPolledAt = now
    -- nil when OmniWM refuses it (127.0.0.1 not allowed yet): tried again
    -- after DIMMERLY_POLL.
    state.dimmerlyRequest = omniwm.http({ url = DIMMERLY_URL, response = "json", timeout = 2, maxBytes = 65536 },
        function(result)
            state.dimmerlyRequest = nil
            local displays = result.ok and type(result.json) == "table" and dimmerlyDisplays(result.json.displays)
            if displays then
                state.dimmerlyDisplays = displays
                state.dimmerlySeenAt = os.clock()
            end
        end)
end

-- Every display's brightness row: { id, name, value (0–100), available },
-- with the command OmniWM sets it by, or the UUID Dimmerly sets it by. The
-- main display comes first when OmniWM reports it without an id.
function controlCenter.brightnessDisplays(ctx)
    local b = ctx.data.brightness
    local rows = {}
    if b and b.available and not b.mainDisplayId then
        rows[1] = { id = "main", name = "Main Display", value = b.value, available = true, command = "brightness" }
    end
    for _, display in (b and b.displays) or {} do
        rows[#rows + 1] = { id = display.id, name = display.name, value = display.value,
            available = display.available == true,
            command = if display.available then "brightness display " .. display.id else nil }
    end
    if not util.setting(ctx, "dimmerly", false) then
        return rows
    end
    local state = ctx.state
    pollDimmerly(state)
    local seen = state.dimmerlySeenAt
    local dimmerly = state.dimmerlyDisplays
    if type(dimmerly) ~= "table" or type(seen) ~= "number" or os.clock() - seen > DIMMERLY_STALE then
        return rows
    end
    local matched = {}
    for _, row in rows do
        local key = if type(row.id) == "string" then string.upper(row.id) else nil
        local display = key and dimmerly[key]
        if display then
            matched[key] = true
            if not row.available then
                row.available, row.value, row.dimmerly = true, display.value, display.uuid
            end
        end
    end
    local rest = {}
    for key in dimmerly do
        if not matched[key] then
            rest[#rest + 1] = key
        end
    end
    table.sort(rest)
    for _, key in rest do
        local display = dimmerly[key]
        rows[#rows + 1] = { id = display.uuid, name = display.name, value = display.value, available = true,
            dimmerly = display.uuid }
    end
    return rows
end

-- Sets a brightnessDisplays row to percent (0–100): through OmniWM, or a
-- PUT to Dimmerly, whose answer (it keeps displays at 10 % or more) becomes
-- the row's value at once, so a released slider settles on it.
function controlCenter.setBrightness(state, row, percent: number)
    local value = math.clamp(math.round(percent), 0, 100)
    if row.dimmerly then
        local key = string.upper(row.dimmerly)
        omniwm.http({ url = DIMMERLY_URL .. "/" .. row.dimmerly, method = "PUT",
            headers = { ["Content-Type"] = "application/json" },
            body = string.format('{"brightness":%d}', value), response = "json", timeout = 2, maxBytes = 4096 },
            function(result)
                local shown = type(state.dimmerlyDisplays) == "table" and state.dimmerlyDisplays[key]
                if shown and result.ok and type(result.json) == "table" and type(result.json.brightness) == "number" then
                    shown.value = math.clamp(result.json.brightness, 0, 100)
                end
            end)
    elseif row.command then
        omniwm.run(string.format("%s set %d", row.command, value))
    end
end
-- The texts of its Night Shift card, which the upgrade below finds it by.
local ON_LABEL, OFF_LABEL, NIGHT_LABEL = "On", "Off", "Night Shift"

-- Upgrades the Displays detail's content tree in place with macOS 27 Golden
-- Gate interactive toggle switches (Night Shift) and brightness sliders.
local function upgradeControlCenterNode(ctx, node, depth: number)
    if type(node) ~= "table" or depth <= 0 then
        return
    end

    -- Interactive Night Shift card in the Displays detail: replace plain
    -- "On"/"Off" text with a real macOS 27 Liquid Glass toggle switch + badge.
    if node.onClick == "night-shift on" or node.onClick == "night-shift off" then
        local row = node[1]
        if type(row) == "table" and type(row[1]) == "table" and type(row[2]) == "table" and type(row[3]) == "table" then
            local label = row[2].text
            local stateText = row[3].text
            if label == NIGHT_LABEL and (stateText == ON_LABEL or stateText == OFF_LABEL) then
                local isOn = stateText == ON_LABEL
                local glyph = row[1]
                glyph.name = if isOn then "sun.horizon.fill" else "sun.horizon"
                glyph.w, glyph.h = 14, 14
                glyph.color = if isOn then "accentForeground" else "secondaryForeground"
                row[1] = glass.badge(isOn, glyph)
                row[3] = controls.toggle(ctx, isOn)
                return
            end
        end
    end

    for index, child in ipairs(node) do
        if type(child) == "table" then
            if type(child.key) == "string" and string.sub(child.key, 1, #BRIGHTNESS_PREFIX) == BRIGHTNESS_PREFIX
                and type(child.w) == "number" then
                -- Match Overview's Display pill: secondary sun glyph and
                -- tabular mono percentage so dragging never shifts the row.
                local leading = node[index - 1]
                if type(leading) == "table" and leading.name == "sun.max" and leading.color == nil then
                    leading.color = "secondaryForeground"
                end
                local trailing = node[index + 1]
                if type(trailing) == "table" and type(trailing.text) == "string" then
                    trailing.style = "mono"
                    trailing.color = "secondaryForeground"
                end
                node[index] = controls.slider(ctx, {
                    key = child.key, w = child.w, h = controls.SLIDER_H,
                    value = child.value, color = "accent",
                    dragging = drag.active(ctx.state,
                        controlCenter.brightnessDragKey(string.sub(child.key, #BRIGHTNESS_PREFIX + 1))),
                    help = child.help, onChange = child.onChange,
                })
            else
                upgradeControlCenterNode(ctx, child, depth - 1)
            end
        end
    end
end

-- A module badge's fill and glyph colour, the same as glass.badge in the
-- Bluetooth and Wi-Fi rows: filled (accent, or activeTint) when on, grey
-- when off.
local function activeBadgeColors(active: boolean, activeTint: string?)
    if not active then
        return "foreground/0.12", "secondaryForeground"
    end
    return activeTint or "accent", "accentForeground"
end

-- A module card on the Control Center sheet (glass.CARD_FILL, as look.group).
local function floatingModule(props)
    props.fill = props.fill or glass.CARD_FILL
    if props.onClick ~= nil then
        props.hover = props.hover or glass.HOVER
        glass.pressable(props, 0.97)
    end
    return props
end

-- The 36 pt round badge holding a module's icon, `fill` behind it.
local function badgeDisc(fill: string, icon)
    return ui.stack{ w = 36, h = 36, radius = 18, fill = fill, animate = glass.GENTLE, icon }
end

local function capsuleTile(L, opts)
    local w: number = opts.w
    local h: number = opts.h or 56
    local textW = math.max(40, w - 70)
    local badgeFill, iconColor = activeBadgeColors(opts.active, opts.tint)
    local icon = if opts.rune
        then ui.path{ w = 18, h = 18, viewBox = { 0, 0, 24, 24 }, d = glass.BT_RUNE,
            border = iconColor, borderWidth = 1.8 }
        else L.glyph{ name = opts.symbol, w = 17, h = 17, color = iconColor, pulse = opts.pulse }
    return ui.row(floatingModule({
        key = opts.key,
        w = w, h = h, radius = h / 2, pad = 10, gap = 9,
        onClick = opts.onClick, onRightClick = opts.onRightClick, help = opts.help,
        opacity = if opts.disabled then 0.55 else nil,
        badgeDisc(badgeFill, icon),
        ui.column{ gap = 1, grow = 1, center = false,
            L.text{ text = opts.title, size = 13, weight = "semibold", maxWidth = textW },
            L.text{ text = opts.subtitle, size = 11, color = "secondaryForeground", maxWidth = textW } },
    }))
end

-- Compact 56 pt Liquid Glass circular toggle holding a centered 36 pt badge
-- (matching capsuleTile's 10 pt ring and badge rhythm, never an opaque white disc).
local function circleToggle(L, opts)
    local size: number = opts.size or 56
    local on = opts.active == true
    local badgeFill, iconColor = activeBadgeColors(on, opts.tint)
    local props = {
        key = opts.key,
        w = size, h = size, radius = size / 2,
        onClick = opts.onClick, onRightClick = opts.onRightClick, help = opts.help,
        opacity = if opts.disabled then 0.55 else nil,
        badgeDisc(badgeFill, L.glyph{ name = opts.symbol, w = opts.iconSize or 17, h = opts.iconSize or 17,
            color = iconColor, pulse = opts.pulse }),
    }
    floatingModule(props)
    return ui.stack(props)
end

-- The Display pill's display: the main one when it can be set, else the
-- first that can.
local function primaryDisplay(ctx)
    local rows = controlCenter.brightnessDisplays(ctx)
    local b = ctx.data.brightness
    local main = b and b.available and (b.mainDisplayId or "main")
    local first
    for _, row in rows do
        if row.available then
            if row.id == main then
                return row
            end
            first = first or row
        end
    end
    return first
end

local GAP, PILL_H = 10, 56
-- Trackpad points per brightness step (a mouse wheel notch is one step),
-- the step in percent, and how long a step builds on the last one.
local SCROLL_POINTS, BRIGHTNESS_STEP = 12, 5
local BRIGHTNESS_HOLD: scrollHud.StepOptions = { hold = 1 }

-- Wi-Fi and Bluetooth capsules side by side.
local function heroRow(L, ctx, outerW: number)
    local halfW = (outerW - GAP) / 2

    -- Wi-Fi / Ethernet state
    local wifiData = ctx.data.wifi
    local conn = ctx.data.connection
    local wired = conn ~= nil and conn.kind == "ethernet"
    local wifiActive = wired or (wifiData ~= nil and wifiData.power and wifiData.connected)
    local wifiTitle = if wired then "Ethernet" else "Wi-Fi"
    local wifiSub = if wired then "Connected"
        elseif not wifiData then "Unavailable"
        elseif not wifiData.power then "Off"
        elseif wifiData.ssid and wifiData.ssid ~= "" then wifiData.ssid
        elseif wifiData.connected then "Connected"
        else "Not Connected"
    local wifiSymbol = if wired then "network"
        elseif wifiData and wifiData.power then "wifi"
        else "wifi.slash"

    -- Bluetooth state
    local bt = ctx.data.bluetooth
    local btConnected = 0
    if bt and bt.devices then
        for _, device in bt.devices do
            if device.connected then
                btConnected += 1
            end
        end
    end
    local btGranted = bt ~= nil and bt.access == "granted"
    local btActive = bt ~= nil and bt.power
    local btSub = if not bt then "Unavailable"
        elseif not btGranted then "Allow Access"
        elseif not bt.power then "Off"
        elseif btConnected > 0 then (tostring(btConnected) .. " Connected")
        else "On"

    return ui.row{ w = outerW, gap = GAP,
        capsuleTile(L, {
            w = halfW, h = PILL_H, active = wifiActive, symbol = wifiSymbol,
            title = wifiTitle, subtitle = wifiSub,
            onClick = opener("wifi"),
            onRightClick = "wifi settings",
            help = "Show Wi-Fi details (right-click for Settings)",
        }),
        capsuleTile(L, {
            w = halfW, h = PILL_H, active = btActive, rune = true,
            title = "Bluetooth", subtitle = btSub,
            onClick = if bt and not btGranted then "bluetooth authorize"
                else opener("bluetooth"),
            onRightClick = "bluetooth settings",
            help = if bt and not btGranted then "Allow Bluetooth Access"
                else "Show Bluetooth details (right-click for Settings)",
        }) }
end

-- OmniWM's Dim Inactive Windows: whether it is on, and the tile's click.
-- Widgets cannot read the setting, so the Mullion helper publishes it as
-- mullion.dimming (widgets/helper/provider.zsh), within a few seconds of a
-- change. Without a reading (the helper not running) the state is unknown:
-- nil, and the tile claims neither On nor Off. A click still toggles it.
-- With a reading, a click flips the tile at once (ctx.state.ccDim) and keeps
-- that until the reading changes, or for DIM_HOLD seconds at most. A changed
-- reading ends the click, so dimming turned back another way shows.
local DIM_HOLD = 10
-- The helper publishes mullion.dimming only when it changes, so its age
-- says nothing. mullion.menubar, from the same provider, goes out at least
-- every 2 minutes: when that is older than DIM_STALE seconds, the helper died
-- without publishing "off", and the dimming reading counts as none. Aging
-- reads os.time(), which Control Center's interval (60 s) already allows for.
local DIM_STALE = 150
local function dimming(ctx): (boolean?, (any) -> ())
    local _, helperGone = vars.read(ctx, "mullion.menubar", DIM_STALE)
    local reading = if helperGone then nil else vars.read(ctx, "mullion.dimming")
    local known: boolean? = if reading and reading.off ~= true then reading.enabled == true else nil
    local on: boolean? = known
    local pending = ctx.state.ccDim
    if pending and (known == nil or pending.from ~= known or os.time() - pending.at >= DIM_HOLD) then
        ctx.state.ccDim = nil
    elseif pending then
        on = pending.on
    end
    local function toggle(next)
        next.state.ccDim = if on == nil then nil else { on = not on, from = known, at = os.time() }
        omniwm.run("toggle-inactive-dimming")
    end
    return on, toggle
end
-- Public for its test (tests/control-center.test.luau).
controlCenter.dimming = dimming
controlCenter.DIM_STALE = DIM_STALE

-- Quick toggles row: on Macs with a battery, Dark Mode, Night Shift and Dim
-- Inactive sit as compact glass circles beside the Battery capsule (its
-- percentage as the title, so it fits the narrower capsule). On desktop Macs
-- Dark Mode and Night Shift are half-width capsules aligned with the columns
-- above, and Dim Inactive a full-width capsule under them: three capsules in
-- one row would cut their titles short.
local function togglesRow(L, ctx, outerW: number)
    local dimOn, dimToggle = dimming(ctx)
    local dimState = if dimOn == nil then "Unknown" elseif dimOn then "On" else "Off"
    local dimHelp = "Dim Inactive Windows: " .. dimState
        .. (if dimOn == nil then " (the Mullion helper shows it)" else "")
    local dimPulse = if dimOn == nil then nil else glass.bounce(if dimOn then "cc-dim-on" else "cc-dim-off")
    local isDark = not glass.isLight(ctx)
    local night = ctx.data.nightShift
    local nightAvail = night ~= nil and night.available
    local nightOn = nightAvail and night.enabled
    local nightCmd = if not nightAvail then nil elseif nightOn then "night-shift off" else "night-shift on"
    -- Tooltips: the state, then what a click does.
    local darkHelp = "Dark Mode: " .. (if isDark then "On. Click to turn off" else "Off. Click to turn on")
    local nightHelp = if not nightAvail then "Night Shift: Unavailable"
        elseif nightOn then "Night Shift: On. Click to turn off" else "Night Shift: Off. Click to turn on"
    local darkPulse = glass.bounce(if isDark then "cc-dark" else "cc-light")
    local nightPulse = if nightAvail then glass.bounce(if nightOn then "cc-night-on" else "cc-night-off") else nil

    if ctx.data.battery ~= nil then
        local level = ctx.data.battery
        local charging = ctx.data.charging == true
        return ui.row{ w = outerW, gap = GAP,
            circleToggle(L, {
                key = "dark-mode",
                size = PILL_H, active = isDark, symbol = "circle.lefthalf.filled",
                onClick = "appearance toggle",
                help = darkHelp, pulse = darkPulse,
            }),
            circleToggle(L, {
                key = "night-shift",
                size = PILL_H, active = nightOn, disabled = not nightAvail, symbol = "sun.horizon.fill",
                onClick = nightCmd, onRightClick = "brightness settings",
                help = nightHelp, pulse = nightPulse,
            }),
            circleToggle(L, {
                size = PILL_H, active = dimOn == true, symbol = "sun.min.fill",
                onClick = dimToggle, help = dimHelp, pulse = dimPulse,
            }),
            capsuleTile(L, {
                w = outerW - PILL_H * 3 - GAP * 3, h = PILL_H, active = true,
                tint = if level <= power.LOW and not charging then "warning" else "success",
                symbol = L.batterySymbol(level, charging), title = ctx.format.percent(level / 100),
                subtitle = "Battery", onClick = "battery settings",
            }) }
    end

    local halfW = (outerW - GAP) / 2
    local nightSub = if not nightAvail then "Unavailable"
        elseif nightOn then "On" else "Off"
    return ui.column{ w = outerW, gap = GAP, center = false, ui.row{ w = outerW, gap = GAP,
        capsuleTile(L, {
            key = "dark-mode", help = darkHelp,
            w = halfW, h = PILL_H, active = isDark, symbol = "circle.lefthalf.filled",
            title = "Dark Mode",
            subtitle = if isDark then "On" else "Off",
            onClick = "appearance toggle",
            pulse = darkPulse,
        }),
        capsuleTile(L, {
            key = "night-shift", help = nightHelp,
            w = halfW, h = PILL_H, active = nightOn, disabled = not nightAvail, symbol = "sun.horizon.fill",
            title = "Night Shift", subtitle = nightSub,
            onClick = nightCmd, onRightClick = "brightness settings",
            pulse = nightPulse,
        }) },
        capsuleTile(L, {
            w = outerW, h = PILL_H, active = dimOn == true, symbol = "sun.min.fill",
            title = "Dim Inactive Windows", subtitle = dimState,
            onClick = dimToggle, help = dimHelp, pulse = dimPulse,
        }) }
end

-- A module's title that opens its detail: the title and a chevron, 16 pt
-- high, the whole row a plain click. No hover fill, which would hug the
-- text: on hover the chevron brightens and steps 2 pt right, the way a
-- disclosure answers on macOS. The hover is kept in ctx.state.ccTitleHover,
-- since a hover fill cannot recolour a child.
local TITLE_H = 16
local function openingTitle(L, ctx, title: string, width: number, detail: string)
    local hovered = ctx.state.ccTitleHover == detail
    return ui.row{ w = width, h = TITLE_H, gap = 4, help = "Show " .. title,
        onHover = function(owner, event)
            if event.phase == "began" then
                owner.state.ccTitleHover = detail
            elseif event.phase == "ended" and owner.state.ccTitleHover == detail then
                owner.state.ccTitleHover = nil
            end
        end,
        onClick = function(owner)
            owner.state.ccTitleHover = nil
            owner.state.overviewDetail = detail
        end,
        L.panelTitle(title, width - 14),
        ui.box{ grow = 1 },
        L.glyph{ key = "cc-open-" .. detail, name = "chevron.right", w = 10, h = 10,
            color = if hovered then "foreground" else "secondaryForeground",
            dx = if hovered then 2 else 0, animate = glass.GENTLE } }
end

-- A floating pill with a title over a slider row: 12 pt padding, a 16 pt
-- title that opens `detail`, 4 pt and the 24 pt slider row, held fixed for
-- overviewHeight.
local SLIDER_PILL_H = 12 + TITLE_H + 4 + controls.SLIDER_H + 12
local function sliderPill(L, ctx, outerW: number, title: string, detail: string, row)
    return ui.column(floatingModule({
        w = outerW, h = SLIDER_PILL_H, radius = 24, pad = 12, gap = 4, center = false,
        openingTitle(L, ctx, title, outerW - 24, detail),
        row,
    }))
end

-- A slider pill's row when there is nothing to set: the title still opens
-- the detail (output devices, Night Shift, Displays Settings).
local function unavailableRow(L, inner: number)
    return ui.row{ w = inner, h = controls.SLIDER_H,
        L.text{ text = "Unavailable", size = 13, color = "secondaryForeground", maxWidth = inner } }
end

-- The main display's brightness, or "Unavailable" when none can be set.
-- Leading and trailing slots match soundPill's mute button (22 pt) and
-- trailing value slot (28 pt) so the Display and Sound slider tracks line
-- up vertically.
local function displayPill(L, ctx, outerW: number)
    local inner = outerW - 24
    local disp = primaryDisplay(ctx)
    if not disp then
        return sliderPill(L, ctx, outerW, "Display", "displays", unavailableRow(L, inner))
    end
    local dragKey = controlCenter.brightnessDragKey(disp.id)
    local level = drag.level(ctx.state, dragKey, math.clamp(disp.value / 100, 0, 1))
    local dragging = drag.active(ctx.state, dragKey)
    -- Per display, so a step never builds on another display's level.
    local hudKey = "ccBrightnessHud-" .. disp.id
    -- Scrolling over the slider steps the brightness by 5%, as the bar's
    -- brightness tile did; a step within a second builds on the last one,
    -- which OmniWM may not have reported yet (scroll-hud.luau). It starts
    -- from what the slider shows, so a drag in between is not undone.
    local function scroll(owner, event)
        local steps = util.scrollSteps(owner, "ccBrightnessScroll-" .. disp.id, event, SCROLL_POINTS)
        if steps ~= 0 then
            local shown = drag.level(owner.state, dragKey, math.clamp(disp.value / 100, 0, 1))
            local value = scrollHud.step(owner.state, hudKey, math.round(shown * 100),
                steps * BRIGHTNESS_STEP, nil, BRIGHTNESS_HOLD)
            controlCenter.setBrightness(owner.state, disp, value)
        end
    end
    local state = ctx.state
    -- A drag ends any scroll run, so the next scroll starts from the drag.
    local function apply(value: number)
        state[hudKey .. "Target"] = nil
        controlCenter.setBrightness(state, disp, value * 100)
    end
    return sliderPill(L, ctx, outerW, "Display", "displays", ui.row{ w = inner, gap = 8,
        ui.stack{ w = 22, h = 22, L.glyph{ name = "sun.min", size = 14, color = "secondaryForeground" } },
        ui.row{ onScroll = scroll, controls.slider(ctx, {
            key = "cc-display-brightness-" .. disp.id, w = inner - 66, h = controls.SLIDER_H,
            color = "accent",
            value = level,
            dragging = dragging,
            onChange = drag.handler(dragKey, apply),
        }) },
        controls.trailingValue(L, ctx, { key = "cc-display", symbol = "sun.max", size = 16,
            level = level, dragging = dragging }) })
end

-- The output volume, with a mute button, or "Unavailable".
local function soundPill(L, ctx, outerW: number)
    local vol = ctx.data.volume
    local inner = outerW - 24
    if vol == nil then
        return sliderPill(L, ctx, outerW, "Sound", "sound", unavailableRow(L, inner))
    end
    local muted = ctx.data.muted == true
    return sliderPill(L, ctx, outerW, "Sound", "sound", controls.volumeRow(L, ctx, { key = "cc-sound",
        w = inner, sliderW = inner - 66, muteH = 22, muted = muted, mute = "volume mute",
        level = math.clamp(vol / 100, 0, 1) }))
end

-- The Overview's modules, top to bottom: Now Playing is the music widget's
-- own (media-panel.luau), without lyrics, between hairlines, under a title
-- that opens it with lyrics; then the toggles and the Display and Sound
-- pills, whose titles open their details.
local function overviewModules(L, ctx, outerW: number, nowPlaying)
    local items = { heroRow(L, ctx, outerW), glass.divider(ctx, outerW),
        openingTitle(L, ctx, "Now Playing", outerW, "media") }
    for _, row in ipairs(media.rows(L, ctx, nowPlaying, outerW, { lyrics = false, title = false })) do
        items[#items + 1] = row
    end
    items[#items + 1] = glass.divider(ctx, outerW)
    items[#items + 1] = togglesRow(L, ctx, outerW)
    items[#items + 1] = displayPill(L, ctx, outerW)
    items[#items + 1] = soundPill(L, ctx, outerW)
    return items
end

-- The Overview's height with music playing, which every detail keeps
-- (controlCenter.panel), so the popover, centred on its bar button, does not
-- move when a detail opens. It changes only with the Mac: a battery puts
-- the toggles on one row.
local function overviewHeight(ctx): number
    local hairline = glass.hairlineFor(ctx)
    local toggles = if ctx.data.battery ~= nil then PILL_H else PILL_H * 2 + GAP
    return PILL_H + 2 * GAP + hairline + TITLE_H + GAP + media.ART + 2 * GAP + hairline + GAP + toggles
        + 2 * (GAP + SLIDER_PILL_H)
end

-- Native macOS 27 Golden Gate Control Center: one smoky Liquid Glass sheet
-- (look.panel, the same as Bluetooth, Wi-Fi and Sound) holding the
-- Overview's module cards, or the detail one of them opened (props.detail)
-- under a Back button. Every view has the Overview's height, top-aligned,
-- and scrolls if it is taller, so opening a detail never moves the popover.
function controlCenter.panel(L, ctx, props, panelOpen: number, panelClose: number)
    local outerW: number = props.w or 308
    local innerW = outerW - 2 * glass.PANEL_PAD
    local detail: string? = props.detail
    keepAlive(ctx)
    local bodyH = overviewHeight(ctx)
    local function sheet(rows)
        local body: { [any]: any } = { key = "cc-body-" .. (detail or "overview"), w = innerW, h = bodyH,
            gap = GAP, center = false, scroll = true }
        for _, row in ipairs(rows) do
            body[#body + 1] = row
        end
        return L.panel(ctx, { w = outerW, gap = GAP, open = panelOpen, close = panelClose, ui.column(body) })
    end
    if detail == nil then
        return sheet(overviewModules(L, ctx, innerW, props.media))
    end
    local function back(owner)
        owner.state.overviewDetail = nil
    end
    if detail == "wifi" then
        return sheet(networkPanels.wifiRows(L, ctx, inlineWifiModel(ctx), innerW, back))
    elseif detail == "bluetooth" then
        return sheet(networkPanels.bluetoothRows(L, ctx, inlineBluetoothModel(ctx), innerW, back))
    end
    local header = networkPanels.backHeader(L, "cc-" .. detail .. "-back", back, DETAILS[detail], innerW)
    if detail == "media" then
        local rows = { header }
        for _, row in ipairs(media.rows(L, ctx, props.media, innerW, { title = false })) do
            rows[#rows + 1] = row
        end
        return sheet(rows)
    end
    local content = props[2]
    if detail == "sound" and type(content) == "table" and type(content[1]) == "table"
        and content[1].key == "sound-header" then
        -- audio.content's own "Sound" title becomes the Back header.
        content[1][1] = header
        return sheet({ content })
    end
    upgradeControlCenterNode(ctx, content, 6)
    return sheet({ header, content })
end

return table.freeze(controlCenter)
