--!strict
-- SPDX-License-Identifier: GPL-2.0-only
-- Copyright (C) 2026 olujicz
--
-- What Control Center may connect to, shown in Settings > Network &
-- Permissions. Dimmerly is optional: without it, Displays sets only what
-- macOS can (built-in and Apple displays). With Local Control on in
-- Dimmerly, external monitors get a brightness slider too, read and set
-- through Dimmerly on this Mac (lib/mullion/dimmerly.luau), once the user
-- has connected Mullion in Displays and allowed it in Dimmerly. Nothing
-- connects before that click, and OmniWM asks then, once, before the widget
-- may connect to 127.0.0.1.
return {
    capabilities = {
        network = { "127.0.0.1" },
        purpose = "Reads and sets external displays' brightness through Dimmerly's Local Control on this Mac.",
    },
}
