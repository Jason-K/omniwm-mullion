-- SPDX-License-Identifier: GPL-2.0-only
-- Copyright (C) 2026 olujicz
--
-- Native macOS 27 Golden Gate Control Center: one smoky Liquid Glass sheet,
-- like every other Mullion popover, holding the Overview's modules, and
-- toggles and sliders in the other tabs.

local glass = require("./glass")
local controls = require("./controls-ui")
local drag = require("./slider-drag")
local media = require("./media-panel")
local networkPanels = require("./network-panels")
local pills = require("./pills")
local power = require("./power")
local vars = require("./vars")

local controlCenter = {}
local TAB_SLIDE = table.freeze({ response = 0.26, bounce = 0.12 })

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
            local battery = if entry.connected then entry.battery else nil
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

-- The key OmniWM's Default Control Center (widgets/control-center/init.luau)
-- gives each display's brightness slider, followed by the display's id.
local BRIGHTNESS_PREFIX = "display-brightness-"
-- The texts of its Night Shift card, which the upgrade below finds it by.
local ON_LABEL, OFF_LABEL, NIGHT_LABEL = "On", "Off", "Night Shift"

-- Upgrades Control Center's sub-tab content tree in place with macOS 27 Golden
-- Gate interactive toggle switches (Night Shift) and brightness sliders.
-- dragId, the display whose slider is being dragged, is looked up once by
-- the caller, not at each node of the tree.
local function upgradeControlCenterNode(ctx, node, depth: number, dragId: string?)
    if type(node) ~= "table" or depth <= 0 then
        return
    end

    -- Interactive Night Shift card in the Displays sub-tab: replace plain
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
                row[1] = glass.badge(isOn, glyph, "warning")
                row[3] = controls.toggle(ctx, isOn, { color = "warning" })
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
                    value = child.value, color = "accent", dragging = dragId ~= nil and child.key == BRIGHTNESS_PREFIX .. dragId,
                    help = child.help, onChange = child.onChange,
                })
            elseif child.key == nil and type(child.value) == "number" and type(child.w) == "number"
                and child.h == 12 and type(child.onChange) == "function" then
                -- Upgrade OmniWM's default Media tab scrub bar to Mullion's
                -- Liquid Glass scrub bar with drag-lens tracking.
                local forward = child.onChange
                node[index] = controls.scrubBar(ctx, {
                    key = "cc-media-scrub", w = child.w, h = 20, trackH = 4,
                    value = drag.level(ctx.state, "ccMediaDrag", child.value),
                    dragging = drag.active(ctx.state, "ccMediaDrag"),
                    onChange = drag.handler("ccMediaDrag", function(level: number)
                        forward(ctx, { phase = "ended", value = level })
                    end),
                })
            elseif type(child.value) == "number" and child.h == 4 and child.fill == "foreground/0.08"
                and child.onChange == nil then
                -- Upgrade System tab gauges to macOS 27 Small over-glass
                -- progress bars so the empty track stays crisp in Light Mode.
                child.h = 6
                child.radius = 3
                child.fill = glass.emptyTrack(ctx)
            elseif child.h == 4 and child.radius == 2 and child.fill == "foreground/0.12"
                and child.onChange == nil and type(child[1]) == "table" then
                -- Upgrade compact Weather tab range tracks so the empty track
                -- stays legible in Light Mode.
                child.fill = glass.emptyTrack(ctx)
            else
                upgradeControlCenterNode(ctx, child, depth - 1, dragId)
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
        w = size, h = size, radius = size / 2,
        onClick = opts.onClick, onRightClick = opts.onRightClick, help = opts.help,
        opacity = if opts.disabled then 0.55 else nil,
        badgeDisc(badgeFill, L.glyph{ name = opts.symbol, w = opts.iconSize or 17, h = opts.iconSize or 17,
            color = iconColor, pulse = opts.pulse }),
    }
    floatingModule(props)
    return ui.stack(props)
end

local function primaryDisplay(ctx)
    local b = ctx.data.brightness
    if not b then
        return nil
    end
    if b.available then
        local id = b.mainDisplayId
        return {
            id = id or "main",
            value = b.value,
            command = if id then ("brightness display " .. id) else "brightness",
        }
    end
    for _, display in b.displays or {} do
        if display.available then
            return {
                id = display.id,
                value = display.value,
                command = "brightness display " .. display.id,
            }
        end
    end
    return nil
end

