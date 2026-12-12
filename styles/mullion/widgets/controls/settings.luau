--!strict
-- SPDX-License-Identifier: GPL-2.0-only
-- Copyright (C) 2026 olujicz
--
-- Settings for the bottom System & Connectivity capsule, shown in
-- Settings > Styles & Widgets. Alert and meeting settings live on the
-- center-lane Live Activity widget (widgets/live/settings.luau).
return {
    options = {
        -- On, the tile stays even while the macOS menu bar shows its item;
        -- off, it shows only while the menu bar doesn't (lib/mullion/menubar.luau).
        alwaysShowWifi = {
            type = "boolean",
            title = "Always show Wi-Fi",
            default = false,
        },
        alwaysShowBluetooth = {
            type = "boolean",
            title = "Always show Bluetooth",
            default = false,
        },
        mainLayout = {
            type = "string",
            title = "Main keyboard layout (input source ID; empty: the first one)",
            default = "",
            maxLength = 200,
        },
        batteryPercent = {
            type = "boolean",
            title = "Show battery percentage",
            default = true,
        },
    },
}
