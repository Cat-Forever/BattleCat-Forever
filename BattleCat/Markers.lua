local addonName, BC = ...
BC.path = "Interface\\AddOns\\" .. addonName .. "\\Textures\\"

-- One continuous clock for lift and rotation. Never stop, reverse or swap
-- textures at the top of a hop. Only the child texture moves, not the plate.
local PERIOD, HEIGHT, HALF_TURN = .95, 13, 3
local COLS, ROWS = 16, 8
local function advance(m, dt)
    local t = m.elapsed + dt
    m.elapsed = t
    local p = (t % PERIOD) / PERIOD
    local lift = HEIGHT * 4 * p * (1 - p)
    m.atlas:SetPoint("CENTER", m, "CENTER", 0, lift)

    local cell = math.floor((t % HALF_TURN) * (COLS * ROWS) / HALF_TURN)
    if cell ~= m.cell then
        local col, row = cell % COLS, math.floor(cell / COLS)
        m.atlas:SetTexCoord(col / COLS, (col+1) / COLS, row / ROWS, (row+1) / ROWS)
        m.cell = cell
    end
end

local function start(m)
    if m.elapsed or not m.atlas:IsShown() then return end
    m.elapsed = 0
    advance(m, 0)
    m:SetScript("OnUpdate", advance)
end

local function stop(m)
    m:SetScript("OnUpdate", nil)
    m.elapsed, m.cell = nil, nil
end

function BC.NewMarker(parent, isLock)
    local m = CreateFrame("Frame", nil, parent)
    m:Hide()
    m:EnableMouse(false)
    m.icon = m:CreateTexture(nil, "ARTWORK")
    m.icon:SetAllPoints()
    m.icon:SetTexture(BC.path .. (isLock and "Lock.tga" or "Soft.tga"))
    m.isLock = isLock
    m.atlas = m:CreateTexture(nil, "ARTWORK")
    m.atlas:SetTexture(BC.path .. (isLock and "Spin.tga" or "Float.tga"))
    m.atlas:SetSnapToPixelGrid(false)
    m.atlas:SetTexelSnappingBias(0)
    m.atlas:SetTexCoord(0, 1/COLS, 0, 1/ROWS)
    m:SetScript("OnShow", start)
    m:SetScript("OnHide", stop)
    return m
end

function BC.Style(m)
    local size = BC.db.size
    if not m.isLock then size = math.floor(size * .83 + .5) end
    m:SetSize(size, size)
    m.atlas:SetSize(size, size)
    local spin = BC.db.spin
    m.icon:SetShown(not spin)
    m.atlas:SetShown(spin)
    if not spin then
        stop(m)
    elseif m:IsVisible() then
        start(m)
    end
end

local lock, soft = BC.NewMarker(UIParent, true), BC.NewMarker(UIParent, false)
-- Anchoring to a nameplate only follows its position. Keep the two world
-- markers below MEDIUM panels; settings samples inherit their panel's strata.
lock:SetFrameStrata("LOW")
soft:SetFrameStrata("LOW")
lock:SetFrameLevel(soft:GetFrameLevel() + 1)

local function public(value)
    if issecretvalue and issecretvalue(value) then return nil end
    return value
end

local function usable(frame)
    return frame and not frame:IsForbidden() and frame:IsVisible()
end

local function token(plate)
    return plate.GetUnit and public(plate:GetUnit()) or public(plate.unitToken) or public(plate.namePlateUnitToken)
end

local function enemyPlate(unit)
    if not public(UnitExists(unit)) or not public(UnitCanAttack("player", unit)) or public(UnitIsDeadOrGhost(unit)) then return end
    local resolved, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
    if resolved and plate then
        if usable(plate) then return plate end
        return
    end
    -- Some builds resolve only nameplateN tokens, not aliases like softenemy.
    -- Never match by display name: a pack may have several identical mobs.
    for _, candidate in ipairs(C_NamePlate.GetNamePlates()) do
        if usable(candidate) then
            local id = token(candidate)
            if id then
                local ok, same = pcall(UnitIsUnit, id, unit)
                if ok and public(same) then return candidate end
            end
        end
    end
end

local function clear(m)
    if not m.plate then return end
    m:Hide()
    m:ClearAllPoints()
    m.plate, m.unit, m.anchor = nil, nil, nil
end

local function place(m, plate)
    if not plate then return clear(m) end
    local frame = plate.UnitFrame
    local bar = usable(frame) and frame.healthBar
    local anchor = usable(bar) and bar or plate
    local dy = BC.db.offset
    if m.anchor ~= anchor or m.dy ~= dy then
        m:ClearAllPoints()
        m:SetPoint("BOTTOM", anchor, "TOP", 0, dy)
        m.anchor, m.dy = anchor, dy
    end
    if m.plate and m.plate ~= plate and m.elapsed then
        -- Show the broad face first on a new target, never an edge-on sliver.
        stop(m)
        start(m)
    end
    m.plate, m.unit = plate, token(plate)
    m:Show()
end

function BC.Detach(unit)
    unit = public(unit)
    -- Release immediately, before the client can reuse the same frame.
    if not unit or not lock.unit or lock.unit == unit then clear(lock) end
    if not unit or not soft.unit or soft.unit == unit then clear(soft) end
end

function BC.RefreshMarkers(restyle)
    if restyle then BC.Style(lock); BC.Style(soft) end
    local db = BC.db
    local preview = (db.free or BC.CastingActive()) and db.preview and BC.Gamepad()
    local hard = (db.lock or preview) and enemyPlate("target")
    local unit = preview and BC.PreviewUnit()
    local candidate = unit and enemyPlate(unit)
    place(lock, db.lock and hard)
    -- Even with the gold marker disabled, a locked enemy is not a candidate.
    place(soft, candidate ~= hard and candidate)
end
