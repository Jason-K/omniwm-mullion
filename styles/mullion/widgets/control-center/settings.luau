--!strict
-- SPDX-License-Identifier: GPL-2.0-only
-- Copyright (C) 2026 olujicz
--
-- Settings for Control Center, shown in Settings > Styles & Widgets.
-- Dimmerly is optional: without it, Displays sets only what macOS can
-- (built-in and Apple displays). With the option on and Local Control on in
-- Dimmerly, external monitors get a brightness slider too, read and set
-- through Dimmerly on this Mac (lib/mullion/dimmerly.luau), once the user
-- has connected Mullion in Displays and allowed it in Dimmerly. OmniWM asks
-- once before the widget may connect to 127.0.0.1.
return {
    options = {
        dimmerly = {
            type = "boolean",
            title = "Control external displays with Dimmerly",
            default = false,
        },
    },
    capabilities = {
        network = { "127.0.0.1" },
        purpose = "Reads and sets external displays' brightness through Dimmerly's Local Control on this Mac.",
    },
}