local GAP, PILL_H = 10, 56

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
            onClick = function(next) next.state.overviewDetail = "wifi" end,
            onRightClick = "wifi settings",
            help = "Show Wi-Fi details (right-click for Settings)",
        }),
        capsuleTile(L, {
            w = halfW, h = PILL_H, active = btActive, rune = true,
            title = "Bluetooth", subtitle = btSub,
            onClick = if bt and not btGranted then "bluetooth authorize"
                else function(next) next.state.overviewDetail = "bluetooth" end,
            onRightClick = "bluetooth settings",
            help = if bt and not btGranted then "Allow Bluetooth Access"
                else "Show Bluetooth details (right-click for Settings)",
        }) }
end

-- OmniWM's Dim Inactive Windows: whether it is on, and the tile's click.
-- Widgets cannot read the setting, so the Mullion helper publishes it as
-- mullion.dimming (widgets/helper/provider.zsh), within a few seconds of a
-- change. A click flips the tile at once (ctx.state.ccDim) and keeps that
-- until the helper's reading changes, or for DIM_HOLD seconds, so a helper
-- that is not running does not leave the tile stuck. A changed reading ends
-- the click, so dimming turned back another way within DIM_HOLD shows.
local DIM_HOLD = 10
local function dimming(ctx)
    local reading = vars.read(ctx, "mullion.dimming")
    local known: boolean? = if reading and reading.off ~= true then reading.enabled == true else nil
    local on = known == true
    local pending = ctx.state.ccDim
    if pending and pending.from ~= known then
        ctx.state.ccDim = nil
    elseif pending and (known == nil or os.time() - pending.at < DIM_HOLD) then
        on = pending.on
    end
    local function toggle(next)
        next.state.ccDim = { on = not on, from = known, at = os.time() }
        omniwm.run("toggle-inactive-dimming")
    end
    return on, toggle
end
-- Public for its test (tests/control-center.test.luau).
controlCenter.dimming = dimming

-- Quick toggles row: on Macs with a battery, Dark Mode, Night Shift and Dim
-- Inactive sit as compact glass circles beside the Battery capsule (its
-- percentage as the title, so it fits the narrower capsule). On desktop Macs
-- Dark Mode and Night Shift are half-width capsules aligned with the columns
-- above, and Dim Inactive a full-width capsule under them: three capsules in
-- one row would cut their titles short.
local function togglesRow(L, ctx, outerW: number)
    local dimOn, dimToggle = dimming(ctx)
    local dimHelp = if dimOn then "Dim Inactive Windows: On" else "Dim Inactive Windows: Off"
    local dimPulse = glass.bounce(if dimOn then "cc-dim-on" else "cc-dim-off")
    local isDark = not glass.isLight(ctx)
    local night = ctx.data.nightShift
    local nightAvail = night ~= nil and night.available
    local nightOn = nightAvail and night.enabled
    local nightCmd = if not nightAvail then nil elseif nightOn then "night-shift off" else "night-shift on"
    local darkPulse = glass.bounce(if isDark then "cc-dark" else "cc-light")
    local nightPulse = if nightAvail then glass.bounce(if nightOn then "cc-night-on" else "cc-night-off") else nil

    if ctx.data.battery ~= nil then
        local level = ctx.data.battery
        local charging = ctx.data.charging == true
        return ui.row{ w = outerW, gap = GAP,
            circleToggle(L, {
                size = PILL_H, active = isDark, symbol = "circle.lefthalf.filled",
                onClick = "appearance toggle", onRightClick = "appearance settings",
                help = "Dark Mode", pulse = darkPulse,
            }),
            circleToggle(L, {
                size = PILL_H, active = nightOn, disabled = not nightAvail, symbol = "sun.horizon.fill",
                tint = "warning", onClick = nightCmd, onRightClick = "brightness settings",
                help = if nightAvail then "Night Shift" else "Night Shift (Unavailable)", pulse = nightPulse,
            }),
            circleToggle(L, {
                size = PILL_H, active = dimOn, symbol = "sun.min.fill",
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
            w = halfW, h = PILL_H, active = isDark, symbol = "circle.lefthalf.filled",
            title = "Dark Mode",
            subtitle = if isDark then "On" else "Off",
            onClick = "appearance toggle", onRightClick = "appearance settings",
            pulse = darkPulse,
        }),
        capsuleTile(L, {
            w = halfW, h = PILL_H, active = nightOn, disabled = not nightAvail, tint = "warning", symbol = "sun.horizon.fill",
            title = "Night Shift", subtitle = nightSub,
            onClick = nightCmd, onRightClick = "brightness settings",
            pulse = nightPulse,
        }) },
        capsuleTile(L, {
            w = outerW, h = PILL_H, active = dimOn, symbol = "sun.min.fill",
            title = "Dim Inactive Windows", subtitle = if dimOn then "On" else "Off",
            onClick = dimToggle, help = dimHelp, pulse = dimPulse,
        }) }
