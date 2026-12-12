-- SPDX-License-Identifier: GPL-2.0-only
-- Copyright (C) 2026 olujicz
--
-- Tests for styles/mullion/lib/mullion/wifi-summary.luau.
-- Run: luau tests/wifi-summary.test.luau

local wifiSummary = require("../styles/mullion/lib/mullion/wifi-summary")

local failures = 0
local function check(name: string, got, want)
    if got ~= want then
        failures += 1
        print(string.format("FAIL %s: got %s, want %s", name, tostring(got), tostring(want)))
    end
end

-- Quality, band and security; no dBm reading or channel number.
check("full", wifiSummary({ rssi = -52, band = "5 GHz", channel = 100, security = "WPA3 Personal" }),
    "Excellent · 5 GHz · WPA3 Personal")
check("good", wifiSummary({ rssi = -65, band = "2.4 GHz" }), "Good · 2.4 GHz")
check("fair", wifiSummary({ rssi = -75 }), "Fair")
check("weak", wifiSummary({ rssi = -90, security = "" }), "Weak")
check("no signal", wifiSummary({ security = "WPA2 Personal" }), "WPA2 Personal")
check("empty", wifiSummary({}), nil)
check("no data", wifiSummary(nil), nil)

if failures > 0 then
    error(string.format("%d wifi-summary check(s) failed", failures))
end
print("wifi-summary: ok")
