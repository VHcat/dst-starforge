local t = dofile("tests/support.lua")

-- Load the actual launcher with just the widget, timer and RPC services it uses.
local function launcher()
    local function noop() end
    local Widget = {
        _ctor = noop, SetHAnchor = noop, SetVAnchor = noop, SetScaleMode = noop,
        AddChild = function(_, child) return child end,
        Show = function(self) self.shown = true end,
        Hide = function(self) self.shown = false end,
        SetOnClick = function(self, fn) self.click = fn end,
    }
    Widget.__index = Widget
    setmetatable(Widget, { __call = function() return setmetatable({}, Widget) end })

    local buttons = {}
    local utils = {
        HHKillChild = t.utils.HHKillChild,
        MakeUiCanMove = noop, HHCreateTextUi = noop,
        GetLanguageByKey = function(_, section, key) return section .. "." .. key end,
        HHCreateImageUi = function() return { SetClickable = noop } end,
        HHCreateImageButton = function(_, parent)
            local button = parent:AddChild(Widget())
            buttons[#buttons + 1] = button
            return button
        end,
    }
    local pending, calls = {}, {}
    local clock = { DoTaskInTime = function(_, delay, fn)
        assert(delay > 0)
        local task = { fn = fn, Cancel = function(self) self.cancelled = true end }
        pending[#pending + 1] = task
        return task
    end }
    local forge_rpc = {}
    local env = setmetatable({
        require = function(name)
            if name == "widgets/widget" then return Widget end
            assert(name == "utils/hh_utils")
            return utils
        end,
        Class = function(base, ctor)
            local class = {}
            class.__index = class
            return setmetatable(class, { __index = base, __call = function(_, ...)
                local instance = setmetatable({ inst = clock }, class)
                ctor(instance, ...)
                return instance
            end })
        end,
        Vector3 = noop, MOD_RPC = { hh_rpc = { hh_ui_container = forge_rpc } },
        SendModRPCToServer = function(rpc)
            assert(rpc == forge_rpc)
            calls[#calls + 1] = rpc
        end,
    }, { __index = _G })
    local help = { CreateMainUi = function(self) self.hh_main = { Kill = noop } end }
    local settings = { CreateMainUi = function(self)
        if self.hh_main_ui then self.hh_main_ui = nil else self.hh_main_ui = {} end
    end }
    local class = setfenv(assert(loadfile("scripts/widgets/hh_launcher.lua")), env)()
    local ui = class({}, help, settings)
    return {
        ui = ui, help = help, settings = settings, calls = calls,
        help_button = buttons[2], settings_button = buttons[3],
        run_timers = function()
            for _, task in ipairs(pending) do
                if not task.cancelled then task.fn() end
            end
            pending = {}
        end,
    }
end

local function focus(button, focused)
    button.focus = focused
    if focused then button:OnGainFocus() else button:OnLoseFocus() end
end

t.test("one click opens the forge and closes secondary panels", function()
    local s = launcher()
    s.help:CreateMainUi()
    focus(s.ui.button, true)
    s.ui.button.click()
    assert(#s.calls == 1 and not s.help.hh_main and not s.ui.menu.shown)
    s.settings:CreateMainUi()
    s.ui.button.click()
    assert(#s.calls == 2 and not s.settings.hh_main_ui)
end)

t.test("hover menu survives the gap to an entry and closes after leaving", function()
    local s = launcher()
    assert(not s.ui.menu.shown)
    focus(s.ui.button, true)
    assert(s.ui.menu.shown)
    focus(s.ui.button, false)
    assert(s.ui.menu.shown)
    focus(s.help_button, true)
    s.run_timers()
    assert(s.ui.menu.shown)
    focus(s.help_button, false)
    s.run_timers()
    assert(not s.ui.menu.shown and #s.calls == 0)
end)

t.test("help and settings switch and toggle without opening the forge", function()
    local s = launcher()
    local function select_entry(button)
        focus(s.ui.button, true)
        focus(button, true)
        button.click()
        assert(not s.ui.menu.shown)
        focus(button, false)
        focus(s.ui.button, false)
    end
    select_entry(s.help_button)
    assert(s.help.hh_main and not s.settings.hh_main_ui)
    select_entry(s.settings_button)
    assert(not s.help.hh_main and s.settings.hh_main_ui)
    select_entry(s.help_button)
    assert(s.help.hh_main and not s.settings.hh_main_ui)
    select_entry(s.help_button)
    assert(not s.help.hh_main)
    select_entry(s.settings_button)
    select_entry(s.settings_button)
    assert(not s.settings.hh_main_ui and #s.calls == 0)
end)

return t.count
