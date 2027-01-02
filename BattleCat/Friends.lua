local _, BC = ...
local header, gate, watch, pending, pendingReset
local axis = "GamePadStickAxisButtons"
local speeds = { .2, .1, 1/15 }

-- Only the four plain slots on the top bar. Let the client choose the bar
-- first, so menus, LT/RT and LT+RT never need rebinding or forwarding.
-- The client sends release to the original owner, even after a mode change.
function BC.PartyButton(pos, stance)
    if pos > 4 then return "" end
    return ([=[
        if button == "LeftButton" then
            local key = "%s%d"
            if not down and control:GetAttribute(key) then
                control:SetAttribute(key, nil)
                return false
            elseif down and control:GetAttribute("mode") == "dpad"%s
                and (PlayerInGroup() or control:GetAttribute("solo")) then
                control:SetAttribute(key, true)
                if control:RunAttribute("move", %d) and SecureCmdOptionParse("[@target,help] yes") then
                    local slot = self:GetID()
                    local restore = 0
                    if slot > 0 and GetActionInfo(slot) == "flyout" then
                        -- TriggerSecureClick checks its cached flyout BEFORE the
                        -- secure click suffix. Present a native empty slot for
                        -- this click only. The attribute change after SetID
                        -- refreshes the cache; the post-wrapper restores both.
                        restore = slot
                        self:SetAttribute("bcSavedAction", self:GetAttribute("*action1"))
                        self:SetAttribute("*action1", 0)
                        self:SetID(0)
                    end
                    self:SetAttribute("*type-BattleCatClear", "target")
                    self:SetAttribute("*unit-BattleCatClear", "none")
                    return "BattleCatClear", restore
                end
                return false
            end
        end
    ]=]):format(stance and "form-nav-" or "nav-", pos, stance and ' and control:GetAttribute("plainForm")' or '', pos)
end

-- A living hard target wins, even if it replaced another friendly target
-- between two driver ticks. Only a successful hardware pick clears it.
local recipient = [[
    if not self:GetAttribute("mode") then return end
    if not PlayerInGroup() then
        if self:GetAttribute("solo") then return "player" end
        return
    end
    if SecureCmdOptionParse("[@target,help,nodead] target") then return "target" end
    if self:GetAttribute("focus") and SecureCmdOptionParse("[@focus,help] focus") then return "focus" end
    local u = self:GetAttribute("cursor")
    if u and SecureCmdOptionParse("[@" .. u .. ",help] yes") then return u end
]]

-- Physical button order in Forever: left=1, up=2, right=3, down=4.
-- D-pad wraps; the stick stops at the edge. Skip vanished members while the
-- roster cannot be rebuilt in combat. Dead friends remain eligible for rez.
local move = [[
    local dir = ...
    local kind = PlayerInGroup()
    local solo = self:GetAttribute("solo") and not kind
    if not kind and not solo then return end
    local pad = self:GetAttribute("mode") == "dpad"
    local side = dir == 1 or dir == 3
    local sign = dir <= 2 and -1 or 1
    local grid = solo and "solo-" or ""
    local cols = self:GetAttribute(grid .. "columns")
    local nextUnit, focus, restore
    local shortcut = side ~= (self:GetAttribute(grid .. "across") == true)
    -- A combat join can precede the first usable grid. Navigate existing
    -- tokens until the secure layout can be rebuilt after combat.
    if kind and kind ~= self:GetAttribute("roster") then
        local n = kind == "raid" and 40 or 5
        local row = self:GetAttribute("fallback-kind") == kind and self:GetAttribute("fallback-row") or 1
        for i = 1, n do
            row = row + sign
            if row < 1 then row = n elseif row > n then row = 1 end
            local u = kind == "raid" and "raid" .. row or (row == 1 and "player" or "party" .. (row - 1))
            if SecureCmdOptionParse("[@" .. u .. ",help] yes") then
                self:SetAttribute("fallback-kind", kind)
                self:SetAttribute("fallback-row", row)
                nextUnit = u
                break
            end
        end
    elseif solo and self:GetAttribute("solo-party") and shortcut then
        -- Simulate self and focus on slots 1 and 2. The actual recipient
        -- stays player and the live party cursor is never touched.
        if not pad then return end
        if sign > 0 then
            nextUnit = 1
        elseif self:GetAttribute("solo-return") then
            nextUnit = self:GetAttribute("solo-return")
        else
            restore = self:GetAttribute("solo-cursor")
            nextUnit = 2
        end
    elseif solo and cols == 1 and side then
        return
    elseif not solo and cols == 1 and shortcut then
        if not pad then return end
        if sign > 0 then
            nextUnit = self:GetAttribute("me")
        elseif SecureCmdOptionParse("[@focus,help] yes") then
            focus = not self:GetAttribute("focus")
            nextUnit = self:GetAttribute("cursor")
        else
            nextUnit = self:GetAttribute("fallback")
        end
    else
        local u = self:GetAttribute(grid .. "cursor")
        local col, row = self:GetAttribute(grid .. "col-" .. u), self:GetAttribute(grid .. "row-" .. u)
        if not col or not row then return end
        local horizontal = side and cols > 1
        local n = horizontal and cols or self:GetAttribute(grid .. "height-" .. col)
        local index = horizontal and col or row
        for i = 1, n do
            index = index + sign
            if index < 1 or index > n then
                if not pad then return end
                index = index < 1 and n or 1
            end
            local c = horizontal and index or col
            local r = horizontal and min(row, self:GetAttribute(grid .. "height-" .. c)) or index
            local cell = self:GetAttribute(grid .. "cell-" .. c .. "-" .. r)
            if solo or SecureCmdOptionParse("[@" .. cell .. ",help] yes") then
                nextUnit = cell
                break
            end
        end
    end
    if nextUnit and (solo or focus or SecureCmdOptionParse("[@" .. nextUnit .. ",help] yes")) then
        if solo then
            self:SetAttribute("solo-return", restore)
        else
            self:SetAttribute("focus", focus)
        end
        self:SetAttribute(grid .. "cursor", nextUnit)
        self:CallMethod("Paint")
        return true
    end
]]

