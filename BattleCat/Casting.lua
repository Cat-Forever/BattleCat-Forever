local _, BC = ...

-- One rule is shared by the nameplate preview and the native secure click.
-- The empty case deliberately leaves UseAction's normal targeting alone.
local aim = "[@mouseover,harm,nodead] mouseover; [@softenemy,harm,nodead] softenemy"
local before = ([=[
    if not control:GetAttribute("enabled") or button ~= "LeftButton" or not down then return end
    if self:GetEffectiveAttribute("type", button) ~= "action"
        or self:GetEffectiveAttribute("actionpage", button) ~= 1
        or self:GetEffectiveAttribute("unit", button) ~= nil
        or self:GetAttribute("*unit1") ~= nil
        or self:GetEffectiveAttribute("downbutton", button)
        or self:GetEffectiveAttribute("harmbutton", button)
        or self:GetAttribute("pressAndHoldAction") then return end
    if IsModifiedClick("FOCUSCAST") or IsModifiedClick("SELFCAST") then return end
    local slot = self:GetID()
    if not slot or slot <= 0 then return end
    local kind, id, subtype = GetActionInfo(slot)
    if kind ~= "spell" or not id or subtype == "assistedcombat" or subtype == "pet" then return end
    if id == 6603 or id == 75 or id == 5019 or id == 3018 or id == 2764
        or id == 2480 or id == 7918 or id == 7919 then return end
    if not IsSpellHarmful(id) or IsSpellHelpful(id) or IsPressHoldReleaseSpell(id) then return end
    local unit = SecureCmdOptionParse(%q)
    if unit == "mouseover" or unit == "softenemy" then
        self:SetAttribute("*unit1", unit)
        return nil, unit
    end
]=]):format(aim)

-- Wrapped_Click only invokes this when 'before' returned a message. Do not
-- remove another addon's unit if it changed while the original click ran.
local after = [[
    if self:GetAttribute("*unit1") == message then self:SetAttribute("*unit1", nil) end
]]

local header, wrapped = nil, {}
local active, pending, unavailable = false, false, false

-- Forever sets the native button ID to the current storage slot on each page
-- change. Resolve it on the press, not when installing the wrapper. No keybind,
-- macro, action slot or spell is created, and only the game handles the click.
local function connect()
    local page = GamepadMainActionBarFrame and GamepadMainActionBarFrame.PageUnit
    local util = GamepadActionBarBindingUtil
    if not (page and page.GetPageableActionBarsInIndexOrder and util and SecureHandlerWrapScript) then return false end
    local bars = page:GetPageableActionBarsInIndexOrder()
    if not bars or #bars == 0 then return false end
    if not header then header = CreateFrame("Frame", nil, UIParent, "SecureHandlerBaseTemplate") end
    local count = 0
    for _, bar in ipairs(bars) do
        for _, button in ipairs(bar.actionButtons) do
            if button:IsForbidden() then return false end
            local pos = button:GetGamepadPageUnitSlotID()
            if pos and util.IsBindablePageUnitSlotID(pos) then
                if not button:IsProtected() then return false end
                if not wrapped[button] then
                    SecureHandlerWrapScript(button, "OnClick", header, before, after)
                    wrapped[button] = true
                end
                count = count + 1
            end
        end
    end
    return count > 0
end

function BC.ApplyCasting()
    local want = BC.db.harmful and BC.db.free and BC.Gamepad()
    if InCombatLockdown() then
        pending = want ~= active
        return
    end
    pending, unavailable = false, false
    if want then
        local ok, connected = pcall(connect)
        unavailable = not (ok and connected)
    end
    -- A disabled header leaves installed wrappers inert. Unwrapping manually
    -- could instead remove a later wrapper that belongs to another addon.
    local enable = want and not unavailable
    if enable ~= active then
        header:SetAttribute("enabled", enable)
        active = enable
    end
end

function BC.CastingActive() return active end
function BC.CastPending() return pending end

function BC.PreviewUnit()
    if not active then return "softenemy" end
    local unit = SecureCmdOptionParse(aim)
    if unit == "mouseover" or unit == "softenemy" then return unit end
end

function BC.CastStatus()
    local L = BC.L
    if pending then return active and L.pendingOff or L.pendingOn end
    if unavailable then return L.noBars end
    if active then return L.castOn end
    if BC.db.harmful then return L.castNeedsPad end
    return L.castOff
end
