-- SPDX-License-Identifier: GPL-2.0-only
-- Copyright (C) 2026 OmniNull — https://github.com/OmniNull/OmniWM
-- Copyright (C) 2026 olujicz
--
-- Modified by olujicz: 2026-12-13.
-- OmniWM's Default Control Center widget as one page without tabs, as on
-- macOS: the Overview, from which Sound, Now Playing, Displays, Wi-Fi and
-- Bluetooth open in place with a Back button (ctx.state.overviewDetail,
-- lib/mullion/control-center.luau). Displays lists every display's
-- brightness. Its own option (settings.luau): whether the tile stays on the
-- bar while the macOS menu bar shows it (lib/mullion/menubar.luau).

local look = require("../lib/look")
local audio = require("../lib/audio")
local media = require("../lib/media")
local wifi = require("../lib/wifi")
local bluetooth = require("../lib/bluetooth")
local battery = require("../lib/battery")
local controlCenter = require("../lib/mullion/control-center")

local CONTENT = look.panelWidth("control-center")
local INNER = CONTENT - 24
local function card(props)
    props.w = CONTENT
    return look.group(props)
end

local function brightnessSlider(ctx, display)
    local id = display.id or "main"
    local drag = ctx.state.brightnessDrag
    local level = if drag and drag.id == id then drag.level else display.value / 100
    local command = if display.id then "brightness display " .. display.id else "brightness"
    return ui.row{ w = INNER, gap = 8,
        look.glyph{ name = "sun.max", w = 18, h = 18 },
        ui.slider{ key = "display-brightness-" .. id, value = level, w = INNER - 76, h = 16,
            color = "accent", help = display.name, onChange = function(owner, event)
                local value = event.value and math.clamp(event.value, 0, 1)
                if event.phase == "ended" or event.phase == "cancelled" then
                    owner.state.brightnessDrag = nil
                    if event.phase == "ended" and value then
                        omniwm.run(string.format("%s set %d", command, math.round(value * 100)))
                    end
                elseif value then
                    owner.state.brightnessDrag = { id = id, level = value }
                end
            end },
        look.text{ text = ctx.format.percent(level), size = 12, w = 42, reserve = ctx.format.percent(1) } }
end