-- Bind only the two horizontal slots on the physical RB layer. The native
-- LB bar, its raid cursor, and the rest of RB remain entirely Blizzard's.
local chords = [[
    if not PlayerInGroup() and not self:GetFrameRef("owner"):GetAttribute("solo") then return end
    for _, p in ipairs(newtable("", self:GetAttribute("modifier"))) do
        self:SetBindingClick(true, p .. "PADDLEFT",  "BattleCatPartySwitch", "LeftButton")
        self:SetBindingClick(true, p .. "PADDRIGHT", "BattleCatPartySwitch", "RightButton")
    end
]]
local toggle = [[
    if not down then return end
    local h = self:GetFrameRef("owner")
    if not PlayerInGroup() and not h:GetAttribute("solo") then return end
    h:CallMethod("ConsumeShoulder")
    h:RunAttribute("sync", button == "LeftButton" and "dpad" or "stick")
]]

-- Choice and cursor belong to one group or practice session, never to the
-- account. Use the same boundary check for combat transitions, roster
-- rebuilds and a button pressed before the membership driver catches up.
local sync = [[
    local request = ...
    local grouped = PlayerInGroup()
    local session = grouped and "group" or self:GetAttribute("testing") and "test" or nil
    if session ~= self:GetAttribute("session") then
        self:SetAttribute("session", session)
        self:SetAttribute("choice", nil)
        self:SetAttribute("focus", nil)
        self:SetAttribute("fallback-kind", nil)
        self:SetAttribute("fallback-row", nil)
        self:SetAttribute("solo-return", nil)
        self:SetAttribute("solo-cursor", 1)
        if not grouped then
            -- In combat the old grid may outlive the team. Don't reuse it
            -- if another team forms before the next out-of-combat rebuild.
            self:SetAttribute("roster", nil)
            self:SetAttribute("cursor", "player")
        end
    end
    local enabled = self:GetAttribute("pad") and (grouped or self:GetAttribute("solo"))
    local g = self:GetFrameRef("gate")
    if enabled then g:Show() else g:Hide() end
    if request and enabled then
        if self:GetAttribute("choice") == request then request = nil end
        self:SetAttribute("choice", request)
    end
    local mode = enabled and self:GetAttribute("choice") or nil
    if mode == self:GetAttribute("mode") then return end
    self:ClearBindings()
    if mode == "stick" then
        for _, prefix in ipairs(newtable("", "SHIFT-", "CTRL-", "ALT-", "CTRL-SHIFT-", "ALT-SHIFT-", "ALT-CTRL-", "ALT-CTRL-SHIFT-")) do
            self:SetBindingClick(true, prefix .. "PADRSTICKLEFT", "BattleCatPartyStep", "LeftButton")
            self:SetBindingClick(true, prefix .. "PADRSTICKUP", "BattleCatPartyStep", "MiddleButton")
            self:SetBindingClick(true, prefix .. "PADRSTICKRIGHT", "BattleCatPartyStep", "RightButton")
            self:SetBindingClick(true, prefix .. "PADRSTICKDOWN", "BattleCatPartyStep", "Button4")
        end
    end
    self:SetAttribute("solo-return", nil)
    if not mode then self:SetAttribute("focus", nil) end
    self:SetAttribute("held", 0)
    self:SetAttribute("stickElapsed", nil)
    self:SetAttribute("mode", mode)
    self:SetAttribute("retime", true)
    self:SetAttribute("state-pulse", 0)
]]
-- The secure stick button has exactly one possible action: clear a
-- friendly lock. Decline that action for releases, invalid moves and foes.
local flick = [[
    if not down or control:GetAttribute("mode") ~= "stick" then return false end
    local dir = button == "LeftButton" and 1 or button == "MiddleButton" and 2 or button == "RightButton" and 3 or 4
    control:SetAttribute("held", 0)
    if control:RunAttribute("move", dir) and SecureCmdOptionParse("[@target,help] yes") then
        return nil, true
    end
    return false
]]

