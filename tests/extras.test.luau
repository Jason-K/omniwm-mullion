-- SPDX-License-Identifier: GPL-2.0-only
-- Copyright (C) 2026 olujicz
--
-- The Extras panel (lib/mullion/extras.luau): what it says about each
-- optional tool, its buttons, and how the controls widget opens it. Run:
-- make test, or zsh tests/sources.zsh && luau tests/extras.test.luau

local host = require("./host")
local check, find = host.check, host.find

local extras = host.lib("mullion/extras")
local NOW = host.now

-- The helper running, with these readings besides.
local function running(readings: { [string]: any }, data: { [string]: any }?): any
    local vars = { ["mullion.menubar"] = host.encode({ at = NOW, items = {}, modes = {} }) }
    for key, reading in readings do
        vars["mullion." .. key] = host.encode(reading)
    end
    local all = data or {}
    all.vars = vars
    return host.ctx(all)
end

local function row(ctx: any, key: string): any
    for _, entry in extras.model(ctx) do
        if entry.key == key then
            return entry
        end
    end
    return nil
end

-- "state | command", for one reading.
local function said(reading: string, value: any, key: string): string
    local entry = row(running({ [reading] = value }), key)
    return if entry then entry.state .. " | " .. tostring(entry.copy) else "no row"
end

-- Until the helper runs, only how to approve it: its readings would be old.
do
    for name, vars in {
        missing = {},
        stopped = { ["mullion.menubar"] = host.encode({ at = NOW - 200 }),
            ["mullion.logitech"] = host.encode({ error = "not-installed", devices = {} }) },
        off = { ["mullion.menubar"] = host.encode({ off = true }) },
    } do
        local rows = extras.model(host.ctx({ vars = vars }))
        check(name .. ": one row", #rows, 1)
        check(name .. ": the helper", rows[1].key, "helper")
        check(name .. ": opens Settings", rows[1].run, "open-settings")
    end
end

-- Each tool's next step.
do
    local PODS = "brew trust --formula raulgg/tap/pods-control; brew install raulgg/tap/pods-control"
    local HELPER = "brew trust --formula olujicz/tap/mullion-helper; brew install olujicz/tap/mullion-helper"
    check("pods: missing", said("airpods", { error = "not-installed" }, "pods-control"), "missing | " .. PODS)
    check("pods: no AirPods is fine", said("airpods", { error = "no-device" }, "pods-control"), "ready | nil")
    check("pods: no answer", said("airpods", { error = "bad-output" }, "pods-control"),
        "attention | brew upgrade raulgg/tap/pods-control")
    check("pods: off in the options", said("airpods", { off = true }, "pods-control"), "no row")

    check("helper: not read yet", said("airpods", {}, "mullion-helper"), "checking | nil")
    check("helper: missing", said("idevices", { error = "not-installed", devices = {} }, "mullion-helper"),
        "missing | " .. HELPER)
    check("helper: outdated", said("idevices", { error = "outdated", devices = {} }, "mullion-helper"),
        "attention | brew upgrade olujicz/tap/mullion-helper")
    check("helper: no library", said("idevices", { error = "no-library", devices = {} }, "mullion-helper"),
        "attention | brew install libimobiledevice")
    check("helper: untrusted", said("idevices", { untrusted = true, devices = {} }, "mullion-helper"),
        "attention | nil")
    check("helper: no device yet", said("idevices", { devices = {} }, "mullion-helper"), "ready | nil")

    check("openlogi: missing", said("logitech", { error = "not-installed", devices = {} }, "openlogi"),
        "missing | brew install --cask openlogi")
    check("openlogi: closed", said("logitech", { error = "not-running", devices = {} }, "openlogi"),
        "attention | open -a OpenLogi")
    check("openlogi: ready", said("logitech", { devices = { { name = "MX" } } }, "openlogi"), "ready | nil")
end

-- Dimmerly: only with a display macOS can't dim.
do
    local function displays(available: boolean): any
        return { brightness = { displays = { { id = "1", name = "PHL", available = available } } } }
    end
    check("dimmerly: suggested", row(running({}, displays(false)), "dimmerly") ~= nil, true)
    check("dimmerly: not needed", row(running({}, displays(true)), "dimmerly"), nil)
end

-- Copy Command copies, says so, and goes back.
do
    host.reset()
    local ctx = running({ logitech = { error = "not-installed", devices = {} } })
    local function button(): any
        return find(extras.panel(ctx), "extras-action-openlogi")
    end
    local function label(): any
        return button()[2][1].text
    end
    check("copy: label", label(), "Copy Command")
    button().onClick(ctx)
    check("copy: copied", host.calls[1][1] .. " " .. host.calls[1][2], "copy brew install --cask openlogi")
    check("copy: nothing run", #host.calls, 1)
    check("copy: says so", label(), "Copied")
    host.fire()
    check("copy: back", label(), "Copy Command")
end

-- The Batteries panel in controls leads here.
do
    local controls = host.widget("controls")
    local ctx = running({})
    ctx.state.panel = "batteries"
    local function rowNamed(tree: any, text: string): any
        if type(tree) ~= "table" then
            return nil
        elseif tree.onClick and type(tree[2]) == "table" and type(tree[2][1]) == "table"
            and tree[2][1].text == text then
            return tree
        end
        for _, child in tree do
            local found = rowNamed(child, text)
            if found then
                return found
            end
        end
        return nil
    end
    local open = rowNamed(controls.popout(ctx), "Extras…")
    check("batteries: Extras row", open ~= nil, true)
    if open then
        open.onClick(ctx)
    end
    check("batteries: opens Extras", find(controls.popout(ctx), "extras-openlogi") ~= nil, true)
end

host.done("extras")
