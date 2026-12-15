--!strict
-- SPDX-License-Identifier: GPL-2.0-only
-- Copyright (C) 2026 olujicz
--
-- Vertical workspace bar on the left of every display. Look: lib/look.luau.
return {
    theme = "native",
    widgets = {
        workspaces = { occupiedBackground = true, showColumnGroups = false, compact = false },
        -- OmniWM's own notifications widget (Mullion ships none), so its
        -- interval is set here: the bell checks the helper's reading for staleness
        -- with os.time() (lib/mullion/menubar.luau), which would otherwise
        -- redraw it every second. Its relative times change once a minute.
        notifications = { interval = 60 },
        -- The helper's AirPods orb hides while noise control is in the sound
        -- panel, which it judges by the age of the Flex recipe's
        -- mullion.airpodsCommands (lib/mullion/listening.luau, os.time()):
        -- without an interval the orb would redraw every second while
        -- AirPods are the output. Mode changes still redraw it at once.
        helper = { interval = 60 },
        -- The alerts' and meetings' settings are declared in
        -- widgets/live/settings.luau and edited in Settings, like those of
        -- power, tray and the column map.
    },
    -- Every entry is its own widget: remove, add or reorder them in Settings >
    -- Styles & Widgets > Bar, or right-click one on the bar. Also there to
    -- add: Mullion's weather and column map (columns), and
    -- OmniWM's own widgets (Calendar, World Clock, Active Window…), all on
    -- the same glass tile (lib/look.luau). Tiles that repeat a menu bar item
    -- (OmniWM, tray, Wi-Fi, Bluetooth, Control Center, notifications, power)
    -- show as the helper's choice for each says; see "helper" below.
    leading = {
        -- OmniWM menu, with the layout mark while Show Layout is on.
        "omniwm",
        "workspaces",
        "scratchpads",
    },
    center = {
        -- Vertical Live Activity zone (hidden at rest, iPhone Duo Dynamic
        -- Island model): active mic/camera, meeting countdown, Now Playing,
        -- window mode, and system alerts without shifting the top or bottom
        -- capsules.
        "mic",
        "live",
    },
    trailing = {
        -- Hidden widgets that draw nothing: their panels open from
        -- "shell toggle <name>" (keyboard shortcuts), and System Stats from
        -- Live Activity alerts. The System capsule (controls) draws Wi-Fi,
        -- Bluetooth, batteries and volume itself, next to the tile clicked;
        -- Live Activity draws Now Playing. Listed first so their anchor
        -- spacing sits above the pill, not under it.
        "system-stats",
        -- Batteries panel (Mac and Bluetooth devices).
        "batteries",
        -- Hidden menu bar items, while OmniWM's Hidden Bar is on.
        "tray",
        "wifi",
        "bluetooth",
        "control-center",
        "notifications",
        "media",
        "volume",
        -- Mullion's helper, one approval. It reads what the macOS menu bar
        -- shows, so tiles that repeat it show only while it doesn't (its
        -- options set each to auto, always or never), draws the AirPods noise
        -- control orb (pods-control) on the bar while AirPods play, and reads
        -- iPhone, iPad, Apple Watch (libimobiledevice) and Logitech (OpenLogi)
        -- batteries. Otherwise it draws nothing.
        "helper",
        -- Unified System & Connectivity capsule (Wi-Fi, Bluetooth, keyboard
        -- layout, batteries, volume).
        "controls",
        -- Hours over minutes and the date; click for the calendar.
        "clock",
        -- Lock, sleep, log out, restart, shut down.
        "power",
    },
    -- On a crowded bar the last ones give way first.
    priority = {
        "workspaces",
        "controls",
        "clock",
        "mic",
        "live",
        "scratchpads",
        "helper",
        "omniwm",
        "notifications",
        "power",
        "control-center",
        "wifi",
        "bluetooth",
        "weather",
        "tray",
        "columns",
    },
    workspaceBar = {
        position = "left",
        fullWidth = true,
        height = 48,
        reserveLayoutSpace = true,
        -- Transparent bar: the Liquid Glass capsules (lib/mullion/glass.luau)
        -- float directly over the wallpaper with no frosted strip behind them.
        transparentBackground = true,
        -- No bar outline (barBorder): its square corners clashed with the
        -- rounded panels.
        showItemBackgrounds = true,
        -- Off: it put an accent glow behind the focused app icon. The look
        -- (lib/look.luau) colours the active workspace itself.
        showAccentHighlights = false,
        showLabels = true,
        xOffset = 0,
        yOffset = 0,
        systemStatsButton = true,
        inactiveIconOpacity = 1,
    },
}
