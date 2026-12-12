--!strict
-- SPDX-License-Identifier: GPL-2.0-only
-- Copyright (C) 2026 olujicz
--
-- The Wi-Fi popover's summary line, kept free of requires so its test runs
-- without OmniShell.

-- The connected network's one-line summary, as macOS words it: signal quality,
-- band and security ("Excellent · 5 GHz · WPA3 Personal"). The dBm reading
-- and channel number stay out: they pushed the line to a second row.
local function wifiSummary(data: any): string?
    if type(data) ~= "table" then
        return nil
    end
    local parts = {}
    local rssi = data.rssi
    if type(rssi) == "number" then
        parts[#parts + 1] = if rssi >= -60 then "Excellent"
            elseif rssi >= -70 then "Good"
            elseif rssi >= -80 then "Fair"
            else "Weak"
    end
    for _, value in { data.band, data.security } do
        if type(value) == "string" and value ~= "" then
            parts[#parts + 1] = value
        end
    end
    return if #parts > 0 then table.concat(parts, " · ") else nil
end

return wifiSummary
