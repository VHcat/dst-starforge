local t = dofile("tests/support.lua")

-- Load the actual launcher with just the widget, timer and RPC services it uses.
local function launcher()
    local function noop() end
    local scale = { x = 1, y = 1 }
    local Widget = {
        _ctor = noop, SetHAnchor = noop, SetVAnchor = noop, SetScaleMode = noop,
        SetClickable = noop, ClearFocus = function(self) self.focus = false end,
        SetRotation = function(self, angle) self.rotation = angle end,
        SetPosition = function(self, x, y) self.pos = { x = x, y = y } end,
        GetPosition = function(self) return self.pos end,
        GetWorldScale = function() return scale end,
        GetWorldPosition = function(self) return { x = self.pos.x * scale.x, y = self.pos.y * scale.y } end,
        AddChild = function(_, child) return child end,
        Show = function(self) self.shown = true end,
        Hide = function(self) self.shown = false end,
        SetOnClick = function(self, fn) self.click = fn end,
    }
    Widget.__index = Widget
    setmetatable(Widget, { __call = function() return setmetatable({ pos = { x = 0, y = 0 } }, Widget) end })

    local buttons = {}
    local utils = {
        HHKillChild = t.utils.HHKillChild,
        MakeUiCanMove = function(_, handle)
            handle.StartDrag = function(self)
                self.hh_follower = true
                self.m_startpos = { x = 10, y = 20 }
                self.p_startpos = self:GetPosition()
                self:SetDragPosition(self.m_startpos)
            end
            handle.EndDrag = function(self) self.hh_follower = nil end
            handle.OnControl = function() return false end
        end,
        HHCreateTextUi = function() return Widget() end,
        GetLanguageByKey = function(_, section, key) return section .. "." .. key end,
        HHCreateImageUi = function() return Widget() end,
        HHCreateImageButton = function(_, parent)
            local button = parent:AddChild(Widget())
            buttons[#buttons + 1] = button
            return button
        end,
    }
    local pending, calls = {}, {}
    local clock = { ListenForEvent = noop, DoTaskInTime = function(_, delay, fn)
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
        CONTROL_SECONDARY = "secondary", CONTROL_ACCEPT = "accept",
        TheSim = { GetScreenSize = function() return 800, 600 end },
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
        help_button = buttons[3], settings_button = buttons[4], scale = scale,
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
    local fn = button[focused and "OnGainFocus" or "OnLoseFocus"]
    if fn then fn(button) end
end

t.test("one click opens the forge and closes secondary panels", function()
    local s = launcher()
    s.help:CreateMainUi()
    focus(s.ui.button, true)
    s.ui.button.click()
    assert(#s.calls == 1 and not s.help.hh_main and not s.ui.menu.shown)
    s.settings:CreateMainUi()
    s.ui.more.click()
    assert(s.ui.menu.shown)
    s.ui.button.click()
    assert(#s.calls == 2 and not s.settings.hh_main_ui and not s.ui.menu.shown)
end)

t.test("passing over either control does not open a menu or the forge", function()
    local s = launcher()
    focus(s.ui.handle, true)
    focus(s.ui.button, true)
    focus(s.ui.button, false)
    focus(s.ui.more, true)
    s.run_timers()
    assert(not s.ui.menu.shown and #s.calls == 0)
end)

t.test("arrow toggles the menu and a brief pointer gap preserves it", function()
    local s = launcher()
    focus(s.ui.handle, true)
    s.ui.more.click()
    assert(s.ui.menu.shown)
    focus(s.ui.handle, false)
    focus(s.ui.handle, true)
    s.run_timers()
    assert(s.ui.menu.shown)
    s.ui.more.click()
    assert(not s.ui.menu.shown)
    s.ui.more.click()
    focus(s.ui.handle, false)
    s.run_timers()
    assert(not s.ui.menu.shown and #s.calls == 0)
end)

t.test("help and settings switch and toggle without opening the forge", function()
    local s = launcher()
    local function select_entry(button)
        s.ui.more.click()
        assert(s.ui.menu.shown)
        button.click()
        assert(not s.ui.menu.shown)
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

t.test("right drag closes the menu and keeps both controls reachable at HUD scale", function()
    local s = launcher()
    local ui, handle = s.ui, s.ui.handle
    s.scale.x, s.scale.y = 1.5, 1.5
    focus(handle, true)
    ui.more.click()
    assert(handle:OnControl("secondary", true))
    assert(handle.hh_follower and not ui.menu.shown)
    assert(handle:OnControl("accept", true) and handle:OnControl("accept", false))
    handle:SetDragPosition(40, 35)
    assert(handle.pos.x == 100 and handle.pos.y == 105)
    focus(handle, false)
    handle:SetDragPosition(1500, 1200)
    assert(handle:OnControl("secondary", false))
    assert(not handle.hh_follower and #s.calls == 0)
    local world = handle:GetWorldPosition()
    assert(world.x + 46 * s.scale.x <= 800 and world.y + 16 * s.scale.y <= 600)
    ui.more.click()
    assert(ui.menu.pos.y < 0 and world.x + (ui.menu.pos.x + 64) * s.scale.x <= 800)
    ui.more.click()
    handle:StartDrag()
    handle:SetDragPosition(-1000, -1000)
    handle:EndDrag()
    world = handle:GetWorldPosition()
    assert(world.x >= 36 * s.scale.x and world.y >= 32 * s.scale.y)
    ui.more.click()
    assert(ui.menu.pos.y > 0 and world.x + (ui.menu.pos.x - 64) * s.scale.x >= 0)
end)

return t.count
