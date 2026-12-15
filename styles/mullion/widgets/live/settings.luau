--!strict
-- SPDX-License-Identifier: GPL-2.0-only
-- Copyright (C) 2026 olujicz
--
-- Settings for the center-lane Live Activity capsule, shown in
-- Settings > Styles & Widgets.
return {
    options = {
        -- CPU from 70 %, CPU temperature from 95 °C, disk from 90 % full,
        -- and memory pressure (widgets/live/init.luau, ALERTS).
        systemAlerts = {
            type = "boolean",
            title = "Alert on high CPU, temperature, disk or memory pressure",
            default = true,
        },
        meetingMinutes = {
            type = "number",
            title = "Countdown tile, minutes before (0: off)",
            default = 15,
            min = 0,
            max = 60,
            step = 1,
        },
        meetingCard = {
            type = "boolean",
            title = "Meeting card a minute before calls (needs Mullion helper)",
            default = true,
        },
        helperPrompt = {
            type = "boolean",
            title = "Remind me to approve Mullion helper",
            default = true,
        },
        wifiAlert = {
            type = "boolean",
            title = "Alert when Wi-Fi is off or not connected",
            default = true,
        },
        keepAwake = {
            type = "boolean",
            title = "Show when Keep Awake is on",
            default = true,
        },
        secureInput = {
            type = "boolean",
            title = "Show when Secure Input pauses shortcuts",
            default = true,
        },
    },
}
