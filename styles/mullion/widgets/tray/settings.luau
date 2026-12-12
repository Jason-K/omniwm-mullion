--!strict
-- SPDX-License-Identifier: GPL-2.0-only
-- Copyright (C) 2026 olujicz
--
-- Settings for the hidden menu bar items button, shown in Settings > Styles & Widgets.
return {
    options = {
        -- On, the tile stays even while the macOS menu bar shows its item;
        -- off, it shows only while the menu bar doesn't (lib/mullion/menubar.luau).
        alwaysShow = {
            type = "boolean",
            title = "Always show on the bar",
            default = false,
        },
        count = {
            type = "boolean",
            title = "Show how many items are hidden",
            default = true,
        },
    },
}
