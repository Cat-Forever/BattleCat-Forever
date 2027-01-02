local _, BC = ...
-- Native unit buttons already sit below MEDIUM. Keep our decorations at
-- the base of this stratum instead of copying TargetFrame's high level.
local PARTY_STRATA, PREVIEW_LEVEL, HINT_LEVEL = "MEDIUM", 1, 2

-- Read only the native group frames. Coordinates and GUIDs can be restricted;
-- neither a player's name nor a hidden frame is a safe way to identify a unit.
local function readable(value)
    if not (issecretvalue and issecretvalue(value)) then return value end
end

local function visible(frame)
    return frame and not frame:IsForbidden() and frame:IsVisible()
end

local function members(raid)
    local frames, compact = {}, raid or visible(CompactPartyFrame)
    local function add(frame)
        if not visible(frame) then return end
        local unit = readable(frame.unit) or readable(frame.displayedUnit)
        if unit then frames[unit] = frame end
    end
    if raid then
        if visible(CompactRaidFrameContainer) then CompactRaidFrameContainer:ApplyToFrames("all", add) end
    elseif compact then
        for _, frame in ipairs(CompactPartyFrame.memberUnitFrames) do add(frame) end
    elseif PartyFrame then
        for i = 1, 4 do add(PartyFrame["MemberFrame" .. i]) end
    end
    return frames, compact
end

local function position(frame)
    if not frame then return end
    local x, y = frame:GetCenter()
    local scale = readable(frame:GetEffectiveScale())
    if readable(x) and readable(y) and scale then return x * scale, y * scale end
end

