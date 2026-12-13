-- SPDX-License-Identifier: GPL-2.0-only
-- Copyright (C) 2026 OmniNull — https://github.com/OmniNull/OmniWM
-- Copyright (C) 2026 olujicz
--
-- Modified by olujicz: 2026-12-13.
-- OmniWM's Default Control Center widget as one page without tabs, as on
-- macOS: the Overview, from which Sound, Now Playing, Displays, Wi-Fi and
-- Bluetooth open in place with a Back button (ctx.state.overviewDetail,
-- lib/mullion/control-center.luau). Displays lists every display's
-- brightness. The helper's Control Center tile choice decides whether it
-- shows (lib/mullion/menubar.luau).

-- Redraws on timed updates (the clock, the sampled stats) at most once a
-- minute; the open sheet redraws every second anyway (keepAlive in
-- lib/mullion/control-center.luau), which keeps Now Playing moving. Its stale-reading checks (lib/mullion/vars.luau) read os.time(),
-- which would otherwise redraw it every second. Everything else it shows
-- redraws as soon as it changes.
interval = 60

local look = require("../lib/look")
local audio = require("../lib/audio")
local media = require("../lib/media")
local controlCenter = require("../lib/mullion/control-center")
local sliderDrag = require("../lib/mullion/slider-drag")

local CONTENT = look.panelWidth("control-center")
local INNER = CONTENT - 24
local function card(props)
    props.w = CONTENT
    return look.group(props)
end

-- Each display's slider holds its own drag and released level
-- (lib/mullion/slider-drag.luau), so the thumb stays where it was let go
-- until OmniWM reports the new brightness.
local function brightnessSlider(ctx, display)
    local id = display.id or "main"
    local dragKey = controlCenter.brightnessDragKey(id)
    local level = sliderDrag.level(ctx.state, dragKey, display.value / 100)
    local command = if display.id then "brightness display " .. display.id else "brightness"
    return ui.row{ w = INNER, gap = 8,
        look.glyph{ name = "sun.max", w = 18, h = 18 },
        ui.slider{ key = "display-brightness-" .. id, value = level, w = INNER - 76, h = 16,
            color = "accent", help = display.name,
            onChange = sliderDrag.handler(dragKey, sliderDrag.setPercent(command)) },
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
    local behaviour = { onClick = ui.popout, onPress = controlCenter.reset, help = "Control Center" }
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
    -- Only Sound and Displays draw a body here; the glass sheet draws the
    -- Overview and the other details from its own models.
    local body = if detail and DETAILS[detail] then DETAILS[detail](ctx) else ui.box{ w = 0, h = 0 }
    local props = { w = CONTENT + 28, look.heading("Control Center"), body }
    -- The detail open, if any, for Control Center's sheet (look.controlCenterPanel).
    props.detail = detail
    -- The music widget's model, for Control Center's Now Playing (look.controlCenterPanel).
    props.media = media.model(ctx)
    return look.controlCenterPanel and look.controlCenterPanel(ctx, props) or look.panel(ctx, props)
end