end

-- A floating pill with a title over a slider row: 12 pt padding, a 16 pt
-- title, 4 pt and the 24 pt slider row, held fixed for overviewHeight.
local SLIDER_PILL_H = 12 + 16 + 4 + controls.SLIDER_H + 12
local function sliderPill(L, outerW: number, title: string, row)
    return ui.column(floatingModule({
        w = outerW, h = SLIDER_PILL_H, radius = 24, pad = 12, gap = 4, center = false,
        L.panelTitle(title, outerW - 24),
        row,
    }))
end

-- The main display's brightness, when it can be set. Leading and trailing
-- slots match soundPill's mute button (22 pt) and trailing value slot (28 pt)
-- so the Display and Sound slider tracks line up vertically.
local function displayPill(L, ctx, outerW: number)
    local disp = primaryDisplay(ctx)
    if not disp then
        return nil
    end
    local inner = outerW - 24
    local level = drag.level(ctx.state, "ccBrightnessDrag", math.clamp(disp.value / 100, 0, 1))
    local dragging = drag.active(ctx.state, "ccBrightnessDrag")
    return sliderPill(L, outerW, "Display", ui.row{ w = inner, gap = 8,
        ui.stack{ w = 22, h = 22, L.glyph{ name = "sun.min", size = 14, color = "secondaryForeground" } },
        controls.slider(ctx, {
            key = "cc-display-brightness-" .. disp.id, w = inner - 66, h = controls.SLIDER_H,
            color = "accent",
            value = level,
            dragging = dragging,
            onChange = drag.handler("ccBrightnessDrag", drag.setPercent(disp.command)),
        }),
        controls.trailingValue(L, ctx, { key = "cc-display", symbol = "sun.max", size = 16,
            level = level, dragging = dragging }) })
end

-- The output volume, with a mute button.
local function soundPill(L, ctx, outerW: number)
    local vol = ctx.data.volume
    if vol == nil then
        return nil
    end
    local muted = ctx.data.muted == true
    local inner = outerW - 24
    return sliderPill(L, outerW, "Sound", controls.volumeRow(L, ctx, { key = "cc-sound",
        w = inner, sliderW = inner - 66, muteH = 22, muted = muted, mute = "volume mute",
        level = math.clamp(vol / 100, 0, 1) }))
end

