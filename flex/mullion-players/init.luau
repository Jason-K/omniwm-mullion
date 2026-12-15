-- SPDX-License-Identifier: GPL-2.0-only
-- Copyright (C) 2026 olujicz
--
-- Music players for Mullion's Live Activity, besides the one in Now Playing
-- (lib/mullion/media-hold.luau, hold.behind). macOS lists one app as Now
-- Playing and sends every media command to it, so once a video or call app
-- (Viber, a browser) takes that place, music in another app cannot be
-- reached through it. This recipe reaches each player by name: Spotifast
-- through its own command line, Spotify and Music through AppleScript
-- (macOS asks once to let OmniWM control each). A player that is not running
-- is left alone, not launched.
--
-- Commands: mullion-player-<id>-play and mullion-player-<id>-pause, for
-- each id in PLAYERS.
--
-- Shell value (the Live widget reads it):
--   mullion.players  {"at": seconds, "players": [{"id", "playing", "title",
--                    "artist"}]}, the running players with a track, read
--                    every POLL seconds and after a command; set when it
--                    changes, and every minute so Live sees the recipe runs

local SPOTIFAST = "/Applications/Spotifast.app/Contents/MacOS/Spotifast"
local POLL = 5
local REPUBLISH = 60

-- The AppleScript that sends `action` to `app` while it runs.
local function script(app: string, action: string): { string }
    return { "/usr/bin/osascript", "-e",
        string.format('if application "%s" is running then tell application "%s" to %s', app, app, action) }
end

local PLAYERS: { [string]: { [string]: { string } } } = {
    spotifast = { play = { SPOTIFAST, "play" }, pause = { SPOTIFAST, "pause" } },
    spotify = { play = script("Spotify", "play"), pause = script("Spotify", "pause") },
    music = { play = script("Music", "play"), pause = script("Music", "pause") },
}

-- Prints the reading as JSON: one line per running player with a track,
-- "<id> TAB <state> TAB <title> TAB <artist>", made into JSON by jq.
local READ = { "/bin/sh", "-c", [[
spotifast=/Applications/Spotifast.app/Contents/MacOS/Spotifast
osa() {
    /usr/bin/osascript -e "tell application \"$1\" to return (player state as text) & tab & (name of current track) & tab & (artist of current track)" 2>/dev/null
}
{
    if pgrep -xq Spotifast; then
        "$spotifast" now-playing --raw 2>/dev/null | awk -F '\t' 'NR == 1 { print "spotifast\t" $1 "\t" $2 "\t" $3 }'
    fi
    if pgrep -xq Spotify; then osa Spotify | awk '{ print "spotify\t" $0 }'; fi
    if pgrep -xq Music; then osa Music | awk '{ print "music\t" $0 }'; fi
} | /usr/bin/jq -cRn --argjson at "$(date +%s)" \
    '{at: $at, players: [inputs | split("\t") | select(length >= 4)
        | {id: .[0], playing: (.[1] == "playing"), title: .[2], artist: .[3]}]}'
]], "mullion-players" }

local published = ""
local publishedAt = 0

local function read()
    omniwm.launch(READ, function(result)
        if result.status ~= "exited" or result.code ~= 0 then
            return
        end
        local text = string.gsub(result.stdout, "%s+$", "")
        -- The reading without its time, to tell a change.
        local players = string.gsub(text, '"at":%d+,?', "")
        if players ~= published or os.time() - publishedAt >= REPUBLISH then
            omniwm.dispatch("shell", "set", "mullion.players", text)
            published, publishedAt = players, os.time()
        end
    end)
end

for id, actions in PLAYERS do
    for action, argv in actions do
        omniwm.command("mullion-player-" .. id .. "-" .. action, function()
            omniwm.launch(argv, function()
                -- A second later, so the reading's time is past the click's
                -- (hold.behind keeps the click until then).
                omniwm.timer({ afterSeconds = 1.2 }, read)
            end)
        end, { fromWidgets = true })
    end
end

omniwm.timer({ afterSeconds = 1 }, read)
omniwm.timer({ everySeconds = POLL }, read)
