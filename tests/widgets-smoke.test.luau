-- SPDX-License-Identifier: GPL-2.0-only
-- Copyright (C) 2026 olujicz
--
-- Every widget of the style loads with the fake host (tests/host.luau), and
-- its render and popout run on an empty context (no data yet, as right
-- after OmniWM starts) without an error. Run: make test, or
-- zsh tests/sources.zsh && luau tests/widgets-smoke.test.luau

local host = require("./host")
local check = host.check

local widgets = host.widgets()
check("widgets found", #widgets > 0, true)

for _, name in widgets do
    local ok, hooks = pcall(host.widget, name)
    check(name .. ": loads", if ok then true else hooks, true)
    if ok then
        for _, hook in { "render", "popout" } do
            if type(hooks[hook]) == "function" then
                local ran, err = pcall(hooks[hook], host.ctx({}))
                check(name .. ": " .. hook .. " on empty data", if ran then true else err, true)
            end
        end
    end
end

host.done("widgets-smoke")
