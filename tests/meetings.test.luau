-- SPDX-License-Identifier: GPL-2.0-only
-- Copyright (C) 2026 olujicz
--
-- Tests for meetings.current and meetings.list (styles/mullion/lib/mullion/
-- meetings.luau), which are links.current and links.list: meetings.luau
-- itself needs OmniWM's look. Run: luau tests/meetings.test.luau
--
-- OmniShell's json global is stood in for, as in tests/power.test.luau:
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

-- Readings are aged against the clock (os.time), so they are stamped from it.
local NOW = os.time()
local MINUTE = 60
local readings = 0

-- A context whose mullion.meetings holds these meetings, stamped `at`
-- (NOW when not given). Each reading gets text of its own, so the decode
-- cache in vars.luau never hands back an earlier one.
local function context(list, at: number?)
    readings += 1
    local text = "reading " .. readings
    DECODED[text] = { at = at or NOW, meetings = list }
    local data = { vars = { ["mullion.meetings"] = text } }
    return {
        select = function(key: string, name: string)
            local value = data[key]
            return if type(value) == "table" then value[name] else nil
        end,
    }
end

local function meeting(title: string, start: number, finish: number)
    return { title = title, start = start, finish = finish, url = "https://zoom.us/j/" .. title }
end

local function current(list, now: number, at: number?): string?
    local found = links.current(context(list, at), now)
    return if found then found.title else nil
end

check("join before", links.JOIN_BEFORE, 30 * MINUTE)

-- The join window: from 30 minutes before the start until the end.
local call = { meeting("call", NOW + 30 * MINUTE, NOW + 90 * MINUTE) }
check("31 min before: not yet", current(call, NOW - MINUTE), nil)
check("30 min before: open", current(call, NOW), "call")
check("running", current(call, NOW + 60 * MINUTE), "call")
check("last second", current(call, NOW + 90 * MINUTE - 1), "call")
check("at its end: closed", current(call, NOW + 90 * MINUTE), nil)

-- No end (finish not after start): open for 15 minutes after the start.
local open = { meeting("open", NOW, NOW) }
check("no end: 30 min before", current(open, NOW - 30 * MINUTE), "open")
check("no end: 14 min in", current(open, NOW + 14 * MINUTE), "open")
check("no end: 15 min in", current(open, NOW + 15 * MINUTE), nil)
check("end before start: 15 min", current({ meeting("back", NOW, NOW - 10) }, NOW + 15 * MINUTE), nil)

-- Of several open ones, the one whose start is closest.
local two = { meeting("running", NOW - 20 * MINUTE, NOW + 40 * MINUTE), meeting("next", NOW + 10 * MINUTE, NOW + 70 * MINUTE) }
check("closest start", current(two, NOW), "next")
check("closest start, later", current(two, NOW - 5 * MINUTE), "running")

-- Without a link or a start, a meeting is no call to join.
check("no link", current({ { title = "x", start = NOW, finish = NOW + 600 } }, NOW), nil)
check("no start", current({ { title = "x", finish = NOW + 600, url = "https://zoom.us/j/1" } }, NOW), nil)

-- A reading over 10 minutes old counts as gone (the helper stopped),
-- measured with os.time() as OmniWM counts it.
check("fresh reading", current({ meeting("fresh", NOW, NOW + 3600) }, NOW, NOW - 9 * MINUTE), "fresh")
check("stale reading", current({ meeting("stale", NOW, NOW + 3600) }, NOW, NOW - 11 * MINUTE), nil)
check("stale list", links.list(context({ meeting("stale", NOW, NOW + 3600) }, NOW - 11 * MINUTE)), nil)
check("no reading", links.current({ select = function() return nil end }, NOW), nil)

if failures > 0 then
    error(string.format("%d meeting test(s) failed", failures))
end
print("meetings: ok")
