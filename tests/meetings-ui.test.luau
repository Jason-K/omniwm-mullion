-- SPDX-License-Identifier: GPL-2.0-only
-- Copyright (C) 2026 olujicz
--
-- Tests for joining a call and the meeting card's buttons
-- (styles/mullion/lib/mullion/meetings.luau), and the live widget's
-- "join" trigger, with the fake host (tests/host.luau). Run: make test, or
-- zsh tests/sources.zsh && luau tests/meetings-ui.test.luau

local host = require("./host")
local check, find = host.check, host.find

local meetings = host.lib("mullion/meetings")
local NOW = host.now
local URL = "https://meet.google.com/aaa-bbbb-ccc"

local function commands(): string
    local list = {}
    for _, call in host.calls do
        table.insert(list, call[1] .. " " .. tostring(call[2]))
    end
    return table.concat(list, ", ")
end

-- Join pauses what plays, and only then: without a player that answers,
-- "media pause" would send the play/pause key and start the music.
host.reset()
meetings.joinCall(host.ctx({ media = { playing = true } }), URL)
check("join while playing", commands(), "run media pause, open " .. URL)
host.reset()
meetings.joinCall(host.ctx({ media = { playing = false } }), URL)
check("join while paused", commands(), "open " .. URL)
host.reset()
meetings.joinCall(host.ctx({}), URL)
check("join without a player", commands(), "open " .. URL)

-- Music behind a video is paused from any widget's Join: the calendar
-- panel's has none of the Live Activity's state.
host.reset()
local behind = { ["mullion.players"] = host.encode({ at = NOW, players = {
    { id = "spotify", playing = true, title = "Numb", artist = "Linkin Park" },
    { id = "music", playing = false, title = "Creep", artist = "Radiohead" } } }) }
meetings.joinButton(URL).onClick(host.ctx({ vars = behind, media = { playing = true, bundle = "com.viber.osx" } }))
check("join with music behind a video", commands(),
    "run media pause, flex mullion-player-spotify-pause, open " .. URL)

-- The card's buttons answer the alert, then close the panel.
local alert = { at = NOW, title = "Standup", start = NOW + 120, finish = NOW + 1800, url = URL, service = "Google Meet" }
local card = meetings.alertCard(host.ctx({}), alert, "shell toggle live")
local join, dismiss = find(card, "join"), find(card, "dismiss")
check("card: join button", type(join and join.onClick), "function")
check("card: dismiss button", type(dismiss and dismiss.onClick), "function")

host.reset()
join.onClick(host.ctx({ media = { playing = true } }))
check("join: pause, open, close", commands(), "run media pause, open " .. URL .. ", run shell toggle live")
check("join: answered", host.store[meetings.ALERT_ANSWERED], NOW)

host.reset()
dismiss.onClick(host.ctx({ media = { playing = true } }))
check("dismiss: only closes", commands(), "run shell toggle live")
check("dismiss: answered", host.store[meetings.ALERT_ANSWERED], NOW)

-- No call link: no Join button.
local noLink = meetings.alertCard(host.ctx({}), { at = NOW, title = "1:1", start = NOW + 120, finish = NOW + 1800 }, "x")
check("card without link: no join", find(noLink, "join"), nil)

-- A card opened by hand (no `at`): Open in Calendar instead of Dismiss.
local byHand = meetings.alertCard(host.ctx({}), { title = "Review", start = NOW + 600, finish = NOW + 2400,
    url = URL, service = "Google Meet", eventId = "R@1" }, "shell toggle live")
check("card by hand: no dismiss", find(byHand, "dismiss"), nil)
check("card by hand: open in Calendar", find(byHand, "open-event") ~= nil, true)
check("card by hand: join", find(byHand, "join") ~= nil, true)

-- freshAlert: the published alert while its card is due.
local function alertCtx(value)
    return host.ctx({ vars = { ["mullion.alert"] = host.encode(value) } })
end
local published = { at = NOW, title = "Standup", start = NOW + 120, finish = NOW + 1800, url = URL }
host.reset()
check("fresh: due", meetings.freshAlert(alertCtx(published)) ~= nil, true)
check("fresh: none published", meetings.freshAlert(host.ctx({})), nil)
check("fresh: too old", meetings.freshAlert(alertCtx({ at = NOW - 600, title = "x", start = NOW - 480, finish = NOW + 1800 })), nil)
check("fresh: meeting over", meetings.freshAlert(alertCtx({ at = NOW - 60, title = "x", start = NOW - 1800, finish = NOW - 1 })), nil)
host.store[meetings.ALERT_ANSWERED] = NOW
check("fresh: answered", meetings.freshAlert(alertCtx(published)), nil)

-- openCard: toggles the panel once per alert and remembers it.
host.reset()
local due = alertCtx(published)
meetings.openCard(due, "shell toggle live")
check("open: toggles", commands(), "run shell toggle live")
check("open: remembered", host.store[meetings.ALERT_OPENED], NOW)
host.reset()
meetings.openCard(alertCtx({ at = NOW, title = "x", start = NOW - 1800, finish = NOW - 1 }), "shell toggle live")
check("open: not for a meeting over", commands(), "")

-- "omniwmctl shell trigger live join" pauses like the Join button.
local live = host.widget("live")
local meetingsVar = host.encode({ at = NOW, meetings = { { start = NOW + 60, finish = NOW + 1800, title = "Standup", url = URL } } })
host.reset()
live.trigger(host.ctx({ vars = { ["mullion.meetings"] = meetingsVar }, media = { playing = true } }), { name = "join" })
check("live join: pauses then opens", commands(), "run media pause, open " .. URL)

host.done("meetings-ui")
