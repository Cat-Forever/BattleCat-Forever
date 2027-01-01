local _, BC = ...

-- Page 3 is storage, not a second spell database. Keep the mirrors out of
-- pageableActionBarsIndexOrder: Blizzard must never repage or renumber them.
local names = {"leftBar", "rightBar"}
local triggers = {GAMEPAD_TRIGGER_LEFT or "PADLTRIGGER", GAMEPAD_TRIGGER_RIGHT or "PADRTRIGGER"}
local header, driver, hud, editor, current, pending, conflict, failed
local pressed, started, tapped, released, selected, waitUp
local window = .32

-- Combat uses Friends' secure tick, not insecure input callbacks or permanent
-- overrides. At 50 ms a short press and the following gap each get 7 samples.
local battle = [[
    if not self:GetAttribute("double") then return end
    self:SetAttribute("doubleSide", nil)
    self:SetAttribute("tapHeld", nil)
    self:SetAttribute("tapReady", nil)
    self:SetAttribute("tapBlocked", true)
    self:SetAttribute("stickElapsed", nil)
    self:SetAttribute("retime", true)
    self:SetAttribute("state-pulse", 0)
]]
local sample = [[
    local pad = GetGamePadState()
    local keys = pad and pad.buttons
    local l = keys and keys[self:GetAttribute("trigger1")]
    local r = keys and keys[self:GetAttribute("trigger2")]
    local side = l and 1 or r and 2
    local invalid = not keys or l == nil or r == nil or (l and r)
        or keys[self:GetAttribute("lb")] or keys[self:GetAttribute("rb")]
        or not self:GetFrameRef("doubleHUD"):IsVisible()
        or self:GetFrameRef("firstLT"):GetID() ~= self:GetAttribute("firstSlot")
    local held = self:GetAttribute("tapHeld")
    local ready = self:GetAttribute("tapReady")
    local ticks = self:GetAttribute("tapTicks") or 0
    if invalid or self:GetAttribute("tapBlocked") or (held and side and held ~= side) then
        self:SetAttribute("tapBlocked", invalid or side or nil)
        self:SetAttribute("doubleSide", nil)
        self:SetAttribute("tapHeld", nil)
        self:SetAttribute("tapReady", nil)
    elseif side and not held then
        self:SetAttribute("tapHeld", side)
        self:SetAttribute("doubleSide", ready == side and side or nil)
        self:SetAttribute("tapReady", nil)
        self:SetAttribute("tapTicks", 0)
    elseif not side and held then
        self:SetAttribute("tapReady", not self:GetAttribute("doubleSide") and ticks < 7 and held or nil)
        self:SetAttribute("tapHeld", nil)
        self:SetAttribute("doubleSide", nil)
        self:SetAttribute("tapTicks", 0)
    elseif (held or ready) and ticks < 7 then
        self:SetAttribute("tapTicks", ticks + 1)
        if ticks == 6 then self:SetAttribute("tapReady", nil) end
    end
]]

-- The native secure click computes its action from GetID(), not from the
-- "action" attribute. Redirect only for the duration of this hardware click.
-- Install outside the targeting wrapper so it also sees the actual spell.
local route = [[
    if button ~= "LeftButton" then return end
    local original = self:GetID()
    if not down then
        local owner = self:GetAttribute("bcDoubleOwner")
        if not owner then return end
        self:SetAttribute("bcDoubleOwner", nil)
        if owner == 0 then return false end
        self:SetID(owner)
        return nil, original
    end
    if not control:GetAttribute("double") or original ~= %d then return end
    if control:GetAttribute("state-battle") == 1 then
        control:RunAttribute("sampleDouble")
        control:SetAttribute("tapTicks", 7)
    end
    if control:GetAttribute("doubleSide") ~= %d then
        control:SetAttribute("tapUsed", true)
        return
    end
    local slot = %d
    local kind, id = GetActionInfo(slot)
    -- Flyouts dispatch from cached button state, not CalculateAction. Never
    -- open a different menu or initiate a hold we cannot safely release.
    if not kind or kind == "flyout" or GetActionInfo(original) == "flyout"
        or self:GetAttribute("pressAndHoldAction") or (kind == "spell" and id and IsPressHoldReleaseSpell(id)) then
        self:SetAttribute("bcDoubleOwner", 0)
        return false
    end
    self:SetAttribute("bcDoubleOwner", slot)
    self:SetID(slot)
    return nil, original
]]
local restore = [[ self:SetID(message) ]]