local function brightnessCard(ctx, unavailable: string)
    local brightness = ctx.data.brightness
    local displays = brightness and brightness.displays or {}
    if brightness and brightness.available and not brightness.mainDisplayId then
        displays = table.clone(displays)
        table.insert(displays, 1, { name = "Main Display", value = brightness.value, available = true })
    end
    local rows = { w = INNER, gap = 8, center = false }
    for _, display in displays do
        local control = if display.available then brightnessSlider(ctx, display) else
            look.text{ text = unavailable, size = 13, color = "secondaryForeground" }
        rows[#rows + 1] = ui.column{ w = INNER, gap = 4, center = false,
            look.text{ text = display.name, size = 13, maxWidth = INNER }, control }
    end
    if #displays == 0 then
        rows[#rows + 1] = look.text{ text = unavailable, size = 13, color = "secondaryForeground" }
    elseif #displays > 5 then
        rows.h = 240
        rows.scroll = true
    end
    return card{ look.heading("Brightness"), ui.column(rows) }
end

local function displays(ctx)
    local unavailable = "Unavailable"
    local nightShift = ctx.data.nightShift
    local available = nightShift and nightShift.available
    local enabled = available and nightShift.enabled
    local nightShiftStatus = if not available then unavailable elseif enabled then "On" else "Off"
    return ui.column{ w = CONTENT, gap = 8, center = false,
        brightnessCard(ctx, unavailable),
        card{ hover = if available then look.hover else nil,
            onClick = if not available then nil elseif enabled then "night-shift off" else "night-shift on",
            ui.row{ w = INNER, gap = 8,
                look.glyph{ name = "sun.horizon", w = 22, h = 16,
                    color = if enabled then "accent" else "secondaryForeground" },
                look.text{ text = "Night Shift", size = 13, grow = 1 },
                look.text{ text = nightShiftStatus, size = 13, color = "secondaryForeground" } } },
        card{ hover = look.hover, onClick = "brightness settings",
            ui.row{ w = INNER, gap = 8,
                look.glyph{ name = "display", w = 22, h = 16 },
                look.text{ text = "Displays Settings…", size = 13, grow = 1 },
                look.glyph{ name = "chevron.right", w = 10, h = 10, color = "secondaryForeground" } } } }
end

local function connection(name: string, text: string, glyph, command: string)
    local width = (CONTENT - 12) / 2
    return look.group{ w = width, gap = 6, hover = look.hover, onClick = command,
        ui.row{ gap = 6,
            glyph,
            look.text{ text = name, size = 13, weight = "semibold" } },
        look.text{ text = text, size = 11, color = "secondaryForeground", maxWidth = width - 24 } }
end

local function overview(ctx)
    local network = wifi.model(ctx)
    local radio = bluetooth.state(ctx)
    local wired = network ~= nil and network.wired
    local wireless = if not network then "Unavailable"
        elseif wired then "Connected"
        else network.power and network.ssid or network.connectionStatus
    local devices = if not radio then "Unavailable"
        elseif not radio.granted then "Allow Access"
        elseif not radio.power then "Off"
        elseif radio.connected > 0 then tostring(radio.connected) .. " · " .. "Connected"
        else "On"
    local rows = { w = CONTENT, gap = 12, center = false,
        ui.row{ gap = 12,
            connection(if wired then "Ethernet" else "Wi-Fi", wireless,
                look.glyph{ name = if wired then "network" elseif network and network.power then "wifi" else "wifi.slash",
                    w = 16, h = 16,
                    color = if wired or network and network.connected then "accent" else "secondaryForeground" },
                wifi.settings),
            connection("Bluetooth", devices,
                bluetooth.rune(16, if radio and radio.power then "accent" else "secondaryForeground"),
                if radio and not radio.granted then "bluetooth authorize" else "bluetooth settings") },
        audio.level(ctx, CONTENT),
        media.content(ctx, true, CONTENT) }
    local dark = ctx.data.appearance == "dark"
    rows[#rows + 1] = ui.row{ w = CONTENT, gap = 6,
        look.group{ w = CONTENT - 42, hover = look.hover, onClick = "appearance toggle",
            ui.row{ w = INNER - 42, gap = 8,
                look.glyph{ name = if dark then "moon.fill" else "sun.max.fill", w = 22, h = 16,
                    color = if dark then "accent" else "secondaryForeground" },
                look.text{ text = "Dark Mode", size = 13, grow = 1 },
                look.text{ text = if dark then "On" else "Off", size = 13,
                    color = "secondaryForeground" } } },
        look.button("chevron.right", "appearance settings",
            { w = 36, h = 36, help = "Appearance Settings…" }) }
    local charge = battery.model(ctx)
    if charge then
        rows[#rows + 1] = card{ hover = look.hover, onClick = charge.settings,
            ui.row{ w = INNER, gap = 8,
                look.glyph{ name = charge.symbol, w = 22, h = 16 },
                look.text{ text = "Battery", size = 13, grow = 1 },
                look.text{ text = charge.percent, size = 13 },
                look.glyph{ name = "chevron.right", w = 10, h = 10, color = "secondaryForeground" } },
            look.text{ text = charge.status, size = 11, color = "secondaryForeground" } }
    end
    return ui.column(rows)
end

-- The body under the heading: Overview, or the detail opened from it.
-- Wi-Fi, Bluetooth and Now Playing are drawn by the glass sheet itself
-- (lib/mullion/control-center.luau) from its own models.
local DETAILS = {
    sound = function(ctx)
        return audio.content(ctx, CONTENT)
    end,
    displays = displays,
}

function render(ctx: Context)
    local state = { symbol = "switch.2" }
    local behaviour = { onClick = ui.popout, help = "Control Center" }
    local button = look.controlCenterBar and look.controlCenterBar(ctx, state)
    if not button then
        local props = table.clone(behaviour)
        props[1] = look.barGlyph(ctx, { name = state.symbol, size = 14 * look.scale(ctx) })
        button = look.bar(ctx, props)
    end
    for key, value in behaviour do
        button[key] = value
    end
    return button
end

function popout(ctx: Context)
    local detail = controlCenter.detail(ctx.state)
    local body = if detail and DETAILS[detail] then DETAILS[detail](ctx) else overview(ctx)
    local props = { w = CONTENT + 28, look.heading("Control Center"), body }
    -- The detail open, if any, for Control Center's sheet (look.controlCenterPanel).
    props.detail = detail
    -- The music widget's model, for Control Center's Now Playing (look.controlCenterPanel).
    props.media = media.model(ctx)
    return look.controlCenterPanel and look.controlCenterPanel(ctx, props) or look.panel(ctx, props)
end
