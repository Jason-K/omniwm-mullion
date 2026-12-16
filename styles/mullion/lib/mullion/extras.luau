--!strict
-- SPDX-License-Identifier: GPL-2.0-only
-- Copyright (C) 2026 olujicz
--
-- The Extras panel: each optional tool Mullion can use, whether it is ready,
-- and the next step when it isn't, with a button that copies the command to
-- paste in Terminal or opens what is needed. Mullion never runs Homebrew
-- itself. Opened by the Live Activity's helper orb, the "Extras…" row of the
-- Batteries panel and of Control Center (in place), and "shell trigger
-- controls extras".
--
-- What is installed comes from the helper's readings (mullion.airpods,
-- mullion.idevices, mullion.logitech; widgets/helper), so until the helper
-- runs the panel shows only how to approve it. Dimmerly is not read by the
-- helper: it is suggested while macOS can't dim a display. Only Control
-- Center knows whether it is connected (OmniWM keeps each widget's store
-- apart), so only its list can say Ready.

local look = require("../look")
local footer = require("./footer")
local menubar = require("./menubar")
local vars = require("./vars")

local extras = {}

local GUIDE = "https://github.com/olujicz/omniwm-mullion/blob/main/docs/optional-dependencies.md"
local DIMMERLY = "https://github.com/olujicz/Dimmerly/releases/latest"

-- brew trust: Homebrew 7 and later need it once for a formula outside
-- Homebrew's own; earlier versions don't know it and go on to the install.
local function tapped(formula: string): string
    return "brew trust --formula " .. formula .. "; brew install " .. formula
end

export type Row = {
    key: string,
    title: string,
    symbol: string,
    state: "ready" | "missing" | "attention" | "optional" | "checking",
    text: string,
    copy: string?, -- a command for Terminal
    run: string?, -- an OmniWM command
    url: string?,
}

local function airpodsRow(ctx): Row?
    local reading = vars.read(ctx, "mullion.airpods")
    -- Off in the helper's options: nothing to set up.
    if not reading or reading.off then
        return nil
    end
    local row: Row = { key = "pods-control", title = "AirPods noise control", symbol = "airpods", state = "ready",
        text = "Shows while AirPods are the sound output." }
    if reading.error == "not-installed" then
        row.state, row.text, row.copy = "missing", "Needs pods-control.", tapped("raulgg/tap/pods-control")
    elseif reading.error == "bad-output" then
        row.state, row.text = "attention", "pods-control doesn't answer. Update it or reconnect the AirPods."
        row.copy = "brew upgrade raulgg/tap/pods-control"
    end
    return row
end

local function idevicesRow(ctx): Row
    local row: Row = { key = "mullion-helper", title = "iPhone, iPad and Watch", symbol = "iphone", state = "checking",
        text = "Looking for mullion-helper." }
    local reading = vars.read(ctx, "mullion.idevices")
    if not reading then
        return row
    end
    if reading.error == "not-installed" then
        row.state, row.text = "missing", "Batteries, and shortcut hints on Hyper. Needs mullion-helper."
        row.copy = tapped("olujicz/tap/mullion-helper")
    elseif reading.error == "outdated" then
        row.state, row.text = "attention", "mullion-helper is too old or doesn't answer. Update it."
        row.copy = "brew upgrade olujicz/tap/mullion-helper"
    elseif reading.error == "no-library" then
        row.state, row.text = "attention", "mullion-helper can't load libimobiledevice. Install it."
        row.copy = "brew install libimobiledevice"
    elseif reading.untrusted then
        row.state = "attention"
        row.text = "Unlock the iPhone or iPad, reconnect its cable and tap Trust."
    elseif #(reading.devices or {}) > 0 then
        row.state, row.text = "ready", "Their batteries are in Batteries."
    else
        row.state, row.text = "ready", "Connect an iPhone or iPad by USB once and tap Trust."
    end
    return row
end

local function logitechRow(ctx): Row
    local row: Row = { key = "openlogi", title = "Logitech batteries", symbol = "computermouse", state = "checking",
        text = "Looking for OpenLogi." }
    local reading = vars.read(ctx, "mullion.logitech")
    if not reading then
        return row
    end
    if reading.error == "not-installed" then
        row.state, row.text, row.copy = "missing", "Needs OpenLogi.", "brew install --cask openlogi"
    elseif reading.error == "not-running" then
        row.state, row.text, row.copy = "attention", "Open OpenLogi and keep it running.", "open -a OpenLogi"
    elseif #(reading.devices or {}) > 0 then
        row.state, row.text = "ready", "Their batteries are in Batteries."
    else
        row.state, row.text = "ready", "No Logitech device reports its battery now."
    end
    return row
end

-- Only with a display macOS can't dim. displays: Control Center's rows
-- (controlCenter.brightnessDisplays), where `dimmerly` marks one Dimmerly
-- sets; OmniWM's own reading without them.
local function dimmerlyRow(ctx: any, displays: { any }?): Row?
    local brightness = ctx.data.brightness
    local connected: string? = nil
    for _, display in displays or (brightness and brightness.displays) or {} do
        local name = display.name or "this display"
        if display.available ~= true then
            return { key = "dimmerly", title = "External brightness", symbol = "sun.max", state = "optional",
                text = "Dimmerly can dim " .. name
                    .. ". If you haven't yet, connect it in Control Center > Display.", url = DIMMERLY }
        elseif display.dimmerly and not connected then
            connected = name
        end
    end
    if not connected then
        return nil
    end
    return { key = "dimmerly", title = "External brightness", symbol = "sun.max", state = "ready",
        text = "Dimmerly sets the brightness of " .. connected .. "." }
