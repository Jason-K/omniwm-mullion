--!strict
-- SPDX-License-Identifier: GPL-2.0-only
-- Copyright (C) 2026 olujicz
--
-- Video-call links: which service a link belongs to, which helper
-- meeting's link goes with one of OmniWM's calendar events, when a helper
-- meeting is over, and which one to join now (meetings.luau hands these
-- on). Plain Luau that requires only vars.luau and agenda.luau (plain
-- too), so tests/links.test.luau and tests/meetings.test.luau can run it
-- without OmniWM.

local agenda = require("./agenda")
local vars = require("./vars")

local links = {}

local function trim(text: string): string
    return (string.gsub(text, "^%s*(.-)%s*$", "%1"))
end

-- The video service of a call link: "Google Meet", "Zoom" or "Microsoft
-- Teams". Judged by the link's host, so a lookalike such as evilzoom.us or
-- zoom.us.example.com is not one; nil for anything else, http included.
-- The scheme is matched in any case, as the helper finds links. The host may
-- end the link (https://meet.google.com) or carry a port (zoom.us:443); a
-- "@" after it (zoom.us@evil.com, zoom.us:x@evil.com) makes it user info, so
-- the link is not one.
function links.service(url: string): string?
    local host, rest = string.match(url, "^[hH][tT][tT][pP][sS]://([^/?#:@]+)(.*)$")
    if not host or not rest then
        return nil
    end
    if not (rest == "" or string.find(rest, "^[/?#]") or string.find(rest, "^:%d+[/?#]")
        or string.find(rest, "^:%d+$")) then
        return nil
    end
    host = string.lower(host)
    if host == "meet.google.com" then
        return "Google Meet"
    elseif host == "zoom.us" or string.sub(host, -8) == ".zoom.us" then
        return "Zoom"
    elseif host == "teams.microsoft.com" or host == "teams.live.com" then
        return "Microsoft Teams"
    end
    return nil
end

-- The one link a set of helper meetings shares: the link, or nil and
-- true when they hold more than one (nil and false when there are none).
local function sole(found: { any }): (string?, boolean)
    local url: string? = nil
    for _, meeting in found do
        if url == nil then
            url = meeting.url
        elseif meeting.url ~= url then
            return nil, true
        end
    end
    return url, false
end

-- The meetings of found that keep(meeting) holds for.
local function only(found: { any }, keep: (any) -> boolean): { any }
    local kept: { any } = {}
    for _, meeting in found do
        if keep(meeting) then
            table.insert(kept, meeting)
        end
    end
    return kept
end

-- The call link for one of OmniWM's calendar events: the helper meeting
-- with the same start and title. Without the title there is no telling which
-- event a link belongs to, so none is guessed. When the event has an id
-- (OmniWM's is "<identifier>@<start>") and the helper read identifiers (its
-- item), only the meeting with the event's identifier counts: an event
-- without a call (an in-person meeting, which the helper leaves out) never
-- gets the link of another at the same time with the same title. Two
-- meetings may still share start and title (without identifiers, the same
-- meeting in two calendars, say) with different links: then the one in the
-- event's calendar is taken, and when that still leaves more than one link,
-- none is, so Join never opens another event's call.
function links.link(list: { any }?, event: { start: number, title: string?, calendar: string?, id: string? }): string?
    if not list then
        return nil
    end
    local title = trim(event.title or "")
    local found = only(list, function(meeting): boolean
        return meeting.start == event.start and type(meeting.url) == "string"
            and links.service(meeting.url) ~= nil
            and trim(meeting.title or "") == title
    end)
    local item = if type(event.id) == "string" then string.match(event.id, "^(.+)@[^@]*$") else nil
    if item then
        local identified = only(found, function(meeting): boolean
            return type(meeting.item) == "string" and meeting.item ~= ""
        end)
        if #identified > 0 then
            found = only(identified, function(meeting): boolean
                return meeting.item == item
            end)
        end
    end
    local url, ambiguous = sole(found)
    if not ambiguous then
        return url
    end
    local calendar = event.calendar
    if type(calendar) == "string" and calendar ~= "" then
        url, ambiguous = sole(only(found, function(meeting): boolean
            return meeting.calendar == calendar
        end))
        if not ambiguous then
            return url
        end
    end
    return nil
end

-- How long a helper meeting without an end counts as on, as the helper
-- counts it (ENDLESS in widgets/helper/provider.zsh and meetings.jq).
local ENDLESS = 15 * 60

-- When a helper meeting is over: its end, or ENDLESS after its start when
-- it has no end after its start, so Join stays once an open meeting starts.
function links.ends(meeting: { start: number, finish: number }): number
    return if meeting.finish > meeting.start then meeting.finish else meeting.start + ENDLESS
end

-- A reading older than 10 minutes counts as gone (the helper stopped).
links.STALE = 600

-- The helper's meetings (the mullion.meetings value), [{start, finish,
-- title, url, ...}], or nil when there is none or it is stale.
function links.list(ctx): { any }?
    local value = vars.read(ctx, "mullion.meetings", links.STALE)
    return if value and type(value.meetings) == "table" then value.meetings else nil
end

-- Join opens from JOIN_BEFORE seconds before a meeting until it ends, as
-- the calendar panel's Join button does (it reads meetings.JOIN_BEFORE).
local JOIN_BEFORE = 30 * 60
links.JOIN_BEFORE = JOIN_BEFORE

-- The meeting to join now (now: Unix seconds, os.time() when not given), by
-- the rule under "The current meeting" in agenda.luau: of the helper's
-- meetings whose call link is of a known service (links.service, as
-- links.link takes only such links) and that are in their join window
-- (JOIN_BEFORE before the start until the end), the earliest that
-- agenda.isNext shows, so the shortcut joins the meeting the card and the
-- live tile show; failing that, the latest-starting one still on. nil when
-- none.
function links.current(ctx, now: number?): any
    local list = links.list(ctx)
    if not list then
        return nil
    end
    local at = now or os.time()
    local shown, running = nil, nil
    for _, meeting in list do
        if type(meeting.url) == "string" and type(meeting.start) == "number" and type(meeting.finish) == "number"
            and links.service(meeting.url) ~= nil
            and meeting.start - JOIN_BEFORE <= at and at < links.ends(meeting) then
            if agenda.isNext({ start = meeting.start, ["end"] = links.ends(meeting) }, at, JOIN_BEFORE, JOIN_BEFORE) then
                if shown == nil or meeting.start < shown.start then
                    shown = meeting
                end
            elseif running == nil or meeting.start > running.start then
                running = meeting
            end
        end
    end
    return shown or running
end

return table.freeze(links)