-- A single line gets two shortcuts. For the non-compact party the separate
-- player portrait is not part of the line: put self first, not across the HUD.
local function columns(list, raid)
    local measured, minX, maxX, minY, maxY = 0
    for _, p in ipairs(list) do
        if p.x then
            measured = measured + 1
            minX, maxX = math.min(minX or p.x, p.x), math.max(maxX or p.x, p.x)
            minY, maxY = math.min(minY or p.y, p.y), math.max(maxY or p.y, p.y)
        end
    end
    local full = measured == #list and measured > 1
    local across = measured > 1 and (maxX - minX > maxY - minY)
    if not raid or (full and maxY - minY < 3) then
        for _, p in ipairs(list) do
            if p.x then p.order = across and p.x or -p.y
            else p.order = p.unit == "player" and -math.huge or math.huge end
        end
        table.sort(list, function(a, b)
            if a.order == b.order then return a.id < b.id end
            return a.order < b.order
        end)
        return {list}, across
    end
    -- Group the measured raid into screen columns, otherwise use subgroups.
    for _, p in ipairs(list) do
        p.column = full and p.x or p.group
        p.order = full and -p.y or p.id
    end
    table.sort(list, function(a,b) return a.column < b.column end)
    local grid, start = {}, nil
    for _, p in ipairs(list) do
        if not start or p.column - start > (full and 3 or 0) then
            grid[#grid + 1], start = {}, p.column
        end
        local col = grid[#grid]
        col[#col + 1] = p
    end
    for _, col in ipairs(grid) do table.sort(col, function(a,b) return a.order < b.order end) end
    return grid, false
end

-- Each grid has its own cursor. The live one uses unit tokens; the test
-- grid uses slot numbers so every copy of player is a distinct stop.
local function writeGrid(h, prefix, grid)
    for c, col in ipairs(grid) do
        h:SetAttribute(prefix .. "height-" .. c, #col)
        for r, p in ipairs(col) do
            h:SetAttribute(prefix .. "cell-" .. c .. "-" .. r, p.unit)
            h:SetAttribute(prefix .. "col-" .. p.unit, c)
            h:SetAttribute(prefix .. "row-" .. p.unit, r)
        end
    end
    h:SetAttribute(prefix .. "columns", #grid)
end

local guids, frames, compact = {}, {}, false
function BC.SyncRoster(h)
    local raid, list = IsInRaid(), {}
    local ok, found, isCompact = pcall(members, raid)
    frames, compact = ok and found or {}, isCompact
    local cursor = h:GetAttribute("cursor")
    local old, player = guids[cursor], readable(UnitGUID("player"))
    local kind = raid and "raid" or IsInGroup() and "party" or nil
    if kind and h:GetAttribute("fallback-kind") == kind then old = readable(UnitGUID(cursor)) end
    h:SetAttribute("fallback-kind", nil)
    local keep, tank, other, me
    guids = {}
    for i = raid and 1 or 0, (raid and GetNumGroupMembers() or GetNumSubgroupMembers()) do
        local u = raid and "raid" .. i or (i == 0 and "player" or "party" .. i)
        local measured, x, y = pcall(position, frames[u])
        local group
        if raid then group = readable(select(3, GetRaidRosterInfo(i))) end
        list[#list + 1] = {unit=u, id=i, x=measured and x, y=y, group=group or math.ceil(i/5)}
        guids[u] = readable(UnitGUID(u)) or false -- retain tokens even when GUIDs are restricted
        if old and guids[u] == old then keep = u end
        if u == "player" or (player and guids[u] == player) or readable(UnitIsUnit(u, "player")) then
            me = u
        else
            other = other or u
            if not tank and readable(UnitGroupRolesAssigned(u)) == "TANK" then tank = u end
        end
    end
    if #list == 0 then list[1] = {unit="player", id=0} end
    local grid, across = columns(list, raid)
    writeGrid(h, "", grid)
    h:SetAttribute("roster", kind)
    h:SetAttribute("across", across)
    h:SetAttribute("fallback", tank or other)
    h:SetAttribute("me", me)
    h:SetAttribute("cursor", keep or me or grid[1][1].unit)
end

-- The stock container belongs to the raid manager. It hides outside a raid
-- and Edit Mode, and reclaims its buttons whenever the roster changes. Use
-- Blizzard's actual group / unit templates and setup on a separate visibility
-- parent centered on the screen, without modifying the live raid layout.
BC.soloSizes = {5, 10, 20, 40}
local solo, soloFrames = nil, {}
local groups, combined = {}, {}

local function raidGroup(index)
    if not groups[index] then
        local group = CreateFrame("Frame", "BattleCatRaidGroup" .. index, solo, "CompactRaidGroupTemplate")
        -- This group always represents player. Never let a real roster event
        -- assign it raid tokens or relayout protected children in combat.
        group:UnregisterEvent("GROUP_ROSTER_UPDATE")
        group:SetID(index)
        group.title:SetFormattedText(GROUP_NUMBER, index)
        groups[index] = group
    end
    return groups[index]
end

local function raidMember(index)
    if not combined[index] then
        local member = CreateFrame("Button", "BattleCatRaidMember" .. index, solo, "CompactRaidGroupUnitFrameTemplate")
        member.groupType = CompactRaidGroupTypeEnum.Raid
        combined[index] = member
    end
    return combined[index]
end

-- CompactUnitFrame_SetUnit runs the full raid updater. In addon context it
-- cannot branch on UnitInRange's secret checkedRange (1.60.1:1049), nor can
-- it do arithmetic on incoming heals. Keep the native template, layout and
-- aura renderer, but give ONLY our player-only buttons a display-only lifecycle.
local function setupMember(frame)
    if not frame.unit then
        frame:UnregisterAllEvents()
        frame:SetScript("OnEvent", nil)
        frame:SetScript("OnShow", nil) -- the template also checks range here
        frame:SetScript("OnHide", nil)
        frame:RegisterForClicks()
        frame:EnableMouse(false)
        frame.centerStatusIcon:EnableMouse(false)
        frame:SetAttribute("unit", "player")
        frame.unit = "player"
    end
    DefaultCompactUnitFrameSetup(frame)
    frame:SetScript("OnUpdate", nil) -- no deferred prediction or range updates
    if not frame.displayedUnit then
        frame.displayedUnit = "player"
        frame:UpdatePrivateAuras(true)
    end
    CompactUnitFrame_UpdateName(frame)
    CompactUnitFrame_UpdateHealthColor(frame)
    CompactUnitFrame_UpdateRoleIcon(frame)
    for _, key in ipairs({"selectionHighlight", "aggroHighlight", "centerStatusIcon", "readyCheckIcon",
        "statusText", "myHealPrediction", "otherHealPrediction", "totalAbsorb", "totalAbsorbOverlay",
        "overAbsorbGlow", "overHealAbsorbGlow", "myHealAbsorb", "myHealAbsorbOverlay",
        "myHealAbsorbLeftShadow", "myHealAbsorbRightShadow"}) do
        if frame[key] then frame[key]:Hide() end
    end
    frame:Show()
end

-- The status bars accept secret values directly. Never inspect them or read
-- them back. One event listener serves all preview buttons.
local function updateSoloValues(_, event)
    if not solo:IsVisible() then return end
    if not event or event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" then
        local health, maximum = UnitHealth("player"), UnitHealthMax("player")
        for _, frame in ipairs(soloFrames) do
            frame.healthBar:SetMinMaxValues(0, maximum)
            frame.healthBar:SetValue(health)
        end
    end
    if not event or event == "UNIT_POWER_UPDATE" or event == "UNIT_MAXPOWER" or event == "UNIT_DISPLAYPOWER" then
        local power, maximum = UnitPower("player"), UnitPowerMax("player")
        for _, frame in ipairs(soloFrames) do
            if not event or event == "UNIT_DISPLAYPOWER" then CompactUnitFrame_UpdatePowerColor(frame) end
            frame.powerBar:SetMinMaxValues(0, maximum)
            frame.powerBar:SetValue(power)
        end
    end
end

function BC.HideSolo(h)
    if not solo or (#soloFrames == 0 and not h:GetAttribute("solo")) then return end
    if h:GetAttribute("solo") then UnregisterStateDriver(solo, "visibility") end
    h:SetAttribute("solo", nil)
    h:SetAttribute("solo-return", nil)
    solo:Hide()
    solo:UnregisterAllEvents()
    for _, frame in ipairs(soloFrames) do
        frame:Hide()
        frame.unit, frame.displayedUnit = nil, nil
        frame:SetAttribute("unit", nil)
        frame:UpdatePrivateAuras(true)
    end
    for _, group in ipairs(groups) do group:Hide() end
    FlowContainer_RemoveAllObjects(solo)
    soloFrames = {}
end

local function layoutSolo(h, container, separate)
    if not solo then
        solo = CreateFrame("Frame", "BattleCatSoloRaid", UIParent, "SecureHandlerBaseTemplate")
        solo:Hide()
        solo:SetFrameStrata(PARTY_STRATA)
        solo:SetFrameLevel(PREVIEW_LEVEL)
        solo:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
        solo:SetScript("OnEvent", updateSoloValues)
        solo:SetScript("OnShow", function() updateSoloValues() end)
        FlowContainer_Initialize(solo)
    end
    local count = BC.soloSizes[BC.db.soloPreset]
    -- Release old units before shrinking; keep cached buttons for reuse.
    if solo.separate ~= separate or #soloFrames ~= count then BC.HideSolo(h) end
    solo.separate = separate
    local horizontal = container.flowOrientation == "horizontal"
    if separate then
        horizontal = EditModeManagerFrame:ShouldRaidFrameUseHorizontalRaidGroups(CompactRaidGroupTypeEnum.Raid)
    end
    -- Five is a single party line, even if the raid grid wraps before five.
    local length = (separate or count == 5) and 5 or math.max(1, container.flowMaxPerLine or 5)
    local grid = {}
    FlowContainer_PauseUpdates(solo)
    FlowContainer_RemoveAllObjects(solo)
    FlowContainer_SetOrientation(solo, horizontal and "horizontal" or "vertical")
    FlowContainer_SetMaxPerLine(solo, length)
    solo:SetClampedToScreen(false)
    solo:SetScale(1)
    for i = 1, count do
        local group = separate and raidGroup(math.ceil(i / 5))
        local frame = group and group.memberUnitFrames[(i-1) % 5 + 1] or raidMember(i)
        soloFrames[i] = frame
        setupMember(frame)
        if i == 1 then
            -- Prevent an extra pixel-based wrap in wide, ungrouped layouts.
            solo:SetSize(frame:GetWidth() * count + 1, frame:GetHeight() * count + 1)
        end
        if not group then
            FlowContainer_AddObject(solo, frame)
        elseif i % 5 == 0 then
            CompactRaidGroup_UpdateBorder(group)
            group:Show()
            FlowContainer_AddObject(solo, group)
        end
        local col = horizontal and (i-1) % length + 1 or math.ceil(i / length)
        grid[col] = grid[col] or {}
        table.insert(grid[col], {unit=i})
    end
    FlowContainer_ResumeUpdates(solo)
    local width, height = FlowContainer_GetUsedBounds(solo)
    solo:SetSize(width, height)
    solo:SetScale(math.min(1, UIParent:GetWidth() * .9 / width, UIParent:GetHeight() * .9 / height))
    solo:SetClampedToScreen(true)
    writeGrid(h, "solo-", grid)
    h:SetAttribute("solo-party", count == 5)
    h:SetAttribute("solo-across", count == 5 and horizontal)
    h:SetAttribute("solo-cursor", math.min(h:GetAttribute("solo-cursor") or 1, count))
    if not h:GetAttribute("solo") then
        for _, event in ipairs({"UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_UPDATE", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER"}) do
            solo:RegisterUnitEvent(event, "player")
        end
        RegisterStateDriver(solo, "visibility", "[group] hide; show")
        h:SetAttribute("solo", true)
    else
        updateSoloValues()
    end
end

function BC.SetupSolo(h)
    local container = CompactRaidFrameContainer
    if not BC.db.solo or IsInGroup() or IsInRaid() or not container or container:IsForbidden()
        or not EditModeManagerFrame or EditModeManagerFrame:IsEditModeActive() then
        BC.HideSolo(h)
        return
    end
    -- A client template change must not prevent the actual roster, RB gate
    -- or action bar from initializing, including after a reload with solo on.
    local ok = xpcall(function() layoutSolo(h, container, container:GetGroupMode() == "discrete") end, geterrorhandler())
    if not ok then
        BC.db.solo = false
        BC.HideSolo(h)
        BC.NotifyOptions("solo")
    end
end

function BC.SoloSlot(h)
    if h and h:GetAttribute("solo") and not IsInGroup() and not IsInRaid() then
        return h:GetAttribute("solo-cursor")
    end
end

-- Match the left quad of GamepadActionBarButtonTemplate. The art is a
-- sibling of the button so a disabled RB shortcut can still show a mode.
local directions = {"left", "up", "right", "down"}
local border = "gamepad-actionbar-squareslot-border-"
local function overlay(bar, i, role)
    local button = bar.actionButtons[i]
    local f = CreateFrame("Frame", nil, bar)
    f:EnableMouse(false)
    f:SetFrameLevel(button:GetFrameLevel() + 12)
    f:SetAllPoints(button)
    local mask = f:CreateMaskTexture()
    mask:SetAtlas("SquareMask", false, nil, nil, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetPoint("TOPLEFT", 3, -3)
    mask:SetPoint("BOTTOMRIGHT", -3, 3)
    local base = f:CreateTexture(nil, "BACKGROUND")
    base:SetAllPoints()
    base:SetColorTexture(0, 0, 0, 1)
    base:AddMaskTexture(mask)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    -- Inset only the four navigation arrows, not the slot art or shoulder shortcuts.
    if role == "navigation" then
        f.icon:SetPoint("TOPLEFT", f, "TOPLEFT", 3, -3)
        f.icon:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -3, 3)
        -- Keep portraits separate from arrow atlases (different texture UVs).
        f.portrait = f:CreateTexture(nil, "ARTWORK")
        f.portrait:SetAllPoints()
        f.portrait:AddMaskTexture(mask)
        if i <= 2 then
            f.reticle = f:CreateTexture(nil, "OVERLAY", nil, 1)
            f.reticle:SetAtlas("gamepad-reticletargeting-indicator-x1")
            f.reticle:SetAllPoints(f.icon)
        end
    else
        f.icon:SetAllPoints()
    end
    f.icon:AddMaskTexture(mask)
    f.rim = f:CreateTexture(nil, "OVERLAY")
    f.rim:SetAllPoints()
    f.rim:SetAtlas(border .. "normal")
    if role == "switch" then
        f.checked = f:CreateTexture(nil, "OVERLAY", nil, 1)
        f.checked:SetAtlas(border .. "selected")
        f.checked:SetPoint("TOPLEFT", -4, 4)
        f.checked:SetPoint("BOTTOMRIGHT", 4, -4)
    else
        f.icon:SetAtlas("gamepad-targeting-" .. directions[i])
    end
    return f
end

-- Keep native buttons shown and updating. Their level-500 count text and
-- out-of-bounds flyout arrows inherit alpha, while our sibling art does not.
local function muteArt(group, mute)
    for region, saved in pairs(group.muted) do
        if mute then
            group.muted[region] = region:GetAlpha()
            region:SetAlpha(0)
        elseif saved then
            if region:GetAlpha() == 0 then region:SetAlpha(saved) end
            group.muted[region] = false
        end
    end
end

local pressRims = {}
local function cluster(bar, prefix)
    -- The badge belongs to the bar, not the navigation overlay: Healing
    -- Stick leaves the four normal action buttons visible.
    local badge = bar:CreateTexture(nil, "OVERLAY")
    badge:Hide()
    badge:SetTexture(BC.path .. "PartyMode.tga")
    badge:SetSize(52, 26)
    badge:SetPoint("CENTER", bar.actionButtons[2], "TOP", 0, 12)
    local group = {badge=badge, muted={}}
    for i = 1, 4 do
        group.muted[bar.actionButtons[i]] = false
        group[i] = overlay(bar, i, "navigation")
        pressRims[prefix .. i] = group[i].rim
    end
    return group
end

-- Match the live line and the five-member practice shortcuts in Friends.move.
local function drawKeys(group, mode, focusKey, selfKey, hasFocus)
    local show = mode == "dpad"
    if group.mode ~= mode then
        muteArt(group, show)
        group.mode = mode
        if mode then
            local top = show and 0 or .5
            group.badge:SetTexCoord(0, 1, top, top + .5)
        end
        group.badge:SetShown(mode ~= nil)
    end
    for i, key in ipairs(group) do
        key:SetShown(show)
        if show then
            local focus = i == focusKey
            local unit = i == selfKey and "player" or (focus and hasFocus and "focus")
            key.icon:SetShown(not focus and i ~= selfKey)
            key.portrait:SetShown(not not unit)
            -- Disable the round portrait mask; keep only the native square slot.
            if unit then SetPortraitTexture(key.portrait, unit, true) end
            if key.reticle then key.reticle:SetShown(focus and not unit) end
        end
    end
end

function BC.PartyPress(key, down)
    local rim = pressRims[key]
    if rim then rim:SetAtlas(border .. (down and "pressed" or "normal")) end
end

-- Only cover left/right on physical RB. The vertical pair stays native.
local function shoulder(bar)
    local group = {muted={}, left=overlay(bar, 1, "switch"), right=overlay(bar, 3, "switch")}
    for i = 1, 3, 2 do
        local button = bar.actionButtons[i]
        for _, key in ipairs({"SpecialActionIcon", "IconOverlay"}) do
            local texture = button[key]
            if texture then group.muted[texture] = false end
        end
    end
    return group
end

local function showShoulder(group, show)
    if group.shown == show then return end
    group.shown = show
    group.left:SetShown(show)
    group.right:SetShown(show)
    muteArt(group, show)
end

local cursor, keys, formKeys, switches
local clusters = {}

local function directionHint(f, up)
    local hint = f:CreateTexture(nil, "OVERLAY", nil, 2)
    hint:SetTexture([[Interface\Common\ReputationStar]])
    hint:SetTexCoord(.5, 1, up and .5 or 1, up and 1 or .5)
    hint:SetSize(14, 14)
    hint:SetPoint("CENTER", f.prompt, up and "TOP" or "BOTTOM", 0, up and 2 or -2)
    return hint
end

local function makeCursor()
    local f = CreateFrame("Frame", nil, UIParent)
    f:Hide()
    f:EnableMouse(false)
    f:SetFrameStrata(PARTY_STRATA)
    f:SetFrameLevel(HINT_LEVEL)
    f.edges = {}
    for _, edge in ipairs({"TOP", "BOTTOM", "LEFT", "RIGHT"}) do
        local line = f:CreateTexture(nil, "ARTWORK")
        f.edges[#f.edges + 1] = line
        line:SetColorTexture(.25, 1, .72, 1)
        if edge == "TOP" or edge == "BOTTOM" then
            line:SetHeight(2)
            line:SetPoint(edge .. "LEFT")
            line:SetPoint(edge .. "RIGHT")
        else
            line:SetWidth(2)
            line:SetPoint("TOP" .. edge)
            line:SetPoint("BOTTOM" .. edge)
        end
    end
    f.tip = f:CreateTexture(nil, "OVERLAY", nil, 2)
    f.tip:SetAtlas("Navigation-Tracked-Arrow")
    f.tip:SetSize(22, 18)
    f.prompt = f:CreateTexture(nil, "OVERLAY", nil, 1)
    f.prompt:SetSize(30, 30)
    f.up, f.down = directionHint(f, true), directionHint(f, false)
    f:SetScript("OnHide", function(self)
        self:SetScript("OnUpdate", nil)
        self.last = nil
    end)
    return f
end

-- The selection and button prompt snap immediately. Only the gold arrow
-- turns with travel, then eases back to point diagonally into the frame.
local function settle(self, dt)
    self.elapsed = self.elapsed + dt
    local t = math.min(1, self.elapsed / .20)
    self.tip:SetRotation(self.rest + self.turn * (1 - t) ^ 2)
    if t == 1 then self:SetScript("OnUpdate", nil) end
end

local function pointCursor(frame, mode, col, cols, across, portraitRight)
    cursor.prompt:SetShown(mode ~= nil)
    cursor.up:SetShown(mode ~= nil)
    cursor.down:SetShown(mode ~= nil)
    if mode then cursor.prompt:SetAtlas(switches.icons[mode]) end
    -- Put the prompt outside the grid where possible. Mirror the pair on
    -- the first column, and tuck it inside a middle cell, off its neighbour.
    local left = portraitRight or (cols > 1 and col == 1)
    local rest = left and -math.pi / 4 or math.pi / 4
    cursor.tip:ClearAllPoints()
    if across then
        cursor.tip:SetPoint("CENTER", cursor, "BOTTOM", 0, 1)
    elseif col > 1 and col < cols then
        cursor.tip:SetPoint("CENTER", cursor, "RIGHT", -36, 8)
    else
        cursor.tip:SetPoint("CENTER", cursor, left and "LEFT" or "RIGHT", 0, 8)
    end
    cursor.prompt:ClearAllPoints()
    cursor.prompt:SetPoint("CENTER", cursor.tip, "CENTER", left and -19 or 19, across and -19 or -8)
    if frame == cursor.last and rest == cursor.rest then return end
    cursor.rest = rest
    cursor:SetScript("OnUpdate", nil)
    cursor.tip:SetRotation(rest)
    -- Restricted or unavailable coordinates only disable the turn effect.
    local ok, x, y = pcall(position, frame)
    if ok and x and cursor.last and cursor.x then
        local dx, dy = x - cursor.x, y - cursor.y
        if dx ~= 0 or dy ~= 0 then
            local heading = math.abs(dx) > math.abs(dy) and (dx > 0 and -math.pi / 2 or math.pi / 2)
                or (dy > 0 and 0 or math.pi)
            cursor.turn = (heading - rest + math.pi) % (2 * math.pi) - math.pi
            cursor.elapsed = 0
            settle(cursor, 0)
            cursor:SetScript("OnUpdate", settle)
        end
    end
    cursor.last, cursor.x, cursor.y = frame, ok and x, y
end

function BC.CreatePartyView(top, rb, form, plain)
    if not keys then
        keys = cluster(top, "nav-")
        cursor = makeCursor()
    end
    if not clusters[rb] then clusters[rb] = shoulder(rb) end
    if switches ~= clusters[rb] then
        if switches then showShoulder(switches, false) end
        switches = clusters[rb]
    end
    if plain and not formKeys then formKeys = cluster(form, "form-nav-") end
    local icons = InputIconTextureSetUtility.GetNormalActiveInputIconButtonTexture
    switches.icons = {dpad=icons(GAMEPAD_DPAD), stick=icons(GAMEPAD_STICK_RIGHT)}
    switches.left.icon:SetAtlas(switches.icons.dpad)
    switches.right.icon:SetAtlas(switches.icons.stick)
end

local function findFrame(unit)
    if visible(frames[unit]) then return frames[unit], unit end
    for token, f in pairs(frames) do
        if visible(f) and readable(UnitIsUnit(token, unit)) then return f, token end
    end
    if readable(UnitIsUnit("player", unit)) then return PlayerFrame end
    if unit == "focus" then return FocusFrame end
    if unit == "target" then return TargetFrame end
end

-- Compact members get the original two-pixel outline outside the cell.
-- Portrait frames use just the rectangular name / health / power stack.
local function outline(frame, whole, portraitRight)
    if whole then
        cursor:SetPoint("TOPLEFT", frame, "TOPLEFT", -2, 2)
        cursor:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 2, -2)
        return true
    end
    local container = frame.HealthBarContainer or frame.HealthBarsContainer
    local health = frame.healthbar or (container and container.HealthBar) or frame.healthBar
    if not visible(health) then return false end
    -- Target and focus hide the power widget without removing its slot.
    -- Anchoring to the hidden region keeps the native bottom edge and scale.
    local power = frame.manabar or frame.ManaBar
    local bottom = health
    if power and not power:IsForbidden() and (portraitRight or power:IsVisible()) then bottom = power end
    local name = frame.name or frame.Name
    local portrait = frame.portrait or frame.Portrait
    local pixel = PixelUtil.GetPixelToUIUnitFactor() / UIParent:GetEffectiveScale()
    local topInset = frame == FocusFrame and 4 + pixel or 4
    cursor:SetPoint("TOP", name and name:IsVisible() and name or health, "TOP", 0, topInset)
    -- If a replacement template omits the widget, its standard slot ends
    -- nine units below the health bar (20 high, y +3; power y -1, 10 high).
    local bottomInset = portraitRight and bottom == health and -12 or -3
    cursor:SetPoint("BOTTOM", bottom, "BOTTOM", 0, bottomInset)
    local inner = portraitRight and "RIGHT" or "LEFT"
    local outer = portraitRight and "LEFT" or "RIGHT"
    if portrait and portrait:IsVisible() then
        cursor:SetPoint(inner, portrait, outer, frame == PlayerFrame and pixel or 0, 0)
    else
        cursor:SetPoint(inner, health, inner, portraitRight and 2 or -2, 0)
    end
    -- Target and focus power bars extend left under their native mask.
    -- Follow the visible health edge, even when the power bar is hidden.
    if portraitRight then
        cursor:SetPoint("LEFT", health, "LEFT", 0, 0)
    else
        cursor:SetPoint("RIGHT", bottom, "RIGHT", 3, 0)
    end
    return true
end

function BC.DrawParty(h, unit)
    if not keys then return end
    local slot = BC.SoloSlot(h)
    local active = h ~= nil and (IsInGroup() or slot ~= nil)
    local mode = active and h:GetAttribute("mode") or nil
    local dpad = mode == "dpad"
    showShoulder(switches, active)
    switches.left.checked:SetShown(dpad)
    switches.right.checked:SetShown(mode == "stick")
    local prefix = slot and "solo-" or ""
    local across = h and h:GetAttribute(prefix .. "across")
    local focusKey, selfKey, hasFocus
    if dpad and ((slot and h:GetAttribute("solo-party")) or (not slot and h:GetAttribute("columns") == 1)) then
        focusKey = across and 2 or 1
        selfKey = focusKey + 2
        hasFocus = SecureCmdOptionParse("[@focus,help] yes") ~= nil
    end
    drawKeys(keys, mode, focusKey, selfKey, hasFocus)
    if formKeys then
        local formMode = h and h:GetAttribute("plainForm") and mode or nil
        drawKeys(formKeys, formMode, focusKey, selfKey, hasFocus)
    end
    cursor:ClearAllPoints()
    -- Idle is a position hint, not a casting unit. It must never enter
    -- PartyUnit or the secure recipient used by spell buttons.
    if active and not mode then unit = h:GetAttribute("cursor") or "player" end
    if not active or not unit or (GroupTargeting and GroupTargeting:IsActive()) then cursor:Hide(); return end
    for _, edge in ipairs(cursor.edges) do edge:SetShown(mode ~= nil) end
    local f, token
    if slot then f, token = soloFrames[slot], slot else f, token = findFrame(unit) end
    local whole = slot or (token and compact)
    local portraitRight = f == TargetFrame or f == FocusFrame
    if not visible(f) or not outline(f, whole, portraitRight) then cursor:Hide(); return end
    local col = whole and h:GetAttribute(prefix .. "col-" .. token) or 1
    local cols = whole and h:GetAttribute(prefix .. "columns") or 1
    pointCursor(f, mode, col, cols, token and across, portraitRight)
    cursor:Show()
end
