local Widget = require("widgets/widget")
local HH_UTILS = require("utils/hh_utils")

local MENU_WIDTH = 128
local ROW_HEIGHT = 32
local BUTTON_TINT = { 0.16, 0.12, 0.08, 0.90 }

local function makeButton(parent, x, y, width, height)
    return HH_UTILS:HHCreateImageButton(parent, "images/global.xml", "square.tex",
        Vector3(x, y, 0), width / 64, height / 64, BUTTON_TINT)
end

local function clamp(value, low, high)
    return math.max(low, math.min(value, high))
end

local function opensBelow(y, scale, height)
    return y + (20 + 2 * ROW_HEIGHT) * scale > height
end

local HH_LAUNCHER = Class(Widget, function(self, owner, help_ui, settings_ui)
    Widget._ctor(self, "hh_launcher")
    self.root = self:AddChild(Widget("ROOT"))
    self.root:SetHAnchor(ANCHOR_LEFT)
    self.root:SetVAnchor(ANCHOR_BOTTOM)
    self.root:SetScaleMode(SCALEMODE_PROPORTIONAL)
    self.handle = self.root:AddChild(Widget("launcher_handle"))
    self.handle:SetPosition(80, 95)

    self.button = makeButton(self.handle, 0, 0, 36, 32)
    local tool = HH_UTILS:HHCreateImageUi(self.button, "images/crafting_menu_icons.xml", "filter_tool.tex",
        Vector3(0, 0, 0), 26, 26)
    tool:SetClickable(false)
    local label = HH_UTILS:HHCreateTextUi(self.button, Vector3(0, -24, 0),
        HH_UTILS:GetLanguageByKey("ui", "launcher_label"), nil, 16)
    label:SetClickable(false)

    self.more = makeButton(self.handle, 33, 0, 26, 32)
    self.arrow = HH_UTILS:HHCreateImageUi(self.more, "images/ui.xml", "arrow2_up.tex", Vector3(0, 0, 0), 15, 12)
    self.arrow:SetClickable(false)
    self.menu = self.handle:AddChild(Widget("launcher_menu"))
    self.menu:Hide()

    self.button:SetOnClick(function()
        self:CloseMenu()
        HH_UTILS:HHKillChild(help_ui, "hh_main")
        if settings_ui.hh_main_ui then settings_ui:CreateMainUi() end
        SendModRPCToServer(MOD_RPC["hh_rpc"]["hh_ui_container"])
    end)
    self.more:SetOnClick(function()
        if self.menu.shown then
            self:CloseMenu()
        else
            self:OpenMenu()
        end
    end)

    local function addEntry(y, section, action)
        local button = makeButton(self.menu, 0, y, MENU_WIDTH, ROW_HEIGHT)
        local text = HH_UTILS:HHCreateTextUi(button, Vector3(0, 0, 0),
            HH_UTILS:GetLanguageByKey(section, "open_label"), nil, 18)
        text:SetClickable(false)
        button:SetOnClick(function()
            self:CloseMenu()
            action()
        end)
    end
    addEntry(ROW_HEIGHT / 2, "help_ui", function()
        if settings_ui.hh_main_ui then settings_ui:CreateMainUi() end
        if help_ui.hh_main then
            HH_UTILS:HHKillChild(help_ui, "hh_main")
        else
            help_ui:CreateMainUi()
        end
    end)
    addEntry(-ROW_HEIGHT / 2, "hover_config", function()
        HH_UTILS:HHKillChild(help_ui, "hh_main")
        settings_ui:CreateMainUi()
    end)

    self.handle.OnGainFocus = function() self:CancelHide() end
    self.handle.OnLoseFocus = function()
        if self.menu.shown and not self.hide_task then
            self.hide_task = self.inst:DoTaskInTime(0.3, function()
                self.hide_task = nil
                if not self.handle.focus then self:CloseMenu() end
            end)
        end
    end

    HH_UTILS:MakeUiCanMove(self.handle)
    local onControl = self.handle.OnControl
    self.handle.OnControl = function(handle, control, down)
        if control == CONTROL_SECONDARY and (handle.focus or handle.hh_follower) then
            if down then
                self:CloseMenu()
                handle:StartDrag()
            else
                handle:EndDrag()
            end
            return true
        end
        if handle.hh_follower and control == CONTROL_ACCEPT then return true end
        return onControl(handle, control, down)
    end
    self.handle.SetDragPosition = function(handle, x, y)
        -- StartDrag supplies a vector initially, then screen pixels on mouse moves.
        if type(x) ~= "number" then x, y = x.x, x.y end
        self:MoveHandle(x - handle.m_startpos.x, y - handle.m_startpos.y)
    end
    self.inst:ListenForEvent("onremove", function() self.handle:EndDrag() end)
end)

function HH_LAUNCHER:CancelHide()
    if self.hide_task then
        self.hide_task:Cancel()
        self.hide_task = nil
    end
end

function HH_LAUNCHER:CloseMenu()
    self:CancelHide()
    self.menu:Hide()
    self.menu:ClearFocus()
    self.arrow:SetRotation(self.menu_below and 180 or 0)
end

function HH_LAUNCHER:MoveHandle(dx, dy)
    local width, height = TheSim:GetScreenSize()
    local origin = self.root:GetWorldPosition()
    local scale = self.handle:GetWorldScale()
    local start = self.handle.p_startpos
    -- Leave room for the name below the icon and the disclosure button to its right.
    local x = clamp(origin.x + start.x * scale.x + dx, 38 * scale.x, width - 48 * scale.x)
    local y = clamp(origin.y + start.y * scale.y + dy, 36 * scale.y, height - 18 * scale.y)
    self.handle:SetPosition((x - origin.x) / scale.x, (y - origin.y) / scale.y)
    self.menu_below = opensBelow(y, scale.y, height)
    self.arrow:SetRotation(self.menu_below and 180 or 0)
end

function HH_LAUNCHER:OpenMenu()
    self:CancelHide()
    local width, height = TheSim:GetScreenSize()
    local world = self.handle:GetWorldPosition()
    local scale = self.handle:GetWorldScale()
    local half = MENU_WIDTH / 2
    local x = clamp(33, half - world.x / scale.x + 2, (width - world.x) / scale.x - half - 2)
    self.menu_below = opensBelow(world.y, scale.y, height)
    local y = self.menu_below and -36 - ROW_HEIGHT or 18 + ROW_HEIGHT
    self.menu:SetPosition(x, y)
    self.menu:Show()
    self.arrow:SetRotation(self.menu_below and 0 or 180)
end

return HH_LAUNCHER
