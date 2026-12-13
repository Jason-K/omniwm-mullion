--!strict
-- SPDX-License-Identifier: GPL-2.0-only
-- Copyright (C) 2026 olujicz
--
-- Audio devices shared by the controls and AirPods pills.

local audio = require("../audio")
local soundSettings = require("./sound-settings")
local scrollHud = require("./scroll-hud")

local devices = {}

-- Percent per scroll step over a volume button in Mullion's pills.
local VOLUME_STEP = 2

-- Adds the volume button behaviour to a pill's props: scroll changes the
-- volume, click opens the sound panel (its mute button mutes).
-- inPlace: the click opens the panel as the pill's own popout, next to the
-- button (the widget's popout shows it when ctx.state.panel is "volume");
-- otherwise "shell toggle volume" opens the volume widget's.
-- hudKey: optional ctx.state key for transient scroll-HUD feedback (scroll-hud.luau).
function devices.volumeControls(props: { [any]: any }, inPlace: boolean?, hudKey: string?): { [any]: any }
    props.onClick = function(next)
        if inPlace then
            next.state.panel = "volume"
        else
            omniwm.run("shell toggle volume")
        end
    end
    props.popout = inPlace == true
    props.onScroll = function(next, event)
        local steps = audio.scroll(next, event, VOLUME_STEP)
        if steps ~= 0 and hudKey ~= nil then
            scrollHud.step(next.state, hudKey, next.data.volume, steps * VOLUME_STEP)
        end
    end
    return props
end

-- Opens System Settings > Sound at its Output or Input tab.
devices.openSoundSettings = soundSettings.output
devices.openInputSettings = soundSettings.input

-- SF Symbols for headphone outputs, by output kind (lib/audio.luau's).
devices.HEADPHONES = audio.HEADPHONES

return table.freeze(devices)
