--!strict
-- SPDX-License-Identifier: GPL-2.0-only
-- Copyright (C) 2026 OmniNull — https://github.com/OmniNull/OmniWM
-- Copyright (C) 2026 olujicz
--
-- Modified by olujicz: 2026-12-07 to 2026-12-12. OmniWM's Default
-- widgets/omniwm/settings.luau with two local changes: the icon colour
-- defaults to empty (the bar's monochrome tint, look.controlTint) in place
-- of "#B66545FF", and alwaysShow keeps the button on the bar.

return {
    options = {
        -- On, the tile stays even while the macOS menu bar shows its item;
        -- off, it shows only while the menu bar doesn't (lib/mullion/menubar.luau).
        alwaysShow = {
            type = "boolean",
            title = "Always show on the bar",
            default = false,
        },
        iconColor = {
            type = "string",
            title = "Icon color",
            default = "",
            maxLength = 9,
        },
    },
}
