-- SPDX-License-Identifier: GPL-2.0-only
-- Copyright (C) 2026 olujicz
--
-- Tests for the Live Activity widget (styles/mullion/widgets/live), loaded
-- whole with the fake host (tests/host.luau). Run: make test, or
-- zsh tests/sources.zsh && luau tests/live-widget.test.luau

local host = require("./host")
local check, find = host.check, host.find

local live = host.widget("live")
local NOW = host.now

-- A meeting alert as the helper publishes it (mullion.alert).
local function alertVars(at: number)
    return {
        ["mullion.alert"] = host.encode({
            at = at,
            title = "Standup",
            start = at + 120,
            finish = at + 1800,
            url = "https://meet.google.com/aaa-bbbb-ccc",
        }),
    }
end

local PLAYING = { title = "Song", playing = true, help = "Song" }

-- Nothing to show: an empty box, no capsule.
local idle = live.render(host.ctx({}))
check("idle: no status capsule", find(idle, "live-status"), nil)
check("idle: no media capsule", find(idle, "live-media"), nil)

-- A fresh alert with no music and no calendar event still draws the meeting
-- tile, so the card's panel has something to open from (fixed in e841203).
local alertOnly = live.render(host.ctx({ vars = alertVars(NOW) }))
check("alert only: status capsule", find(alertOnly, "live-status") ~= nil, true)
check("alert only: meeting tile", find(alertOnly, "meeting") ~= nil, true)
check("alert only: no media capsule", find(alertOnly, "live-media"), nil)

-- An alert past ALERT_FRESH draws nothing.
local stale = live.render(host.ctx({ vars = alertVars(NOW - 600) }))
check("stale alert: no meeting tile", find(stale, "meeting"), nil)

-- Music alone: only the media capsule.
local musicOnly = live.render(host.ctx({ mediaState = PLAYING }))
check("music only: media capsule", find(musicOnly, "live-media") ~= nil, true)
check("music only: no status capsule", find(musicOnly, "live-status"), nil)

-- A meeting and music at once split into two capsules, each with its key.
local both = live.render(host.ctx({ vars = alertVars(NOW), mediaState = PLAYING }))
local status, playing = find(both, "live-status"), find(both, "live-media")
check("both: status capsule", status ~= nil, true)
check("both: media capsule", playing ~= nil, true)
check("both: meeting in the status capsule", status and find(status, "meeting") ~= nil, true)
check("both: meeting not with the music", playing and find(playing, "meeting"), nil)

-- The meeting tile joins the call: pause what plays, then open the link.
host.reset()
local tile = find(live.render(host.ctx({ vars = alertVars(NOW), mediaState = PLAYING, media = { playing = true } })), "meeting")
check("tile: has a click handler", type(tile and tile.onClick), "function")
if tile and type(tile.onClick) == "function" then
    tile.onClick(host.ctx({ media = { playing = true } }))
    check("tile: pauses first", host.calls[1] and host.calls[1][2], "media pause")
    check("tile: then opens the link", host.calls[2] and host.calls[2][2], "https://meet.google.com/aaa-bbbb-ccc")
end

-- "shell trigger live alert" opens the panel once for a new alert.
host.reset()
local fresh = host.ctx({ vars = alertVars(NOW) })
live.trigger(fresh, { name = "alert" })
check("trigger: toggles the panel", host.calls[1] and host.calls[1][2], "shell toggle live")
local opened = #host.calls
live.trigger(fresh, { name = "alert" })
check("trigger: not twice for the same alert", #host.calls, opened)

-- The panel shows the card while the alert is due, else Now Playing.
local card = live.popout(fresh)
check("popout: card while due", find(card, "buttons") ~= nil, true)
local panel = live.popout(host.ctx({ mediaState = PLAYING }))
check("popout: Now Playing without an alert", panel and panel.kind, "look.mediaPanel")

-- "shell trigger live join" joins what the tile shows. Each case loads its
-- own widget: util.once guards a shortcut for half a second.
local URL_A, URL_B = "https://meet.google.com/aaa-bbbb-ccc", "https://meet.google.com/ddd-eeee-fff"
local function event(id: string, title: string, start: number)
    return { id = id, title = title, start = start, ["end"] = start + 1800, time = "10:00", location = "" }
end
local function calendar(events)
    return { access = "full", events = events }
end
local function helper(list)
    return host.encode({ at = NOW, meetings = list })
end

-- Two calls at the same start: the tile and join pick the same one, the
-- calendar's first, though the helper lists them the other way round.
local tie = {
    calendar = calendar({ event("A@" .. NOW + 120, "Alpha", NOW + 120), event("B@" .. NOW + 120, "Beta", NOW + 120) }),
    vars = { ["mullion.meetings"] = helper({
        { start = NOW + 120, finish = NOW + 1920, title = "Beta", url = URL_B, item = "B" },
        { start = NOW + 120, finish = NOW + 1920, title = "Alpha", url = URL_A, item = "A" },
    }) },
}
host.reset()
local tieLive = host.widget("live")
find(tieLive.render(host.ctx(tie)), "meeting").onClick(host.ctx(tie))
check("tie: tile opens A", (host.calls[#host.calls] or {})[2], URL_A)
host.reset()
tieLive.trigger(host.ctx(tie), { name = "join" })
check("tie: join opens A", (host.calls[#host.calls] or {})[2], URL_A)
check("tie: join opens once", #host.calls, 1)

host.clock += 1
-- A tile meeting without a link: join opens its event, never another call.
local linkless = {
    calendar = calendar({ event("L@" .. NOW + 120, "Lunch", NOW + 120) }),
    vars = { ["mullion.meetings"] = helper({ { start = NOW - 60, finish = NOW + 1800, title = "Other", url = URL_B } }) },
}
host.reset()
host.widget("live").trigger(host.ctx(linkless), { name = "join" })
check("linkless: opens the event", host.calls[1] and host.calls[1][2], "calendar open L@" .. NOW + 120)
check("linkless: nothing else", #host.calls, 1)

host.clock += 1
-- No tile (meetingMinutes 0): join keeps the helper rule, pausing first.
host.reset()
local noTile = host.ctx({ settings = { meetingMinutes = 0 }, media = { playing = true },
    vars = { ["mullion.meetings"] = helper({ { start = NOW + 60, finish = NOW + 1800, title = "Standup", url = URL_A } }) } })
host.widget("live").trigger(noTile, { name = "join" })
check("no tile: pauses", host.calls[1] and host.calls[1][2], "media pause")
check("no tile: opens the call", host.calls[2] and host.calls[2][2], URL_A)

host.clock += 1
-- A trigger from the host does nothing.
host.reset()
host.widget("live").trigger(host.ctx(tie), { name = "join", source = "host" })
check("host source: nothing", #host.calls, 0)

host.done("live-widget")
