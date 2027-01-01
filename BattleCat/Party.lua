local _, BC = ...

-- Read only the native group frames. Coordinates and GUIDs can be restricted;
-- neither a player's name nor a hidden frame is a safe way to identify a unit.
local function readable(value)
    if not (issecretvalue and issecretvalue(value)) then return value end
end

local function visible(frame)
    return frame and not frame:IsForbidden() and frame:IsVisible()
end

local function members(raid)
    local frames = {}
    local function add(frame)
        if not visible(frame) then return end
        local unit = readable(frame.unit) or readable(frame.displayedUnit)
        if unit then frames[unit] = frame end
    end
    if raid then
        if visible(CompactRaidFrameContainer) then CompactRaidFrameContainer:ApplyToFrames("all", add) end
    elseif visible(CompactPartyFrame) then
        for _, frame in ipairs(CompactPartyFrame.memberUnitFrames) do add(frame) end
    elseif PartyFrame then
        for i = 1, 4 do add(PartyFrame["MemberFrame" .. i]) end
    end
    return frames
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
-- grid uses slot numbers so ten copies of player are ten distinct stops.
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

local guids, frames = {}, {}
function BC.SyncRoster(h)
    local raid, list = IsInRaid(), {}
    local ok, found = pcall(members, raid)
    frames = ok and found or {}
    local old, player = guids[h:GetAttribute("cursor")], readable(UnitGUID("player"))
    local keep, tank, other, me
    guids = {}
    for i = raid and 1 or 0, (raid and GetNumGroupMembers() or GetNumSubgroupMembers()) do
        local u = raid and "raid" .. i or (i == 0 and "player" or "party" .. i)
        local measured, x, y = pcall(position, frames[u])
        local group
        if raid then group = readable(select(3, GetRaidRosterInfo(i))) end
        list[#list + 1] = {unit=u, id=i, x=measured and x, y=y, group=group or math.ceil(i/5)}
        guids[u] = readable(UnitGUID(u))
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
    h:SetAttribute("across", across)
    h:SetAttribute("fallback", tank or other)
    h:SetAttribute("me", me)
    h:SetAttribute("cursor", keep or me or grid[1][1].unit)
end

-- The stock container belongs to the raid manager. It hides outside a raid
-- and Edit Mode, and reclaims its buttons whenever the roster changes. Use
-- Blizzard's actual group / unit templates and setup on a separate visibility
-- parent centered on the screen, without modifying the live raid layout.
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
-- them back. One event listener serves all ten native unit buttons.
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
        solo:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
        solo:SetScript("OnEvent", updateSoloValues)
        solo:SetScript("OnShow", function() updateSoloValues() end)
        FlowContainer_Initialize(solo)
    end
    if solo.separate ~= separate then BC.HideSolo(h) end
    solo.separate = separate
    local horizontal = container.flowOrientation == "horizontal"
    if separate then
        horizontal = EditModeManagerFrame:ShouldRaidFrameUseHorizontalRaidGroups(CompactRaidGroupTypeEnum.Raid)
    end
    local length = separate and 5 or math.max(1, container.flowMaxPerLine or 5)
    local grid = {}
    FlowContainer_PauseUpdates(solo)
    FlowContainer_RemoveAllObjects(solo)
    FlowContainer_SetOrientation(solo, horizontal and "horizontal" or "vertical")
    FlowContainer_SetMaxPerLine(solo, length)
    solo:SetClampedToScreen(false)
    solo:SetSize(3000, 3000) -- size for flow, then shrink to the native bounds
    for i = 1, 10 do
        local group = separate and raidGroup(math.ceil(i / 5))
        local frame = group and group.memberUnitFrames[(i-1) % 5 + 1] or raidMember(i)
        soloFrames[i] = frame
        setupMember(frame)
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
    solo:SetSize(FlowContainer_GetUsedBounds(solo))
    solo:SetClampedToScreen(true)
    writeGrid(h, "solo-", grid)
    if not h:GetAttribute("solo-cursor") then h:SetAttribute("solo-cursor", 1) end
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
    -- A client template change must not prevent the actual roster, LB gate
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

-- All artwork is decorative. Do not reparent, hide or restyle a protected
-- button/portrait, even when we are covering its old shortcut icon.
local function overlay(parent, anchor)
    local f = CreateFrame("Frame", nil, parent)
    f:EnableMouse(false)
    f:SetFrameLevel(anchor:GetFrameLevel() + 12)
    f:SetAllPoints(anchor)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetAllPoints()
    f.icon:SetTexture(BC.path .. "Party.tga")
    return f
end

-- Atlas: modes, focus, self, four compass directions (left, up, right, down).
local function glyph(frame, cell, active)
    local tile = cell - 1
    local x, y = tile % 4 / 4, math.floor(tile / 4) / 4
    frame.icon:SetTexCoord(x, x + .25, y, y + .25)
    frame.icon:SetVertexColor(active and 1 or .68, active and 1 or .76, active and 1 or .82)
end

local function cluster(bar)
    local group = {}
    for i = 1, 4 do group[i] = overlay(bar, bar.actionButtons[i]) end
    return group
end

local ring, tag, keys, formKeys, switches
local clusters = {}
local function makeRing()
    ring = CreateFrame("Frame", nil, UIParent)
    ring:EnableMouse(false)
    ring:SetFrameStrata("HIGH")
    for _, edge in ipairs({"TOP", "BOTTOM", "LEFT", "RIGHT"}) do
        local line = ring:CreateTexture(nil, "OVERLAY")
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
end

function BC.CreatePartyView(top, lb, form, plain)
    if not keys then
        keys = cluster(top)
        makeRing()
        local up = top.actionButtons[2]
        tag = CreateFrame("Frame", nil, GamepadMainActionBarFrame)
        tag:EnableMouse(false)
        tag:SetFrameLevel(up:GetFrameLevel() + 16)
        tag:SetSize(146, 26)
        tag:SetPoint("BOTTOM", up, "TOP", 0, 6)
        local bg = tag:CreateTexture(nil, "BACKGROUND")
        bg:SetColorTexture(.018, .06, .09, .92)
        bg:SetAllPoints()
        tag.badge = overlay(tag, tag)
        tag.badge:ClearAllPoints()
        tag.badge:SetSize(24, 24)
        tag.badge:SetPoint("LEFT", 2, 0)
        tag.text = tag:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        tag.text:SetPoint("LEFT", 28, 0)
        tag.text:SetWidth(114)
        tag.text:SetWordWrap(false)
        tag.text:SetTextColor(.45, 1, .8)
    end
    if not switches or switches ~= clusters[lb] then
        if switches then for _, f in ipairs(switches) do f:Hide() end end
        clusters[lb] = clusters[lb] or cluster(lb)
        switches = clusters[lb]
    end
    if plain and not formKeys then formKeys = cluster(form) end
end

local function findFrame(unit)
    if visible(frames[unit]) then return frames[unit] end
    for token, f in pairs(frames) do
        if visible(f) and readable(UnitIsUnit(token, unit)) then return f end
    end
    if readable(UnitIsUnit("player", unit)) then return PlayerFrame end
    if unit == "focus" then return FocusFrame end
    if unit == "target" then return TargetFrame end
end

function BC.DrawParty(h, unit)
    if not keys then return end
    local mode = h and h:GetAttribute("mode")
    local dpad, stick = mode == "dpad", mode == "stick"
    local slot = BC.SoloSlot(h)
    local line = h and not slot and h:GetAttribute("columns") == 1
    local across = line and h:GetAttribute("across")
    for i = 1, 4 do
        switches[i]:SetShown(h ~= nil)
        if h then glyph(switches[i], i == 1 and 1 or i == 3 and 2 or 9, i == 1 and dpad or i == 3 and stick) end
        keys[i]:SetShown(dpad)
        if formKeys then formKeys[i]:SetShown(dpad and h:GetAttribute("plainForm")) end
        if dpad then
            local cell = i + 4
            if line and i == (across and 2 or 1) then cell = 3 end
            if line and i == (across and 4 or 3) then cell = 4 end
            glyph(keys[i], cell, true)
            if formKeys then glyph(formKeys[i], cell, true) end
        end
    end
    tag:SetShown(dpad or stick)
    ring:Hide()
    ring:ClearAllPoints()
    if not mode then return end
    glyph(tag.badge, dpad and 1 or 2, true)
    local name = unit and (readable(UnitName(unit)) or unit) or "—"
    tag.text:SetText(slot and ("%02d  %s"):format(slot, name) or name)
    local f = slot and soloFrames[slot] or unit and findFrame(unit)
    if visible(f) then
        ring:SetPoint("TOPLEFT", f, "TOPLEFT", -2, 2)
        ring:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 2, -2)
        ring:Show()
    end
end
