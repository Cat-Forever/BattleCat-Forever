local addonName, BC = ...
local events = CreateFrame("Frame")
local match = "SoftTargetMatchLocked"
local previous, pending, inWorld
local speeds = {normal = 1, fast = 2, fastest = 3}
local defaults = { free = true, preview = true, lock = true, spin = true, harmful = false, size = 46, offset = 22,
    speed = speeds.fast, partyMode = "off", solo = false, soloPreset = 2, double = true }
local bounds = { size = {16, 64}, offset = {-12, 80}, speed = {1, 3}, soloPreset = {1, #BC.soloSizes} }

local function normalize(key, value)
    if key == "partyMode" then return (value == "stick" or value == "dpad") and value or "off" end
    local range = bounds[key]
    if range and tonumber(value) then
        return math.min(range[2], math.max(range[1], math.floor(tonumber(value) + .5)))
    end
    if type(value) == "boolean" and not range then return value end
    return defaults[key]
end

function BC.Gamepad()
    return InputUtil.IsGamepadUIEnabled()
end

local function get(name)
    return C_CVar.GetCVar(name)
end

-- Forever's gamepad UI already enables SoftTargetEnemy and SoftTargetWithLocked.
-- Borrow just its temporary match switch. Never write a persistent client option,
-- remove the game's own override, or revert a value another addon supplied.
local function applyFree(want)
    pending = false
    if not BC.Gamepad() then
        -- Blizzard removes its entire temporary gamepad layer on transition.
        previous = nil
        return
    end
    local current = get(match)
    if not current then return end
    if current ~= "0" then previous = nil end
    local desired
    if want and current ~= "0" then desired = "0" end
    if not want then desired = previous end
    if not desired then return end
    if InCombatLockdown() then pending = true; return end
    local ok = pcall(C_CVar.SetTempCVar, match, desired)
    if ok and get(match) == desired then
        previous = want and current or nil
    end
end

function BC.Status()
    local L = BC.L
    if pending then return L.pending end
    if not BC.db.free then return L.off end
    if not BC.Gamepad() then return L.pad end
    if get("SoftTargetEnemy") == "0" or get("SoftTargetWithLocked") == "0" then return L.disabled end
    if get(match) ~= "0" then return L.conflict end
    return L.active
end

local function save(key, value, fromSettings)
    if key == "reset" then
        for k, v in pairs(defaults) do BC.db[k] = v end
    else
        BC.db[key] = normalize(key, value)
    end
    if key == "free" or key == "reset" then applyFree(BC.db.free) end
    if key == "harmful" or key == "free" or key == "reset" then BC.ApplyCasting() end
    if key == "speed" or key == "solo" or key == "soloPreset" or key == "reset" then BC.ApplyParty() end
    if key == "double" or key == "reset" then BC.ApplyDouble() end
    BC.RefreshMarkers(true)
    BC.RefreshPanel()
    if not fromSettings then BC.NotifyOptions(key) end
end
BC.Save = save

local function tell(msg)
    print("|cffffcd73Battle|rCat  " .. msg)
end

local function command(msg)
    local key, arg = msg:lower():match("^%s*(%S*)%s*(.-)%s*$")
    if key == "" and not InCombatLockdown() and BC.category then
        Settings.OpenToCategory(BC.category:GetID())
        return
    elseif key == "reset" then
        save(key)
    elseif key == "speed" and speeds[arg] then
        save(key, speeds[arg])
    elseif key == "solo" and tonumber(arg) then
        local preset
        for i, count in ipairs(BC.soloSizes) do
            if count == tonumber(arg) then preset = i; break end
        end
        if not preset then tell(BC.L.help); return end
        -- Apply the count and enable the preview in one layout pass.
        BC.db.soloPreset = preset
        save("solo", true)
        BC.NotifyOptions("soloPreset")
    elseif bounds[key] and tonumber(arg) then
        save(key, arg)
    elseif type(defaults[key]) == "boolean" and (arg == "on" or arg == "off") then
        save(key, arg == "on")
    elseif key ~= "status" then
        tell(BC.L.help)
        if key ~= "" then return end
    end
    local db = BC.db
    local function flag(v) return v and "|cff70ebc0ON|r" or "|cffaaaaaaOFF|r" end
    tell(BC.Status())
    tell(BC.CastStatus())
    tell(BC.L.double .. ":  " .. BC.DoubleStatus())
    tell(BC.L.party .. ":  " .. BC.PartyStatus() .. "   " .. BC.L.solo .. " (" .. BC.soloSizes[db.soloPreset] .. ") " .. flag(db.solo))
    tell(("free %s   preview %s   lock %s   spin %s   size %d   offset %d"):format(
        flag(db.free), flag(db.preview), flag(db.lock), flag(db.spin), db.size, db.offset))
end

-- A nameplate may still have its old unit for the duration of the removal event.
-- Collapse bursts of plate changes to a single pass on the following frame.
local queued, syncInput, party, layout
local function queue(input, repaint, roster)
    syncInput = syncInput or input
    party, layout = party or repaint, layout or roster
    if queued then return end
    queued = true
    C_Timer.After(0, function()
        local reconcile, draw, rebuild = syncInput, party, layout
        queued, syncInput, party, layout = false, false, false, false
        if not inWorld then return end
        if reconcile then
            applyFree(BC.db.free)
            BC.ApplyCasting()
            BC.ApplyParty()
            BC.ApplyDouble()
        elseif draw or rebuild then
            BC.RefreshParty(rebuild)
        end
        BC.RefreshMarkers()
        if reconcile then BC.RefreshPanel() end
    end)
end

local function init()
    local db = type(BattleCatSettings) == "table" and BattleCatSettings or {}
    -- Upgrade the old default once, but preserve custom sizes and future 32s.
    if not db.largeMarkersV1 and db.size == 32 then db.size = defaults.size end
    db.largeMarkersV1 = true
    -- Older versions saved Normal even when the slider was never touched.
    if not db.fastStickV1 and db.speed == speeds.normal then db.speed = defaults.speed end
    db.fastStickV1 = true
    for k in pairs(defaults) do db[k] = normalize(k, db[k]) end
    BattleCatSettings, BC.db = db, db
    if EventRegistry then
        local function editChanged() if db.solo then queue(false, true, true) end end
        EventRegistry:RegisterCallback("EditMode.Enter", editChanged, events)
        EventRegistry:RegisterCallback("EditMode.Exit", editChanged, events)
    end
    events:RegisterEvent("PLAYER_LOGIN")
    events:RegisterUnitEvent("UNIT_PORTRAIT_UPDATE", "player", "focus")
    SLASH_BATTLECAT1, SLASH_BATTLECAT2 = "/bcat", "/battlecat"
    SlashCmdList.BATTLECAT = command
    for _, name in ipairs({"PLAYER_ENTERING_WORLD", "PLAYER_LEAVING_WORLD", "PLAYER_LOGOUT",
        "INPUT_DEVICE_INTERFACE_TRANSITION", "GAME_PAD_ACTIVE_CHANGED", "CVAR_UPDATE", "PLAYER_REGEN_ENABLED",
        "GROUP_ROSTER_UPDATE", "PLAYER_ROLES_ASSIGNED", "EDIT_MODE_LAYOUTS_UPDATED", "PLAYER_FOCUS_CHANGED",
        "GAMEPAD_STANCE_BAR_OVERRIDE_CHANGED",
        "PLAYER_TARGET_CHANGED", "PLAYER_SOFT_ENEMY_CHANGED", "UPDATE_MOUSEOVER_UNIT", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED"}) do
        events:RegisterEvent(name)
    end
    for _, name in ipairs({"UNIT_HEALTH", "UNIT_FLAGS", "UNIT_FACTION"}) do
        events:RegisterUnitEvent(name, "target", "softenemy")
    end
    BC.RefreshMarkers(true)
end

events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", function(self, event, arg)
    if event == "ADDON_LOADED" and not BC.db then
        if arg ~= addonName then return end
        self:UnregisterEvent(event)
        init()
    elseif event == "PLAYER_LOGIN" or event == "ADDON_LOADED" then
        if event == "ADDON_LOADED" and not (arg and arg:match("^Blizzard_Settings")) then return end
        self:UnregisterEvent(event)
        BC.CreateOptions(defaults, bounds)
        if not BC.category then self:RegisterEvent("ADDON_LOADED") end
    elseif event == "PLAYER_LOGOUT" then
        inWorld = false
        BC.LeaveDouble()
        BC.LeaveParty()
        applyFree(false)
    elseif event == "PLAYER_LEAVING_WORLD" then
        inWorld = false
        BC.LeaveDouble()
        BC.LeaveParty()
        BC.Detach()
    elseif event == "PLAYER_ENTERING_WORLD" then
        inWorld = true
        queue(true)
    elseif event == "INPUT_DEVICE_INTERFACE_TRANSITION" or event == "GAME_PAD_ACTIVE_CHANGED"
        or event == "GAMEPAD_STANCE_BAR_OVERRIDE_CHANGED" then
        queue(true)
    elseif event == "PLAYER_REGEN_ENABLED" then
        if pending or BC.CastPending() or BC.PartyPending() or BC.DoublePending() then queue(true) end
    elseif event == "GROUP_ROSTER_UPDATE" or event == "PLAYER_ROLES_ASSIGNED" or event == "EDIT_MODE_LAYOUTS_UPDATED" then
        queue(false, true, true)
    elseif event == "PLAYER_TARGET_CHANGED" or event == "PLAYER_FOCUS_CHANGED" or event == "UNIT_PORTRAIT_UPDATE" then
        queue(false, true)
    elseif event == "UPDATE_MOUSEOVER_UNIT" then
        if inWorld and BC.CastingActive() then queue() end
    elseif event == "CVAR_UPDATE" then
        if arg == "GamepadSwapTargetModifiers" or arg == "GamePadEmulateShift" or arg == "GamePadEmulateAlt"
            or arg == "GamePadEmulateCtrl" then queue(true) end
        -- Do not enter a write loop with other targeting addons.
        if arg == match or arg == "SoftTargetEnemy" or arg == "SoftTargetWithLocked" then
            if arg == match and get(match) ~= "0" then previous = nil end
            BC.RefreshPanel()
        end
    elseif event == "NAME_PLATE_UNIT_REMOVED" then
        BC.Detach(arg)
        queue()
    elseif event == "UNIT_HEALTH" then
        -- Health ticks are frequent. Only death can invalidate an existing mark.
        if inWorld then
            local dead = UnitIsDeadOrGhost(arg)
            if not (issecretvalue and issecretvalue(dead)) and dead then queue() end
        end
    elseif inWorld then
        queue()
    end
end)
