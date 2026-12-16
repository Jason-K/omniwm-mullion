--!strict
-- SPDX-License-Identifier: GPL-2.0-only
-- Copyright (C) 2026 olujicz
--
-- Native macOS 27 Bluetooth and Wi-Fi popovers.

local glass = require("./glass")
local footer = require("./footer")
local power = require("./power")
local wifiSummary = require("./pills").wifiSummary

local panels = {}

-- Room a device's battery reading and pill take from its name.
local BATTERY_ROOM = 72
local function batteryPill(ctx, level: number, low: boolean)
    local fillW = math.max(2, math.round(20 * math.clamp(level, 0, 100) / 100))
    local fill = if level <= power.CRITICAL then "error" elseif low then "warning" else "foreground/0.55"
    return ui.row{ gap = 1.5,
        ui.stack{ w = 20, h = 10, radius = 3, fill = glass.emptyTrack(ctx),
            ui.box{ align = "leading", w = fillW, h = 10, radius = 3, fill = fill } },
        ui.box{ w = 1.5, h = 4, radius = 0.75, fill = "foreground/0.35" } }
end

-- Permission prompts sit in their own separated section above the settings
-- footer (matching audio.luau and batteries-panel.luau), while plain settings
-- links become footer rows that look.panel sets apart with a hairline.
local function addActions(L: any, ctx: Context, rows: { [any]: any }, list: { any }, width: number)
    local hasPrompt = false
    for _, action in list do
        if action.prompt then
            if not hasPrompt then
                rows[#rows + 1] = glass.divider(ctx, width)
                hasPrompt = true
            end
            rows[#rows + 1] = L.promptRow(action.text, action.command, width, action.symbol)
        end
    end
    for _, action in list do
        if not action.prompt then
            rows[#rows + 1] = footer.row(L, action.text, action.command, width, action.wrap)
        end
    end
end

-- A detail view's title in Control Center, after a Back button running
-- `backAction` (also Control Center's Sound, Displays and Now Playing). The
-- whole row goes back, title included, not just the 22 pt button.
local function backHeader(L: any, key: string, backAction: (any) -> (), title: string, width: number,
    status: string?)
    return ui.row{ w = width, h = 22, gap = 6, onClick = backAction :: any, help = "Back",
        L.button("chevron.left", backAction, L.smallButton{ key = key, w = 22, h = 22, radius = 11, size = 11,
            help = "Back" }),
        L.panelTitle(title, width - 28, status) }
end

-- Native macOS 27 Bluetooth rows (shared by the standalone Bluetooth popover
-- and Control Center's inline Bluetooth detail view).
function panels.bluetoothRows(L: any, ctx: Context, m: any, width: number, backAction: ((any) -> ())?)
    local title = if backAction
        then backHeader(L, "cc-bt-back", backAction, "Bluetooth", width, m and m.status or nil)
        else L.panelTitle("Bluetooth", width, m and m.status or nil)
    if not m then
        return { w = glass.panelOuter(width), gap = 10,
            title,
            glass.divider(ctx, width),
            L.text{ text = "Unavailable", size = 13, color = "secondaryForeground" },
            footer.row(L, "Bluetooth Settings…", "bluetooth settings", width) }
    end
    local rows: { [any]: any } = { w = glass.panelOuter(width), gap = 10, title }
    local hasPrompt = false
    for _, action in m.actions do
        if action.prompt then
            hasPrompt = true
            break
        end
    end
    if m.power and #m.devices > 0 then
        rows[#rows + 1] = glass.divider(ctx, width)
        local list = { w = width, gap = 2, center = false }
        for _, entry in m.devices do
            list[#list + 1] = L.listRow(ctx, { w = width, badge = L.badge(if entry.kind ~= nil then power.deviceSymbol(entry.name, entry.kind) else entry.symbol,
                    entry.connected),
                title = entry.name, selected = entry.connected,
                trailing = if entry.battery then {
                    ui.row{ gap = 5,
                        L.text{ text = entry.batteryText, size = 12, color = "secondaryForeground" },
                        batteryPill(ctx, entry.battery, entry.lowBattery == true) } } else nil,
                reserve = if entry.battery then BATTERY_ROOM else nil })
        end
        rows[#rows + 1] = ui.column(list)
    elseif m.power and not hasPrompt then
        rows[#rows + 1] = glass.divider(ctx, width)
        rows[#rows + 1] = L.text{ text = "No Devices", size = 13, color = "secondaryForeground" }
    end
    addActions(L, ctx, rows, m.actions, width)
    return rows
end

-- Native macOS 27 Bluetooth popover: single smoky Liquid Glass sheet with
-- hairline dividers, 26×26 blue/neutral circular device badges, clean
-- single-line device names, pill battery indicator, and Settings footer.
function panels.bluetoothPanel(L: any, ctx, m, width: number)
    return L.panel(ctx, panels.bluetoothRows(L, ctx, m, width))
end

-- Native macOS 27 Wi-Fi rows (shared by the standalone Wi-Fi popover and
-- Control Center's inline Wi-Fi detail view).
function panels.wifiRows(L: any, ctx: Context, m: any, width: number, backAction: ((any) -> ())?)
    local function headerRow(label: string, status: string?)
        if not backAction then
            return L.panelTitle(label, width, status)
        end
        local header = backHeader(L, "cc-wifi-back", backAction, label, width, status)
        backAction = nil
        return header
    end
    if not m or (not m.wired and not m.available) then
        return { w = glass.panelOuter(width), gap = 10,
            headerRow("Wi-Fi"),
            glass.divider(ctx, width),
            L.text{ text = "Unavailable", size = 13, color = "secondaryForeground" },
            footer.row(L, "Wi-Fi Settings…", "wifi settings", width) }
    end
    local rows: { [any]: any } = { w = glass.panelOuter(width), gap = 10 }
    if m.wired then
        rows[#rows + 1] = headerRow("Network")
        rows[#rows + 1] = glass.divider(ctx, width)
        rows[#rows + 1] = L.listRow(ctx, { w = width, badge = L.badge("network", true),
            title = "Ethernet", selected = true, subtitle = "Connected" })
        if m.available then
            rows[#rows + 1] = glass.divider(ctx, width)
        end
    end
    if m.available then
        rows[#rows + 1] = headerRow("Wi-Fi", m.status)
        if m.power then
            rows[#rows + 1] = glass.divider(ctx, width)
            if m.connected then
                local summary = wifiSummary(ctx.data.wifi)
                if not summary then
                    local summaryParts = {}
                    for _, entry in m.details do
                        summaryParts[#summaryParts + 1] = entry.value
                    end
                    summary = if #summaryParts > 0 then table.concat(summaryParts, " · ") else nil
                end
                rows[#rows + 1] = L.listRow(ctx, { w = width,
                    badge = glass.badge(true, glass.wifiFan(m.level, 15, "accentForeground", "accentForeground/0.32")),
                    title = m.name, selected = true,
                    subtitle = summary,
                    subtitleLines = 2 })
            else
                rows[#rows + 1] = L.text{ text = "Not Connected", size = 13, color = "secondaryForeground" }
            end
        end
    end
    addActions(L, ctx, rows, m.actions, width)
    return rows
end

-- Native macOS 27 Wi-Fi popover: single smoky Liquid Glass sheet with hairline
-- dividers, 26×26 solid blue circle + white Wi-Fi signal fan, compact network
-- details, and Settings footer.
function panels.wifiPanel(L: any, ctx, m, width: number)
    return L.panel(ctx, panels.wifiRows(L, ctx, m, width))
end

panels.backHeader = backHeader

return table.freeze(panels)