-- Only a secure driver tick can adjust the shared interval. Normal never
-- changes it. When accelerating, restore the previous value only if still ours.
-- Leave state-pulse at 1 when idle so the callback does not run every tick.
local pulse = [[
    if newstate ~= 1 then return end
    local on = self:GetAttribute("mode") == "stick"
    local double = self:GetAttribute("double") and self:GetAttribute("state-battle") == 1
    if self:GetAttribute("retime") then
        self:SetAttribute("retime", nil)
        local rate = on and self:GetAttribute("interval") or 0.2
        if double then rate = 0.05 end
        local driver = self:GetFrameRef("clock")
        local current = driver:GetAttribute("updatetime") or 0.2
        local mine = self:GetAttribute("borrowed")
        if mine and mine ~= current then
            self:SetAttribute("borrowed", nil)
            self:SetAttribute("original", nil)
        elseif mine ~= rate then
            local original = self:GetAttribute("original") or current
            if rate < 0.2 and rate < original then
                self:SetAttribute("original", original)
                self:SetAttribute("borrowed", rate)
                driver:SetAttribute("updatetime", rate)
            elseif mine then
                driver:SetAttribute("updatetime", original)
                self:SetAttribute("original", nil)
                self:SetAttribute("borrowed", nil)
            end
        end
    end
    if not on and not double then return end
    self:SetAttribute("state-pulse", 0)
    if double then
        self:RunAttribute("sampleDouble")
        if not on then return end
        -- Share the faster combat clock without speeding up stick repeats.
        local elapsed = (self:GetAttribute("stickElapsed") or 0) + 0.05
        local interval = self:GetAttribute("interval")
        if elapsed + 0.0001 < interval then
            self:SetAttribute("stickElapsed", elapsed)
            return
        end
        self:SetAttribute("stickElapsed", elapsed - interval)
    end
    local state = GetGamePadState()
    local stick = state and state.sticks and state.sticks[self:GetAttribute("right")]
    local x, y = stick and stick.x or 0, stick and stick.y or 0
    -- A held-stick repeat is not a fresh hardware press. Never use it to
    -- change a newly locked friend or advance the cursor behind that lock.
    if x*x + y*y < 0.2 or SecureCmdOptionParse("[@target,help,nodead] yes") then
        self:SetAttribute("held", 0)
        return
    end
    local held = self:GetAttribute("held") + 1
    self:SetAttribute("held", held)
    if held < self:GetAttribute("delay") then return end
    if abs(y) * 2 >= abs(x) then self:RunAttribute("move", y > 0 and 2 or 4) end
    if abs(x) * 2 >= abs(y) then self:RunAttribute("move", x < 0 and 1 or 3) end
]]

-- A native flyout closes on any button down. Removing a temporary override
-- can read back as 0 while stick tilts still dismiss the flyout. Explicitly
-- write both transitions, keeping the original across a failed exit or reload.
local function writeAxis(value)
    local ok, accepted = pcall(C_CVar.SetCVar, axis, value)
    return ok and accepted ~= false and C_CVar.GetCVar(axis) == value
end

local function restoreAxis()
    local saved = BC.db.stickAxisSaved
    if not saved then return end
    local current = C_CVar.GetCVar(axis)
    if current and (current ~= "1" or writeAxis(saved)) then
        BC.db.stickAxisSaved = nil
    else
        pending = true -- PLAYER_REGEN_ENABLED will reconcile even with mode off.
    end
end

