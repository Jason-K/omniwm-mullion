-- SPDX-License-Identifier: GPL-2.0-only
-- Copyright (C) 2026 olujicz
--
-- Tests for the meeting alert ("The meeting alert" in styles/mullion/lib/
-- mullion/links.luau): when the meeting card shows and what it says. Run:
-- luau tests/meeting-alert.test.luau
--
-- OmniShell's json global is stood in for, as in tests/meetings.test.luau:
-- json.decode looks the text up in DECODED.

local vars = require("../styles/mullion/lib/mullion/vars")
local links = require("../styles/mullion/lib/mullion/links")

local DECODED = {}
setfenv(vars.read, setmetatable({
    json = {
        decode = function(text)
            local decoded = DECODED[text]
            if decoded == nil then
                error("malformed JSON: " .. text)
            end
            return decoded
        end,
    },
}, { __index = _G }) :: any)

local failures = 0
local function check(name: string, got, want)
    if got ~= want then
        failures += 1
        print(string.format("FAIL %s: got %s, want %s", name, tostring(got), tostring(want)))
    end
end

local NOW = 1796652000
local MINUTE = 60
local readings = 0

-- A context whose mullion.alert holds `value` (nil: unset).
local function context(value)
    readings += 1
    local text = "alert " .. readings
    DECODED[text] = value
    local data = { vars = { ["mullion.alert"] = if value ~= nil then text else nil } }
    return {
        select = function(key: string, name: string)
            local found = data[key]
            return if type(found) == "table" then found[name] else nil
        end,
    }
end

local function read(value)
    return links.alert(context(value))
end

-- Reading the helper's value.
check("unset", read(nil), nil)
check("no start", read({ at = NOW, title = "x", finish = NOW }), nil)
check("no at", read({ title = "x", start = NOW, finish = NOW + MINUTE }), nil)
check("start not a number", read({ at = NOW, title = "x", start = "soon", finish = NOW }), nil)
local a = read({ at = NOW, title = "All-Hands", start = NOW + MINUTE, finish = NOW + 46 * MINUTE,
    url = "https://meet.google.com/abc-defg-hij" }) :: any
check("title", a.title, "All-Hands")
check("url", a.url, "https://meet.google.com/abc-defg-hij")
check("service", a.service, "Google Meet")
check("finish", a.finish, NOW + 46 * MINUTE)
check("untitled", (read({ at = NOW, title = "", start = NOW, finish = NOW + MINUTE }) :: any).title, "Meeting")
-- Only calls Join would open elsewhere: an unknown host gets no button.
local odd = read({ at = NOW, title = "x", start = NOW, finish = NOW + MINUTE, url = "https://evilzoom.us/j/1" }) :: any
check("unknown service: no url", odd.url, nil)
check("unknown service: no name", odd.service, nil)
-- No end: on for 15 minutes after the start, as links.ends counts it.
check("no end", (read({ at = NOW, title = "x", start = NOW, finish = NOW }) :: any).finish, NOW + 15 * MINUTE)

-- The line under the title.
check("61 s before", links.alertLead(a, NOW - 1), "Starts in 1 min")
check("5 min before", links.alertLead(a, NOW + MINUTE - 5 * MINUTE), "Starts in 5 min")
check("20 s before", links.alertLead(a, NOW + MINUTE - 20), "Starting now")
check("at the start", links.alertLead(a, NOW + MINUTE), "Starting now")
check("2 min in", links.alertLead(a, NOW + 3 * MINUTE), "Started 2 min ago")
check("at the end", links.alertLead(a, NOW + 46 * MINUTE), "Ended")
check("over at the end", links.alertOver(a, NOW + 46 * MINUTE), true)
check("not over a second before", links.alertOver(a, NOW + 46 * MINUTE - 1), false)

-- When the Live Activity panel shows the card instead of Now Playing.
check("fresh", links.alertFresh(a, NOW + 10, nil), true)
check("answered", links.alertFresh(a, NOW + 10, NOW), false)
check("an older answer", links.alertFresh(a, NOW + 10, NOW - 3600), true)
check("stale", links.alertFresh(a, NOW + links.ALERT_FRESH, nil), false)
check("from the future", links.alertFresh(a, NOW - 60, nil), false)
local short = read({ at = NOW, title = "x", start = NOW - 30 * MINUTE, finish = NOW + 30 }) :: any
check("over", links.alertFresh(short, NOW + 30, nil), false)

if failures > 0 then
    error(string.format("%d meeting alert test(s) failed", failures))
end
print("meeting-alert: ok")
