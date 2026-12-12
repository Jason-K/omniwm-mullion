--!strict
-- SPDX-License-Identifier: GPL-2.0-only
-- Copyright (C) 2026 olujicz
--
-- The Wi-Fi signal's levels and the Wi-Fi popover's summary line, kept free
-- of requires so their tests run without OmniShell.

local wifi = {}

-- OmniWM's Wi-Fi bars: 3 from -60 dBm, 2 from -70, 1 from -80, else 0. The
-- bar's fan, Control Center and the summary's words all read these edges.
function wifi.bars(rssi: number): number
    return if rssi >= -60 then 3 elseif rssi >= -70 then 2 elseif rssi >= -80 then 1 else 0
end

local QUALITY = table.freeze({ [0] = "Weak", "Fair", "Good", "Excellent" })

-- The connected network's one-line summary, as macOS words it: signal quality,
-- band and security ("Excellent · 5 GHz · WPA3 Personal"). The dBm reading
-- and channel number stay out: they pushed the line to a second row.
function wifi.summary(data: any): string?
    if type(data) ~= "table" then
        return nil
    end
    local parts = {}
    local rssi = data.rssi
    if type(rssi) == "number" then
        parts[#parts + 1] = QUALITY[wifi.bars(rssi)]
    end
    for _, value in { data.band, data.security } do
        if type(value) == "string" and value ~= "" then
            parts[#parts + 1] = value
        end
    end
    return if #parts > 0 then table.concat(parts, " · ") else nil
end

return table.freeze(wifi)
