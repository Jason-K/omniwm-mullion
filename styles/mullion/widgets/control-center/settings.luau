--!strict
-- SPDX-License-Identifier: GPL-2.0-only
-- Copyright (C) 2026 OmniNull — https://github.com/OmniNull/OmniWM
-- Copyright (C) 2026 olujicz
--
-- Modified by olujicz: 2026-12-12.
-- OmniWM's Control Center options, plus one: alwaysShow keeps the tile on the bar
-- even while the macOS menu bar shows its item; off, it shows only while
-- the menu bar doesn't (lib/mullion/menubar.luau).
-- The Displays tab is part of System here, so it is not an initial tab.

return {
    options = {
        alwaysShow = {
            type = "boolean",
            title = "Always show on the bar",
            default = false,
        },
        tab = {
            type = "choice",
            title = "Initial tab",
            default = "overview",
            choices = { "overview", "audio", "media", "calendar", "weather", "system" },
        },
    },
}