-- The Overview tab's modules, top to bottom: Now Playing is the music
-- widget's own (media-panel.luau), without lyrics, between hairlines.
local function overviewModules(L, ctx, outerW: number, nowPlaying)
    local items = { heroRow(L, ctx, outerW), glass.divider(ctx, outerW) }
    for _, row in media.rows(L, ctx, nowPlaying, outerW, { lyrics = false }) do
        items[#items + 1] = row
    end
    items[#items + 1] = glass.divider(ctx, outerW)
    items[#items + 1] = togglesRow(L, ctx, outerW)
    local display = displayPill(L, ctx, outerW)
    if display then
        items[#items + 1] = display
    end
    local sound = soundPill(L, ctx, outerW)
    if sound then
        items[#items + 1] = sound
    end
    return items
end

-- The Overview's height with music playing, which every tab's sheet keeps
-- (controlCenter.panel), so the popover, centred on its bar button, does not
-- move when the tab changes. It changes only with the Mac: a battery puts
-- the toggles on one row; the Display and Sound pills show when they can.
local function overviewHeight(ctx): number
    local hairline = glass.hairlineFor(ctx)
    local toggles = if ctx.data.battery ~= nil then PILL_H else PILL_H * 2 + GAP
    local height = PILL_H + 2 * GAP + hairline + media.ART + 2 * GAP + hairline + GAP + toggles
    if primaryDisplay(ctx) then
        height += GAP + SLIDER_PILL_H
    end
    if ctx.data.volume ~= nil then
        height += GAP + SLIDER_PILL_H
    end
    return height
end

-- Native macOS 27 Golden Gate Control Center: one smoky Liquid Glass sheet
-- (look.panel, the same as Bluetooth, Wi-Fi and Sound) holding
-- * the tab switcher at the top;
-- * on Overview, module cards: capsule toggles (solid white when active),
--   the Now Playing squircle and the Display / Sound slider pills;
-- * on the other tabs (Audio, Displays, Media, Calendar, Weather, System),
--   that tab's content.
-- Every tab has the Overview's height, top-aligned, and scrolls if it is
-- taller, so switching tabs never moves the popover.
function controlCenter.panel(L, ctx, props, panelOpen: number, panelClose: number)
    local outerW: number = props.w or 308
    local innerW = outerW - 2 * glass.PANEL_PAD
    local tabs = props[2]
    local tabBar = tabs
    if type(tabs) == "table" and #tabs >= 2 then
        -- The macOS 27 UI Kit's over-glass segmented control (Large, 28 pt):
        -- segments flush with the control, the selected one solid accent with
        -- a white symbol (a lens that slides between segments), and 1 x 18 pt
        -- dividers that fade out next to it. It spans the sheet's content
        -- width, inset like every other row of the panel.
        local count = #tabs
        local tabWidth = (innerW - (count - 1)) / count
        local chosen = {}
        local activeIndex = 1
        local row: { [any]: any } = { w = innerW, h = 28, gap = 0, pad = 0 }
        for index, tab in ipairs(tabs) do
            if type(tab) == "table" then
                local active = tab.fill ~= nil
                chosen[index] = active
                if active then
                    activeIndex = index
                end
                tab.w = tabWidth
                tab.h = 28
                tab.radius = 14
                tab.fill = nil
                tab.shadow = nil
                tab.shadowRadius = nil
                tab.shadowOffset = nil
                tab.hover = if active then nil else glass.HOVER
                tab.pressFill = if active then nil else glass.PRESS_FILL
                tab.pressScale = if active then nil else glass.PRESS
                local prevClick = tab.onClick
                if type(prevClick) == "function" then
                    tab.onClick = function(owner, event)
                        owner.state.overviewDetail = nil
                        prevClick(owner, event)
                    end
                end
                local glyph = tab[1]
                if type(glyph) == "table" then
                    glyph.color = if active then "#FFFFFFFF" else glass.IDLE_SYMBOL
                end
                row[#row + 1] = tab
            end
        end
        for index = count - 1, 1, -1 do
            local divided = not chosen[index] and not chosen[index + 1]
            table.insert(row, index + 1, ui.box{
                key = "cc-tab-div-" .. tostring(index),
                w = 1,
                h = 18,
                radius = 0.5,
                fill = glass.SEPARATOR,
                opacity = if divided then 1 else 0,
                animate = glass.GENTLE,
                decorative = true,
            })
        end
        local lens = ui.box{
            key = "cc-tab-lens",
            align = "leading",
            dx = (activeIndex - 1) * (tabWidth + 1),
            w = tabWidth,
            h = 28,
            radius = 14,
            fill = "accent",
            animate = TAB_SLIDE,
            trail = true,
            decorative = true,
        }
        tabBar = ui.stack{
            key = "cc-tab-bar",
            w = innerW,
            radius = 14,
            fill = glass.CARD_FILL,
            ui.stack{ w = innerW, h = 28, align = "leading", lens, ui.row(row) },
        }
    end

    -- The tab the widget resolved (widgets/control-center: a stored "displays"
    -- or unknown tab becomes a real one), so the sheet and the switcher agree.
    local tabId = props.tab or ctx.state.tab or (ctx.data.settings or {}).tab or "overview"
    local bodyH = overviewHeight(ctx)
    local function sheet(rows)
        local body: { [any]: any } = { key = "cc-body-" .. tabId, w = innerW, h = bodyH, gap = GAP,
            center = false, scroll = true }
        for _, row in ipairs(rows) do
            body[#body + 1] = row
        end
        local panel: { [any]: any } = { w = outerW, gap = GAP, open = panelOpen, close = panelClose }
        if tabBar ~= nil then
            panel[1] = tabBar
        end
        panel[#panel + 1] = ui.column(body)
        return L.panel(ctx, panel)
    end
    if tabId == "overview" then
        local detail = ctx.state.overviewDetail
        if detail == "wifi" or detail == "bluetooth" then
            local back = function(owner)
                owner.state.overviewDetail = nil
            end
            return sheet(if detail == "wifi"
                then networkPanels.wifiRows(L, ctx, inlineWifiModel(ctx), innerW, back)
                else networkPanels.bluetoothRows(L, ctx, inlineBluetoothModel(ctx), innerW, back))
        end
        return sheet(overviewModules(L, ctx, innerW, props.media))
    end
    if tabId == "media" then
        return sheet(media.rows(L, ctx, props.media, innerW))
    end

    -- Only the slider being dragged shows the lens, not every display's.
    upgradeControlCenterNode(ctx, props[3], 6, (ctx.state.brightnessDrag or {}).id)
    -- audio.content ("Sound") and calendar.content (month title) already start
    -- with their own header row, so omit the duplicate tab heading above them.
    return sheet(if tabId == "audio" or tabId == "calendar" then { props[3] } else { props[1], props[3] })
end

return table.freeze(controlCenter)
