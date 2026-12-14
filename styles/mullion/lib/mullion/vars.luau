--!strict
-- SPDX-License-Identifier: GPL-2.0-only
-- Copyright (C) 2026 olujicz
--
-- Shell values the Mullion providers publish as JSON objects (widgets/helper:
-- mullion.menubar, mullion.meetings, mullion.idevices, mullion.logitech,
-- mullion.hyper, mullion.scratchpadHints).

local vars = {}

-- The last text decoded per key, and what it decoded to. Every menu bar tile
-- reads mullion.menubar on each render; the text only changes when the
-- helper publishes, so it is decoded once per change instead. Callers must
-- not change the tables they get.
local cache: { [string]: { text: string, value: any } } = {}

-- The value `key` decoded, or nil when it is unset or not a JSON object.
-- With `stale` given, a value whose `at` (Unix seconds) is more than
-- `stale` seconds old is nil too, and the second result is true: the
-- provider stopped or died without saying so. The age is measured with
-- os.time(), which OmniWM counts as reading ctx.data.seconds: a widget that
-- calls this with `stale` redraws on every timed update unless it declares
-- an interval, as every caller does (60 s, or 5 s for widgets/live; the
-- helper's and notifications' are set in shell.luau). The clock cannot, so
-- menubar.luau reads its tile's value without `stale`.
function vars.read(ctx, key: string, stale: number?): (any, boolean)
    -- Only this key: reading all of ctx.data.vars would redraw the caller
    -- whenever any provider publishes.
    local text = ctx.select("vars", key)
    if type(text) ~= "string" then
        return nil, false
    end
    local entry = cache[key]
    local value
    if entry and entry.text == text then
        value = entry.value
    else
        local ok, decoded = pcall(json.decode, text)
        value = if ok and type(decoded) == "table" then decoded else nil
        cache[key] = { text = text, value = value }
    end
    if value == nil then
        return nil, false
    end
    if stale and type(value.at) == "number" and os.time() - value.at > stale then
        return nil, true
    end
    return value, false
end

return table.freeze(vars)