-- No ActionButton templates here. Instantiating them registers our buttons in
-- Blizzard's shared action event tables, including during spellbook transitions.
-- The pictures have no bindings, focus callbacks or protected action scripts.
-- Match Blizzard_GamepadActionBars/ActionBarStyles: the expanded cross is
-- not a uniform scale. Keep the prompt, border padding and masks unscaled.
local offsets = {{-92,0}, {-58,17}, {-24,0}, {-58,-17}, {25,0}, {55,18}, {85,0}, {55,-18}}
local expandedOffsets = {{-119,0}, {-75,23}, {-31,0}, {-75,-23}, {32,0}, {70,23}, {108,0}, {70,-23}}
local function layoutCell(cell, bar, i, expanded)
    local size = (i <= 4 and 32 or 30) + (expanded and 8 or 0)
    local points = expanded and expandedOffsets or offsets
    cell:ClearAllPoints()
    cell:SetPoint("CENTER", bar, "CENTER", unpack(points[i]))
    cell:SetSize(size, size)
end

local function layer(cell, atlas, padding, level, order)
    local texture = cell:CreateTexture(nil, level, nil, order)
    texture:SetAtlas(atlas)
    texture:SetPoint("TOPLEFT", -padding, padding)
    texture:SetPoint("BOTTOMRIGHT", padding, -padding)
    return texture
end

local function focusFade(group, texture, alpha)
    local anim = group:CreateAnimation("Alpha")
    anim:SetTarget(texture)
    anim:SetDuration(.33)
    anim:SetFromAlpha(1)
    anim:SetToAlpha(alpha)
end