local function setStick(enabled)
    watch:SetShown(enabled)
    if not enabled then return restoreAxis() end
    local value = C_CVar.GetCVar(axis)
    if value and value ~= "1" then
        if writeAxis("1") then BC.db.stickAxisSaved = value else pending = true end
    end
end

-- Forever dispatches physical sticks, then Movement, then Camera. Wait until
-- movement has propagated before catching the camera event for this frame.
local function cameraFilter()
    local pass, stop = CreateFrame("Frame", nil, UIParent), CreateFrame("Frame", nil, UIParent)
    for _, f in ipairs({pass, stop}) do
        f:Hide()
        f:SetAllPoints(UIParent)
        f:EnableGamePadStick(true)
        f:SetPropagateKeyboardInput(f == pass)
    end
    pass:SetFrameStrata("BACKGROUND")
    stop:SetFrameStrata("TOOLTIP")
    local moving, waiting
    local function release()
        moving, waiting = nil, nil
        stop:Hide()
    end
    pass:SetScript("OnUpdate", release)
    pass:SetScript("OnHide", release)
    pass:SetScript("OnGamePadStick", function(_, name, x, y, magnitude)
        if name == "Left" then moving = true
        elseif name == "Right" and (magnitude or x*x + y*y) > 0 then
            if moving then waiting = true else stop:Show() end
        elseif name == "Movement" and waiting then stop:Show() end
    end)
    stop:SetScript("OnGamePadStick", function(_, name) if name == "Camera" then release() end end)
    return pass
end

function BC.PartyUnit()
    if not header or not header:GetAttribute("mode") then return end
    if BC.SoloSlot(header) then return "player" end
    if not IsInGroup() then return end
    if SecureCmdOptionParse("[@target,help,nodead] target") then return "target" end
    if header:GetAttribute("focus") and SecureCmdOptionParse("[@focus,help] focus") then return "focus" end
    local u = header:GetAttribute("cursor")
    if u and SecureCmdOptionParse("[@" .. u .. ",help] yes") then return u end
end

local function paint()
    BC.DrawParty(BC.Gamepad() and header or nil, BC.PartyUnit())
end

local function shoulderGate(bar)
    local g = CreateFrame("Frame", nil, bar, "SecureHandlerShowHideTemplate")
    g:Hide()
    SecureHandlerSetFrameRef(g, "owner", header)
    SecureHandlerSetFrameRef(header, "gate", g)
    g:SetAttribute("_onshow", chords)
    g:SetAttribute("_onhide", [[ self:ClearBindings() ]])
    return g
end

local function build(h, rb)
    header = h
    -- Some hybrid ranks are classified as damage spells by the client.
    -- Only make exceptions for direct casts with a party mode active.
    for _, id in ipairs({
        527, 988,                         -- Dispel Magic
        20473, 20929, 20930, 1311606,     -- Holy Shock
        47540, 402174, 1240720, 1316991, 1316993, 1316995, -- Penance
        437138, 1237948, 1237949, 1237950, 1237951,        -- Revive
    }) do header:SetAttribute("assist-" .. id, true) end
    header.Paint = paint
    header.ConsumeShoulder = function() GamepadTargetLogic:ConsumeModifier() end
    header:SetAttribute("recipient", recipient)
    header:SetAttribute("move", move)
    header:SetAttribute("sync", sync)
    header:SetAttribute("state-pulse", 1)
    header:SetAttribute("_onstate-pulse", pulse)
    watch = cameraFilter()
    gate = shoulderGate(rb)
    local button = CreateFrame("Button", "BattleCatPartySwitch", UIParent, "SecureHandlerClickTemplate")
    button:SetPoint("TOPRIGHT", UIParent, "TOPLEFT", -10, 0)
    button:RegisterForClicks("AnyDown")
    SecureHandlerSetFrameRef(button, "owner", header)
    button:SetAttribute("_onclick", toggle)
    local step = CreateFrame("Button", "BattleCatPartyStep", UIParent, "SecureActionButtonTemplate")
    step:SetPoint("TOPRIGHT", UIParent, "TOPLEFT", -10, 0)
    step:RegisterForClicks("AnyDown")
    step:SetAttribute("useOnKeyDown", true)
    step:SetAttribute("type", "target")
    step:SetAttribute("unit", "none")
    SecureHandlerWrapScript(step, "OnClick", header, flick, [[ control:CallMethod("Paint") ]])
    header:HookScript("OnAttributeChanged", function(_, key, value)
        if key ~= "mode" then return BC.PartyPress(key, value) end
        setStick(value == "stick")
        paint()
    end)
    header:SetAttribute("_onstate-membership", [[ self:RunAttribute("sync") ]])
    header:SetAttribute("_onstate-friend", [[
        if self:GetAttribute("mode") then self:CallMethod("Paint") end
    ]])
    SecureHandlerSetFrameRef(header, "clock", SecureStateDriverManager)
    RegisterStateDriver(header, "membership", "[group] 1; 0")
    RegisterStateDriver(header, "friend", "[@target,help,nodead] 1; 0")
    RegisterStateDriver(header, "pulse", "1")
    if GroupTargeting and GroupTargeting.RegisterGroupTargetingStateChanged then
        GroupTargeting:RegisterGroupTargetingStateChanged(paint, header)
    end
