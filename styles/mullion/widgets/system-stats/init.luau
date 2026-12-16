-- SPDX-License-Identifier: GPL-2.0-only
-- Copyright (C) 2026 OmniNull — https://github.com/OmniNull/OmniWM
-- Copyright (C) 2026 olujicz
--
-- Modified by olujicz: 2026-12-11 to 2026-12-16.
-- OmniWM's Default system stats widget, with its model moved to
-- lib/mullion/stats-model.luau, which Control Center's System Stats detail
-- reads too, and its own option (settings.luau): whether its button shows on
-- the bar (lib/look.luau, systemStatsButton).

spanIslands = true
interval = 1

local look = require("../lib/look")
local statsModel = require("../lib/mullion/stats-model")

local TRACK = "foreground/0.08"
local GRAPH = 40

local function secondaryHasContent(bar: Bar): boolean
    if #bar.scratchpads > 0 then
        return true
    end
    for _, workspace in ipairs(bar.workspaces) do
        if not workspace.focused then
            return true
        end
    end
    return false
end

function render(ctx: Context)
    local bar = ctx.data.bar
    local style = bar.style
    if not style.statsButton or (bar.island ~= "all" and (bar.island == "secondary") ~= secondaryHasContent(bar)) then
        return ui.row{}
    end
    local behaviour = { onClick = ui.popout, help = "Show system stats" }
    local glyph = { name = "gauge.with.needle", size = look.px(ctx, "symbol") }
    local frame = look.systemStatsButton and look.systemStatsButton(ctx, glyph)
    local button
    if frame then
        frame[1] = look.glyph(glyph)
        button = ui.stack(frame)
    else
        local props = table.clone(behaviour)
        props[1] = look.barGlyph(ctx, glyph)
        button = look.bar(ctx, props)
    end
    for key, value in behaviour do
        button[key] = value
    end
    return button
end

local function line(symbol: string, label: string, value: string, inner: number)
    return ui.row{ w = inner, gap = 8,
        look.glyph{ name = symbol, w = 16, h = 16, color = "secondaryForeground" },
        look.text{ text = label, size = 13, grow = 1 },
        look.text{ text = value, size = 13, weight = "medium" } }
end

local function header(m, width: number)
    if not m.host then
        return look.heading("System", width)
    end
    return ui.row{ w = width, gap = 10,
        look.glyph{ name = "desktopcomputer", w = 24, h = 24 },
        ui.column{ gap = 3, center = false, grow = 1,
            look.text{ text = m.host.name, size = 14, weight = "semibold", maxWidth = width - 110 },
            look.text{ text = m.host.chip, size = 12, color = "secondaryForeground", maxWidth = width - 110 } },
        look.text{ text = m.host.uptime, size = 11, color = "secondaryForeground" } }
end

local function meter(metric, inner: number)
    local title = { w = inner, gap = 8,
        look.glyph{ name = metric.symbol, w = 16, h = 16, color = "secondaryForeground" },
        look.text{ text = metric.title, size = 13, grow = 1 } }
    if metric.temperatureText then
        title[#title + 1] = look.text{ text = metric.temperatureText, size = 12,
            color = metric.hot and "error" or "secondaryForeground" }
    end
    title[#title + 1] = look.text{ text = metric.percent, size = 13, weight = "medium" }
    return ui.column{ w = inner, gap = 6, center = false,
        ui.row(title),
        ui.progress{ value = metric.value or 0, w = inner, h = 4, radius = 2, fill = TRACK,
            color = if metric.warn or metric.hot then "warning" else "accent" },
        look.text{ text = metric.detail, size = 11, color = "secondaryForeground", maxWidth = inner, lines = 2 } }
end

local function metrics(m, width: number, inner: number)
    local group = { w = width, gap = 14 }
    for _, metric in m.metrics do
        group[#group + 1] = meter(metric, inner)
    end
    return look.group(group)
end

local function network(m, width: number, inner: number)
    local graph = { w = inner, h = GRAPH }
    if m.network.graph then
        local down, up = m.network.graph(inner, GRAPH)
        graph[#graph + 1] = ui.path{ d = up, w = inner, h = GRAPH, border = "secondaryForeground", borderWidth = 1.5 }
        graph[#graph + 1] = ui.path{ d = down, w = inner, h = GRAPH, border = "accent", borderWidth = 1.5 }
    else
        graph[#graph + 1] = look.text{ text = "Collecting data…", size = 11, color = "secondaryForeground" }
    end
    return look.group{ w = width, gap = 8,
        ui.row{ w = inner, gap = 8,
            look.glyph{ name = "network", w = 16, h = 16, color = "secondaryForeground" },
            look.text{ text = "Network", size = 13, weight = "semibold", grow = 1 } },
        ui.stack(graph),
        line("arrow.down", "Download", m.network.down, inner),
        line("arrow.up", "Upload", m.network.up, inner),
        line("arrow.up.arrow.down", "Total", m.network.total, inner) }
end

local function battery(m, width: number, inner: number)
    local level = m.battery
    return look.group{ w = width, gap = 6,
        ui.row{ w = inner, gap = 8,
            look.glyph{ name = level.symbol, w = 16, h = 16,
                color = "secondaryForeground" },
            look.text{ text = "Battery", size = 13, grow = 1 },
            look.text{ text = level.percent, size = 13, weight = "medium" } },
        ui.progress{ value = level.level, w = inner, h = 4, radius = 2, fill = TRACK,
            color = if level.low then "warning" else "accent" },
        look.text{ text = level.status, size = 11, color = "secondaryForeground", maxWidth = inner } }
end

local function details(m, width: number, inner: number)
    if not m.host then
        return look.group{ w = width,
            look.text{ text = "Loading…", size = 13, color = "secondaryForeground" } }
    end
    local group = { w = width, gap = 4,
        look.text{ text = m.host.model, size = 13, maxWidth = inner },
        look.text{ text = m.host.os, size = 12, color = "secondaryForeground", maxWidth = inner } }
    for _, display in m.displays do
        group[#group + 1] = look.text{ text = display, size = 11, color = "secondaryForeground", maxWidth = inner }
    end
    return look.group(group)
end

local SECTIONS = {
    { "header", header },
    { "metrics", metrics },
    { "network", network },
    { "battery", battery },
    { "details", details },
}

function popout(ctx: Context)
    local m = statsModel.read(look, ctx)
    local width = look.systemStatsWidth and look.systemStatsWidth(ctx, m) or look.panelWidth("system-stats")
    local inner = width - 24
    local props = { w = width + 32, pad = 16, gap = 12, scroll = true }
    for _, section in SECTIONS do
        local kind, default = section[1], section[2]
        if kind ~= "battery" or m.battery then
            local custom = if look.systemStatsSection then look.systemStatsSection(ctx, kind, m, width) else nil
            if custom == nil then
                props[#props + 1] = default(m, width, inner)
            elseif custom then
                props[#props + 1] = custom
            end
        end
    end
    return if look.systemStatsPanel then look.systemStatsPanel(ctx, props, m) else look.panel(ctx, props)
end
