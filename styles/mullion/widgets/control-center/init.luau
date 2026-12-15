-- SPDX-License-Identifier: GPL-2.0-only
-- Copyright (C) 2026 OmniNull — https://github.com/OmniNull/OmniWM
-- Copyright (C) 2026 olujicz
--
-- Modified by olujicz: 2026-12-15.
-- OmniWM's Default Control Center widget as one page without tabs, as on
-- macOS: the Overview, from which Sound, Now Playing, Displays, Wi-Fi and
-- Bluetooth open in place with a Back button (ctx.state.overviewDetail,
-- lib/mullion/control-center.luau). Displays lists every display's
-- brightness: OmniWM's own, and with the "dimmerly" option (settings.luau)
-- external monitors through Dimmerly's Local Control, which the user
-- connects there (lib/mullion/dimmerly.luau). The helper's Control Center
-- tile choice decides whether it shows (lib/mullion/menubar.luau).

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
-- until OmniWM (or Dimmerly) reports the new brightness.
local function brightnessSlider(ctx, display)
    local id = display.id
    local dragKey = controlCenter.brightnessDragKey(id)
    local level = sliderDrag.level(ctx.state, dragKey, display.value / 100)
    local state = ctx.state
    local function apply(value: number)
        controlCenter.setBrightness(state, display, value * 100)
    end
    return ui.row{ w = INNER, gap = 8,
        look.glyph{ name = "sun.max", w = 18, h = 18 },
        ui.slider{ key = "display-brightness-" .. id, value = level, w = INNER - 76, h = 16,
            color = "accent", help = display.name,
            onChange = sliderDrag.handler(dragKey, apply) },
        look.text{ text = ctx.format.percent(level), size = 12, w = 42, reserve = ctx.format.percent(1) } }
end

local function brightnessCard(ctx, unavailable: string)
    -- OmniWM's displays, plus those Dimmerly sets when its option is on.
    local displays = controlCenter.brightnessDisplays(ctx)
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

-- Adds a card about connecting Dimmerly to `cards`: what is going on, and a
-- click that asks Dimmerly for approval when that is what is missing. While
-- OmniWM doesn't let Control Center connect to 127.0.0.1, one more card
-- opens its Settings. Nothing once Dimmerly's displays are there.
local function addDimmerly(ctx, cards)
    local status = controlCenter.dimmerlyStatus(ctx)
    if not status then
        return
    end
    local connect = if status.connect then controlCenter.connectDimmerly else nil
    local textW = INNER - 48
    cards[#cards + 1] = card{ key = "dimmerly-status", hover = if connect then look.hover else nil, onClick = connect,
        ui.row{ w = INNER, gap = 8,
            look.glyph{ name = "sun.max", w = 22, h = 16, color = "secondaryForeground" },
            ui.column{ grow = 1, gap = 2, center = false,
                look.text{ text = status.title, size = 13, maxWidth = textW },
                look.text{ text = status.text, size = 11, lines = 3, color = "secondaryForeground", maxWidth = textW } },
            if connect then look.glyph{ name = "chevron.right", w = 10, h = 10, color = "secondaryForeground" }
                else ui.box{ w = 10, h = 10 } } }
    if status.permission then
        cards[#cards + 1] = card{ key = "dimmerly-permission", hover = look.hover, onClick = "open-settings",
            ui.row{ w = INNER, gap = 8,
                look.glyph{ name = "gearshape", w = 22, h = 16 },
                look.text{ text = "OmniWM Settings…", size = 13, grow = 1 },
                look.glyph{ name = "chevron.right", w = 10, h = 10, color = "secondaryForeground" } } }
    end
end

local function displays(ctx)
    local unavailable = "Unavailable"
    local nightShift = ctx.data.nightShift
    local available = nightShift and nightShift.available
    local enabled = available and nightShift.enabled
    local nightShiftStatus = if not available then unavailable elseif enabled then "On" else "Off"
    local cards = { w = CONTENT, gap = 8, center = false, brightnessCard(ctx, unavailable) }
    addDimmerly(ctx, cards)
    cards[#cards + 1] = card{ hover = if available then look.hover else nil,
        onClick = if not available then nil elseif enabled then "night-shift off" else "night-shift on",
        ui.row{ w = INNER, gap = 8,
            look.glyph{ name = "sun.horizon", w = 22, h = 16,
                color = if enabled then "accent" else "secondaryForeground" },
            look.text{ text = "Night Shift", size = 13, grow = 1 },
            look.text{ text = nightShiftStatus, size = 13, color = "secondaryForeground" } } }
    cards[#cards + 1] = card{ hover = look.hover, onClick = "brightness settings",
        ui.row{ w = INNER, gap = 8,
            look.glyph{ name = "display", w = 22, h = 16 },
            look.text{ text = "Displays Settings…", size = 13, grow = 1 },
            look.glyph{ name = "chevron.right", w = 10, h = 10, color = "secondaryForeground" } } }
    return ui.column(cards)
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
    local button = look.controlCenterBar(ctx, state)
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
    return look.controlCenterPanel(ctx, props)
end