end

function BC.PartyPending() return pending end
function BC.PartyStatus()
    local mode = header and header:GetAttribute("mode")
    local unit = BC.PartyUnit()
    local label = mode and BC.L[mode]
    local status = label and (label .. " · " .. (unit or "—")) or BC.L.castOff
    if BC.Gamepad() and not header then status = BC.L.noBars end
    return status .. "  /  " .. BC.L.speeds[BC.db.speed] .. (pending and " …" or "")
end

local function syncParty()
    -- Edit mode, a device switch or a preview resize can temporarily hide
    -- the test without ending it. Only its setting determines its lifetime.
    header:SetAttribute("testing", BC.db.solo)
    if pendingReset then
        header:SetAttribute("choice", nil)
        pendingReset = nil
    end
    header:Execute([[ self:RunAttribute("sync") ]])
end

function BC.RefreshParty(roster)
    if not header or not BC.Gamepad() then return end
    if roster then
        if InCombatLockdown() then
            pending = true
        else
            BC.SetupSolo(header)
            BC.SyncRoster(header)
            syncParty()
        end
    end
    paint()
end

local function configureGate(g, bar)
    local modifier
    for _, key in ipairs({"Shift", "Ctrl", "Alt"}) do
        if C_CVar.GetCVar("GamePadEmulate" .. key) == "PADRSHOULDER" then modifier = key:upper() .. "-"; break end
    end
    if g:GetParent() ~= bar then g:Hide(); g:SetParent(bar) end
    if g:GetAttribute("modifier") ~= modifier then g:Hide(); g:SetAttribute("modifier", modifier) end
end

function BC.ApplyParty(reset)
    if reset then pendingReset = true end
    local pad = BC.Gamepad()
    if InCombatLockdown() then
        pending = true
        if header then setStick(pad and header:GetAttribute("mode") == "stick"); paint() end
        return
    end
    pending = false
    -- Also recover before building the bars, e.g. logging in on keyboard.
    if not header or header:GetAttribute("mode") ~= "stick" then restoreAxis() end
    if pad then
        local page = GamepadMainActionBarFrame and GamepadMainActionBarFrame.PageUnit
        local bars = page and page.actionBars
        if not (bars and bars.topBar and GamepadTargetLogic and SecureStateDriverManager) then return end
        local rb = bars.hostileTargetingBar
        if C_CVar.GetCVar("GamepadSwapTargetModifiers") == "1" then rb = bars.friendlyTargetingBar end
        if not rb or rb:IsForbidden() then return end
        if not header then
            local h = BC.ConnectActions()
            if not h then return end
            build(h, rb)
        end
        configureGate(gate, rb)
        local form = bars.stanceBar
        local plain = form and form:GetParent() == page.TopCenteredAnchor
        header:SetAttribute("plainForm", plain)
        BC.CreatePartyView(bars.topBar, rb, form, plain)
        BC.SetupSolo(header)
        BC.SyncRoster(header)
        local state = C_GamePad.GetDeviceMappedState()
        local right = 2
        for i = 1, state and state.stickCount or 0 do
            if C_GamePad.StickIndexToConfigName(i - 1) == "Right" then right = i; break end
        end
        header:SetAttribute("right", right)
        header:SetAttribute("interval", speeds[BC.db.speed])
        header:SetAttribute("delay", BC.db.speed + 1)
    end
    if not header then return end
    if not pad then BC.HideSolo(header) end
    header:SetAttribute("pad", pad)
    syncParty()
    if header:GetAttribute("mode") == "stick" then
        header:SetAttribute("retime", true)
        header:SetAttribute("state-pulse", 0)
        setStick(true)
    end
    paint()
end

function BC.LeaveParty()
    if not header then return restoreAxis() end
    if not InCombatLockdown() then BC.HideSolo(header) end
    setStick(false)
    BC.DrawParty(nil)
end