end

-- The rows to show, in a fixed order, the helper first while it needs
-- approval. displays: see dimmerlyRow.
function extras.model(ctx: any, displays: { any }?): { Row }
    local rows: { Row } = {}
    local helper = menubar.helperState(ctx)
    if helper == "on" then
        local airpods = airpodsRow(ctx)
        if airpods then
            rows[#rows + 1] = airpods
        end
        rows[#rows + 1] = idevicesRow(ctx)
        rows[#rows + 1] = logitechRow(ctx)
    elseif helper == "off" then
        rows[#rows + 1] = { key = "helper", title = "Mullion helper", symbol = "puzzlepiece.extension",
            state = "attention", text = "It isn't on the bar. Add it under Styles & Widgets > Bar.",
            run = "open-settings" }
    else
        rows[#rows + 1] = { key = "helper", title = "Mullion helper", symbol = "puzzlepiece.extension",
            state = "attention", run = "open-settings",
            text = (if helper == "stopped" then "It stopped. Approve it again" else "Approve it")
                .. " under Network & Permissions > Programs. Extras show here then." }
    end
    local dimmerly = dimmerlyRow(ctx, displays)
    if dimmerly then
        rows[#rows + 1] = dimmerly
    end
    return rows
end

local STATES: { [string]: { label: string, color: string } } = table.freeze({
    ready = { label = "Ready", color = "success" },
    missing = { label = "Not installed", color = "secondaryForeground" },
    attention = { label = "Needs attention", color = "warning" },
    optional = { label = "Optional", color = "secondaryForeground" },
    checking = { label = "Checking…", color = "secondaryForeground" },
}) :: any

-- How long the button says Copied, in seconds.
local COPIED = 2

local function copy(state, row: Row)
    omniwm.clipboard.copy(row.copy :: string, function(result)
        if not result.ok then
            omniwm.log("mullion: could not copy the command: " .. tostring(result.error))
            return
        end
        state.extrasCopied = row.key
        omniwm.after(COPIED, function()
            if state.extrasCopied == row.key then
                state.extrasCopied = nil
            end
        end)
    end)
end

local COPY_W, OPEN_W = 108, 56

-- The row's button and its width, or nil when there is nothing to press.
local function button(ctx, row: Row): (Element?, number)
    local label, width, onClick, help
    if row.copy then
        label = if ctx.state.extrasCopied == row.key then "Copied" else "Copy Command"
        width, help = COPY_W, "Copy for Terminal"
        onClick = function(next)
            copy(next.state, row)
        end
    elseif row.url then
        local url = row.url
        label, width, help = "Open", OPEN_W, "Open the download page"
        onClick = function()
            omniwm.open(url)
        end
    elseif row.run then
        label, width, onClick, help = "Open", OPEN_W, row.run, "Open OmniWM Settings"
    else
        return nil, 0
    end
    return ui.row(look.pressable({ key = "extras-action-" .. row.key, w = width, h = 24, gap = 0, radius = 12,
        fill = "foreground/0.12", hover = "foreground/0.18", pressFill = "foreground/0.24",
        onClick = onClick, help = help,
        ui.box{ grow = 1, h = 1 },
        look.text{ text = label, size = 12, weight = "medium", maxWidth = width - 12 },
        ui.box{ grow = 1, h = 1 } }, 0.96)), width
end

-- The badge and the gaps beside it.
local BADGE_ROOM = 42

local function rowView(ctx, row: Row, width: number): Element
    local action, actionW = button(ctx, row)
    local room = width - BADGE_ROOM - (if action then actionW + 10 else 0)
    local state = STATES[row.state]
    local view: { [any]: any } = { key = "extras-" .. row.key, w = width, gap = 10,
        look.badge(row.symbol, row.state == "ready"),
        ui.column{ gap = 1, grow = 1, center = false,
            look.text{ text = row.title, size = 13, weight = "medium", maxWidth = room },
            look.text{ text = state.label, size = 11, weight = "medium", color = state.color, maxWidth = room },
            look.text{ text = row.text, size = 11, color = "secondaryForeground", maxWidth = room, lines = 4 } } }
    if action then
        view[#view + 1] = action
    end
    return ui.row(view)
end

-- Adds everything under the title to `props`, `width` wide.
local function addRows(ctx, props: { [any]: any }, width: number, displays: { any }?)
    local rows = extras.model(ctx, displays)
    local copies = false
    for _, row in rows do
        props[#props + 1] = rowView(ctx, row, width)
        copies = copies or row.copy ~= nil
    end
    if copies then
        props[#props + 1] = look.text{ text = "Paste a copied command in Terminal. This list follows within a minute.",
            size = 11, color = "secondaryForeground", maxWidth = width, lines = 2 }
    end
    props[#props + 1] = footer.row(look, "Setup Guide…", function()
        omniwm.open(GUIDE)
    end, width)
end

-- The list without a title, for Control Center's detail, with its displays
-- (see dimmerlyRow).
function extras.content(ctx: Context, width: number, displays: { any }): Element
    local props: { [any]: any } = { w = width, gap = 10, center = false }
    addRows(ctx, props, width, displays)
    return ui.column(props)
end

function extras.panel(ctx: Context)
    local width = look.panelWidth("extras")
    local props: { [any]: any } = { w = look.panelOuter(width), gap = 10, scroll = true,
        look.panelTitle("Extras", width),
        look.divider(ctx, width) }
    addRows(ctx, props, width)
    return look.panel(ctx, props)
end

return table.freeze(extras)
