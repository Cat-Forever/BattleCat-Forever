local _, BC = ...

-- One rule is shared by the nameplate preview and the native secure click.
-- The empty case deliberately leaves UseAction's normal targeting alone.
local aim = "[@mouseover,harm,nodead] mouseover; [@softenemy,harm,nodead] softenemy"
local before = ([=[
    if button ~= "LeftButton" or not down then return end
    local enemy, party = %s, control:GetAttribute("mode")
    if not enemy and not party then return end
    if self:GetEffectiveAttribute("type", button) ~= "action"
        or self:GetEffectiveAttribute("actionpage", button) ~= 1
        or self:GetEffectiveAttribute("unit", button) ~= nil
        or self:GetAttribute("*unit1") ~= nil
        or self:GetEffectiveAttribute("downbutton", button)
        or self:GetEffectiveAttribute("harmbutton", button) or self:GetEffectiveAttribute("helpbutton", button)
        or self:GetAttribute("pressAndHoldAction") then return end
    if IsModifiedClick("FOCUSCAST") or IsModifiedClick("SELFCAST") then return end
    local slot = self:GetID()
    if not slot or slot <= 0 then return end
    local kind, id, subtype = GetActionInfo(slot)
    if kind ~= "spell" or not id or subtype == "assistedcombat" or subtype == "pet" then return end
    if id == 6603 or id == 75 or id == 5019 or id == 3018 or id == 2764
        or id == 2480 or id == 7918 or id == 7919 then return end
    if IsPressHoldReleaseSpell(id) then return end
    local unit
    if IsSpellHelpful(id) or (party and control:GetAttribute("assist-" .. id)) then
        if party then unit = control:RunAttribute("recipient") end
    elseif enemy and IsSpellHarmful(id) then
        unit = SecureCmdOptionParse(%q)
        if unit ~= "mouseover" and unit ~= "softenemy" then return end
    end
    if unit then
        self:SetAttribute("*unit1", unit)
        return nil, unit
    end
]=])

-- Wrapped_Click only invokes this when 'before' returned a message. Do not
-- remove another addon's unit if it changed while the original click ran.
local after = [[
    if button == "BattleCatClear" then
        if message ~= 0 then
            self:SetID(message)
            self:SetAttribute("*action1", self:GetAttribute("bcSavedAction"))
            self:SetAttribute("bcSavedAction", nil)
        end
        self:SetAttribute("*type-BattleCatClear", nil)
        self:SetAttribute("*unit-BattleCatClear", nil)
        control:CallMethod("Paint")
    elseif self:GetAttribute("*unit1") == message then self:SetAttribute("*unit1", nil) end
]]

local header, wrapped = nil, {}
local active, pending, unavailable = false, false, false

local function wrap(button, pos, stance)
    if wrapped[button] then return true end
    if button:IsForbidden() or not button:IsProtected() then return false end
    local nav = BC.PartyButton and BC.PartyButton(pos, stance) or ""
    local cast = before:format(stance and "false" or 'control:GetAttribute("enabled")', aim)
    SecureHandlerWrapScript(button, "OnClick", header, nav .. cast, after)
    wrapped[button] = true
    return true
end

-- Forever sets the native button ID to the current storage slot on each page
-- change. Both selectors use this one wrapper; only the game casts the spell.
local function connect()
    local page = GamepadMainActionBarFrame and GamepadMainActionBarFrame.PageUnit
    local util = GamepadActionBarBindingUtil
    if not (page and page.GetPageableActionBarsInIndexOrder and util and SecureHandlerWrapScript) then return false end
    local bars = page:GetPageableActionBarsInIndexOrder()
    if not bars or #bars == 0 then return false end
    if not header then header = CreateFrame("Frame", nil, UIParent, "SecureHandlerStateTemplate") end
    local count = 0
    for _, bar in ipairs(bars) do
        for _, button in ipairs(bar.actionButtons) do
            if button:IsForbidden() then return false end
            local pos = button:GetGamepadPageUnitSlotID()
            if pos and util.IsBindablePageUnitSlotID(pos) then
                if not wrap(button, pos) then return false end
                count = count + 1
            end
        end
    end
    -- A form can replace a standard bar. It has storage IDs, but no page
    -- positions; keep the existing harmful rule limited to pageable bars.
    local stance = page.actionBars and page.actionBars.stanceBar
    if BC.PartyButton and stance then
        for i, button in ipairs(stance.actionButtons) do wrap(button, i, true) end
    end
    if count > 0 then return header end
end

function BC.ConnectActions()
    if InCombatLockdown() then return end
    local ok, connected = pcall(connect)
    if ok then return connected end
end

function BC.ApplyCasting()
    local want = BC.db.harmful and BC.db.free and BC.Gamepad()
    if InCombatLockdown() then
        pending = want ~= active
        return
    end
    pending, unavailable = false, false
    if want then unavailable = not BC.ConnectActions() end
    -- Only disarm the enemy rule. The same wrapper may still handle heals.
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