local function makeCell(bar, i, edit, highlight)
    local square = i <= 4
    local art = square and "gamepad-actionbar-squareslot-" or "gamepad-actionbar-circleslot-"
    local cell = CreateFrame("Frame", nil, bar)
    layoutCell(cell, bar, i, false)
    cell:EnableMouse(false)
    cell.shadow = layer(cell, art .. "dropshadow", 4, "BACKGROUND", -1)
    cell.empty = cell:CreateTexture(nil, "BACKGROUND")
    cell.empty:SetAllPoints()
    local mask = cell:CreateMaskTexture()
    mask:SetAtlas(square and "SquareMask" or "CircleMask", false, nil, nil, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetPoint("TOPLEFT", 3, -3)
    mask:SetPoint("BOTTOMRIGHT", -3, 3)
    cell.icon = cell:CreateTexture(nil, "ARTWORK")
    cell.icon:SetAllPoints()
    cell.icon:AddMaskTexture(mask)
    local border = cell:CreateTexture(nil, "OVERLAY")
    border:SetAtlas(art .. "border-normal")
    border:SetAllPoints()
    if highlight then
        cell.fade = cell:CreateAnimationGroup()
        cell.fade:SetToFinalAlpha(true)
        local shape = square and "square" or "circ"
        cell.focusShadow = layer(cell, "gamepad-actionbar-focus-bg-" .. shape, 13, "BACKGROUND", -1)
        cell.focusShadow:Hide()
        focusFade(cell.fade, cell.focusShadow, edit and .6 or .4)
        if edit then
            -- CheckedTexture is additive and persistent; the brighter rim
            -- flashes only on entry into binding/edit focus.
            cell.checked = layer(cell, art .. "border-selected", 4, "OVERLAY", 1)
            cell.checked:SetBlendMode("ADD")
            cell.checked:Hide()
            cell.glow = layer(cell, "gamepad-actionbar-fx-" .. shape .. "glw", square and 5 or 4, "OVERLAY", 7)
            cell.glow:Hide()
            focusFade(cell.fade, cell.glow, 0)
        end
    end
    if not edit then
        local cd = CreateFrame("Cooldown", nil, cell, "CooldownFrameTemplate")
        cd:SetPoint("TOPLEFT", 3, -3)
        cd:SetPoint("BOTTOMRIGHT", -3, 3)
        if not square then cd:SetSwipeTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask") end
        cell.cooldown = cd
        cell.count = cell:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
        cell.count:SetPoint("BOTTOMRIGHT", -1, 1)
    end
    return cell
end

local function refresh(bank, idle)
    for i, action in ipairs(bank.cells) do
        local cell = idle and idle.cells[i] or action
        -- The editor can temporarily lend this key a page 3 ID. Always
        -- read page 1 from the fixed mapping for the collapsed picture.
        local slot = idle and action.base or action.slot
        local atlas = action.key.SlotArt and action.key.SlotArt:GetAtlas()
        if atlas then cell.empty:SetAtlas(atlas) end
        local texture = C_ActionBar.GetActionTexture(slot)
        local occupied = not (issecretvalue and issecretvalue(texture)) and texture and texture ~= 0
        cell.icon:SetTexture(occupied and texture or nil)
        cell.empty:SetShown(not occupied)
        if cell.cooldown then
            -- Never compare restricted cooldown times or stack counts in Lua.
            if occupied then cell.count:SetText(C_ActionBar.GetActionDisplayCount(slot)) else cell.count:SetText("") end
            local duration = occupied and C_ActionBar.GetActionCooldownDuration(slot)
            if duration then cell.cooldown:SetCooldownFromDurationObject(duration) else cell.cooldown:Clear() end
        end
    end
end

-- This template contains only the binding backdrop, dust and particles.
-- It does not register action buttons or touch the native focus manager.
local function editBackdrop(parent, name)
    local fx = CreateFrame("Frame", name .. "Focus", parent, "GamepadActionBarEditModeFocusBackground")
    fx:Hide()
    fx:EnableMouse(false)
    fx:SetPoint("CENTER")
    fx:SetFrameLevel(parent:GetFrameLevel())
    fx.EditBackgroundFocus:Show()
    fx.AnimEditDustLeft:Show()
    fx.AnimEditDustRight:Show()
    fx.AnimEditBgLeft:Show()
    fx.AnimEditBgRight:Show()
    fx.FocusParticles1:Show()
    fx.FocusParticles2:Show()
    fx.FocusParticles3:Show()
    return fx
end

local function setFocus(bank, focus, owner)
    local expanded = focus and owner.shouldExpand ~= false
    local highlight = focus and owner.showHighlight ~= false
    if bank.focus == focus and bank.expanded == expanded and bank.highlight == highlight then return end
    bank.focus, bank.expanded, bank.highlight = focus, expanded, highlight
    bank.background:SetShown(highlight)
    local cluster = bank.cluster
    if expanded then cluster:SetSize(266, 86) else cluster:SetSize(208, 68) end
    for i, cell in ipairs(bank.cells) do
        layoutCell(cell, cluster, i, expanded)
        cell.shadow:SetShown(not expanded)
        cell.focusShadow:SetShown(expanded)
        if cell.checked then
            cell.checked:SetShown(expanded)
            cell.glow:SetShown(expanded)
        end
        cell.fade:Stop()
        if expanded and highlight then cell.fade:Play() end
    end
    for _, icon in ipairs(bank.prompts) do
        icon:SetAtlas(expanded and bank.focusTrigger or bank.trigger)
    end
    local fx = bank.editFX
    if fx then
        if expanded then
            fx:Show()
            fx.EditFocusLeftStart:Play()
            fx.EditFocusRightStart:Play()
            fx.EditFocusAllStart:Play()
        else
            fx.EditFocusLeftStart:Stop()
            fx.EditFocusRightStart:Stop()
            fx.EditFocusAllStart:Stop()
            fx:Hide()
        end
    end
end

local function makeBar(page, side, edit)
    local source = page.actionBars[names[side]]
    local name = "BattleCatDouble" .. (edit and "Edit" or "HUD") .. side
    local bar = CreateFrame("Frame", name, page)
    bar:SetSize(208, 68)
    bar:EnableMouse(false)
    bar:Hide()
    local cluster = CreateFrame("Frame", nil, bar)
    cluster:SetSize(208, 68)
    cluster:SetPoint("CENTER")
    local background = cluster:CreateTexture(nil, "BACKGROUND")
    background:SetAtlas("gamepad-actionbar-focus-bg-section")
    background:SetSize(512, 160)
    background:SetPoint("CENTER")
    background:SetAlpha(.375)
    local cells = {}
    local lookup = GamepadActionBarBindingUtil.GetGamepadStorageSlotIndexFromPageAndPageUnitSlotID
    for i = 1, 8 do
        local cell = makeCell(cluster, i, edit, true)
        cell.key = source:GetActionButtonByIndex(i)
        local pos = cell.key:GetGamepadPageUnitSlotID()
        cell.base, cell.slot = assert(lookup(1, pos)), assert(lookup(3, pos))
        cells[i] = cell
    end
    local prompts = {}
    local icons = InputIconTextureSetUtility
    local atlas = icons.GetNormalActiveInputIconButtonTexture(triggers[side])
    local variants = icons.GetActiveInputIconButtonTextures and icons.GetActiveInputIconButtonTextures(triggers[side])
    if atlas then
        local plus = cluster:CreateTexture(nil, "OVERLAY")
        plus:SetAtlas("gamepad-symbols-plus")
        plus:SetPoint("CENTER", cluster, "CENTER", 0, -35)
        plus:SetSize(8, 8)
        for i, x in ipairs({-20, 20}) do
            local icon = cluster:CreateTexture(nil, "OVERLAY")
            icon:SetAtlas(atlas)
            icon:SetSize(24, 24)
            icon:SetPoint("CENTER", plus, "CENTER", x, 0)
            prompts[i] = icon
        end
    else
        local label = cluster:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        label:SetPoint("CENTER", cluster, "CENTER", 0, -35)
        label:SetText(side == 1 and "LT + LT" or "RT + RT")
    end
    -- InputIconTextureState.Active is the fourth entry in the client's icon set.
    return {frame = bar, source = source, cluster = cluster, cells = cells, background = background,
        editFX = edit and editBackdrop(cluster, name), prompts = prompts, trigger = atlas,
        focusTrigger = variants and variants[4] or atlas}
end

local function makeView(frame, edit)
    local page = frame.PageUnit
    local view = {page = page, frame = frame, edit = edit}
    for side = 1, 2 do view[side] = makeBar(page, side, edit) end
    -- Blizzard still expands the held trigger. Draw one passive, normal-size
    -- substitute on that side rather than changing protected geometry/focus.
    local idle = CreateFrame("Frame", "BattleCatIdle" .. (edit and "Edit" or "HUD"), page)
    idle:Hide()
    idle:EnableMouse(false)
    idle:SetSize(208, 68)
    idle.cells = {}
    for i = 1, 8 do idle.cells[i] = makeCell(idle, i, edit, false) end
    idle.prompt = idle:CreateTexture(nil, "OVERLAY")
    idle.prompt:SetSize(24, 24)
    idle.prompt:SetPoint("CENTER", idle, "CENTER", 0, -35)
    view.idle = idle
    return view
end

local function position(view, compact)
    if view.compact == compact then return end
    view.compact = compact
    local page = view.page
    for side = 1, 2 do
        local bar = view[side].frame
        bar:ClearAllPoints()
        if compact then
            bar:SetPoint("CENTER", page.BottomCenteredAnchor)
        else
            -- Native top -> side spacing is 195 x 58. Leave another 8
            -- vertically so even the binding flash clears the adjacent quad.
            local left = side == 1
            bar:SetPoint("CENTER", left and page.LeftCenteredAnchor or page.RightCenteredAnchor,
                "CENTER", left and -195 or 195, 66)
        end
    end
end

local function paint(view, show, active)
    if show then position(view, view.page:ShouldUseCompactLayout() and true or false) end
    local idle, substitute = view.idle, nil
    for side = 1, 2 do
        local bank = view[side]
        local bar, source = bank.frame, bank.source
        local focus = active == side
        local visible = show and (not view.compact or focus)
        if visible and (bank.dirty or not bank.visible) then refresh(bank) end
        if bank.visible ~= visible then
            bar:SetShown(visible)
            bank.visible = visible
        end
        if focus and not bank.saved then
            bank.saved = source:GetAlpha()
            source:SetAlpha(0)
        elseif not focus and bank.saved then
            if source:GetAlpha() == 0 then source:SetAlpha(bank.saved) end
            bank.saved = nil
        end
        if focus and not view.compact and source:IsShown() and source:GetAlpha() == 0 then
            substitute = bank
            if idle.bank ~= bank or bank.dirty then refresh(bank, idle) end
        end
        bank.dirty = false
        setFocus(bank, focus, view.frame)
    end
    if idle.bank ~= substitute then
        idle.bank = substitute
        if substitute then
            idle:ClearAllPoints()
            idle:SetPoint("CENTER", substitute.source, "CENTER", 0, 0)
            idle:SetAlpha(substitute.saved)
            if substitute.trigger then idle.prompt:SetAtlas(substitute.trigger) end
            idle.prompt:SetShown(substitute.trigger ~= nil)
        end
        idle:SetShown(substitute ~= nil)
    end
end

-- CaptureActionInput reads button:GetID(). Keep Blizzard's activeBar, focus
-- transitions and button scripts untouched. Only lend the editor the eight
-- destination IDs while its own standard trigger bar has focus on page 1.
local borrowed
local function editSlots(bank)
    if InCombatLockdown() then
        if borrowed then pending = true end
        return
    end
    if borrowed and borrowed ~= bank then
        if editor.page:GetCurrentPage() == 1 then
            for _, c in ipairs(borrowed.cells) do
                if c.key:GetID() == c.slot then c.key:SetID(c.base) end
            end
        end
        borrowed = nil
    end
    if not bank then return end
    for _, c in ipairs(bank.cells) do
        local id = c.key:GetID()
        if id ~= c.base and not (bank == borrowed and id == c.slot) then
            editSlots(nil)
            return false
        end
    end
    borrowed = bank
    for _, c in ipairs(bank.cells) do
        if c.key:GetID() == c.base then c.key:SetID(c.slot) end
    end
    return true
end

local function clearGesture()
    pressed, tapped, selected, waitUp = nil, nil, nil, true
    if header and not InCombatLockdown() then
        if header:GetAttribute("doubleSide") then header:SetAttribute("doubleSide", nil) end
        if header:GetAttribute("tapUsed") then header:SetAttribute("tapUsed", nil) end
    end
end

local function leaveView()
    clearGesture()
    editSlots(nil)
    if not current then return end
    paint(current, false)
    current = nil
end

local function gesture()
    local left, right = IsKeyDown(triggers[1]), IsKeyDown(triggers[2])
    if (left and right) or IsKeyDown("PADLSHOULDER") or IsKeyDown("PADRSHOULDER")
        or (GamepadRadial and GamepadRadial:IsShown()) then
        clearGesture()
        return
    end
    local side = left and 1 or right and 2 or nil
    if waitUp then waitUp = side ~= nil; return end
    local now = GetTime()
    if not side then
        if pressed then
            tapped = not selected and not header:GetAttribute("tapUsed") and now - started <= window and pressed or nil
            released, pressed, selected = now, nil, nil
        end
    elseif side ~= pressed then
        if pressed then clearGesture(); return end
        header:SetAttribute("tapUsed", nil)
        selected = tapped == side and now - released <= window and side or nil
        pressed, started, tapped = side, now, nil
    end
    return selected
end

local function update()
    local combat = InCombatLockdown()
    local view = editor.frame:IsVisible() and editor or hud
    local page = view.page
    if not view.frame:IsVisible() or page:GetCurrentPage() ~= 1 or (view.edit and combat) then
        if current then leaveView() end
        return
    end
    if view ~= current then leaveView(); current = view end
    if view.inCombat ~= combat then
        view.inCombat = combat
        clearGesture()
    end
    local active
    if combat then
        active = header:GetAttribute("doubleSide")
    else
        active = gesture()
    end
    if active and page:GetActiveBar() ~= view[active].source then active = nil end
    if view.edit then
        if active then
            if not editSlots(view[active]) then active = nil end
        elseif borrowed then
            editSlots(nil)
        end
    elseif not combat and header:GetAttribute("doubleSide") ~= active then
        header:SetAttribute("doubleSide", active)
    end
    paint(view, true, active)
end

local function install()
    local main, edit = GamepadMainActionBarFrame, GamepadActionBarEditFrame
    if not (main and main.PageUnit and edit and edit.PageUnit and C_ActionBar and C_GamePad
        and C_GamePad.ButtonBindingToIndex and GamepadActionBarBindingUtil) then return end
    local h = BC.ConnectActions()
    if not (h and h:GetAttribute("_onstate-pulse")) then return end
    for key, binding in pairs({trigger1 = triggers[1], trigger2 = triggers[2], lb = "PADLSHOULDER", rb = "PADRSHOULDER"}) do
        local index = C_GamePad.ButtonBindingToIndex(binding)
        if not index or index < 0 then return end
        h:SetAttribute(key, index + 1)
    end
    hud = makeView(main, false)
    editor = makeView(edit, true)
    for side = 1, 2 do
        for i, cell in ipairs(hud[side].cells) do
            local key, base, slot = cell.key, cell.base, cell.slot
            if side == 1 and i == 1 then
                SecureHandlerSetFrameRef(h, "firstLT", key)
                h:SetAttribute("firstSlot", base)
            end
            SecureHandlerWrapScript(key, "OnClick", h, route:format(base, side, slot), restore)
        end
    end
    SecureHandlerSetFrameRef(h, "doubleHUD", main)
    h:SetAttribute("sampleDouble", sample)
    h:SetAttribute("_onstate-battle", battle)
    RegisterStateDriver(h, "battle", "[combat] 1; 0")
    driver = CreateFrame("Frame", nil, UIParent)
    for _, event in ipairs({"ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_UPDATE_COOLDOWN", "SPELL_UPDATE_CHARGES",
        "BAG_UPDATE_DELAYED", "UPDATE_MACROS", "UPDATE_SHAPESHIFT_FORM", "GAME_PAD_ACTIVE_CHANGED"}) do
        driver:RegisterEvent(event)
    end
    driver:SetScript("OnEvent", function()
        hud[1].dirty, hud[2].dirty = true, true
        editor[1].dirty, editor[2].dirty = true, true
    end)
    edit:HookScript("OnHide", function() editSlots(nil) end)
    driver:SetScript("OnUpdate", update)
    driver:Hide()
    header = h
end

function BC.LeaveDouble()
    if driver then driver:Hide() end
    leaveView()
    if header and not InCombatLockdown() and header:GetAttribute("double") then
        header:SetAttribute("double", nil)
        header:SetAttribute("retime", true)
        header:SetAttribute("state-pulse", 0)
    end
end

function BC.ApplyDouble()
    if InCombatLockdown() then pending = true; return end
    pending = false
    local loaded = C_AddOns and C_AddOns.IsAddOnLoaded
    conflict = loaded and (loaded("GamepadUIPlus") or loaded("ControllerForever"))
    if not BC.db.double or not BC.Gamepad() or conflict then BC.LeaveDouble(); return end
    if not header and not failed then
        local ok, err = pcall(install)
        if not ok then
            failed = true
            print("BattleCat LT+LT / RT+RT: " .. tostring(err))
        end
    end
    if header then
        leaveView()
        header:SetAttribute("double", true)
        driver:Show()
        update()
    end
end

function BC.DoublePending() return pending end
function BC.DoubleStatus()
    if pending then return "…" end
    if not BC.db.double then return "OFF" end
    if conflict then return BC.L.doubleConflict end
    return header and header:GetAttribute("double") and "ON" or BC.L.noBars
end
