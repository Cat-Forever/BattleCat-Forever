local name, BC = ...
local locale = GetLocale()
local L = {
    free = "Independent soft target", preview = "Show soft target", lock = "Show locked target", spin = "Animate markers",
    harmful = "Soft casting · Harmful only", castOff = "|cff9aacc2Off by default|r",
    castOn = "|cff76ebc7Active on native gamepad bars|r", castNeedsPad = "Requires gamepad UI and independent targeting.",
    noBars = "Gamepad bars unavailable. Normal casts only.",
    pendingOn = "Off until combat ends.", pendingOff = "Still active until combat ends.",
    size = "Marker size", offset = "Height", reset = "Defaults", hardLabel = "Locked", softLabel = "Candidate",
    hint = "Enable enemy nameplates. Solid gold marks your lock. Hollow blue marks the candidate.",
    tip = "On press: hostile mouseover → soft enemy → normal cast. Heals and macros stay unchanged.",
    pending = "Soft targeting will update after combat.", off = "Soft targeting is managed by the game or another addon.",
    pad = "Switch to the gamepad interface to use independent soft targeting.",
    disabled = "The game or another addon has disabled soft targeting while locked.",
    conflict = "Independent targeting is unavailable. Check other targeting addons.",
    active = "|cff76ebc7Independent soft targeting is active.|r",
    help = "/bcat   •   /bcat free|preview|lock|spin|harmful on|off   •   /bcat size 46   •   /bcat offset 22   •   /bcat reset",
}
if locale == "zhCN" then
    L = {
        free = "独立软目标", preview = "显示软目标提示", lock = "显示锁定提示", spin = "标记动画",
        harmful = "软目标施法（仅敌对技能）", castOff = "|cff9aacc2已关闭（默认）|r",
        castOn = "|cff76ebc7原生手柄动作条已启用|r", castNeedsPad = "需启用独立软目标并切到手柄界面。",
        noBars = "手柄动作条不可用，沿用原施法逻辑。",
        pendingOn = "当前关闭，脱战后开启。", pendingOff = "当前仍开启，脱战后关闭。",
        size = "标记大小", offset = "垂直偏移", reset = "恢复默认", hardLabel = "已锁定", softLabel = "软目标",
        hint = "请开启敌方姓名板。金色实心为锁定目标，蓝色空心为候选目标，重合时只显示金色。",
        tip = "开启后按技能键：准星指向的敌人 → 软目标 → 原施法逻辑。治疗和宏不变。",
        pending = "独立软目标设置将在脱战后生效。", off = "软目标交由游戏或其他插件管理。",
        pad = "切换到手柄界面后，才能使用独立软目标。",
        disabled = "游戏或其他插件已关闭敌方软目标，或限制了锁定时的软目标。",
        conflict = "独立软目标未生效，请检查其他选敌插件的设置。",
        active = "|cff76ebc7独立软目标已生效。|r", help = L.help,
    }
elseif locale == "zhTW" then
    L = {
        free = "獨立軟目標", preview = "顯示軟目標提示", lock = "顯示鎖定提示", spin = "標記動畫",
        harmful = "軟目標施法（僅敵對技能）", castOff = "|cff9aacc2已關閉（預設）|r",
        castOn = "|cff76ebc7原生手把快捷列已啟用|r", castNeedsPad = "需啟用獨立軟目標並切到手把介面。",
        noBars = "手把快捷列不可用，沿用原施法邏輯。",
        pendingOn = "目前關閉，脫離戰鬥後開啟。", pendingOff = "目前仍開啟，脫離戰鬥後關閉。",
        size = "標記大小", offset = "垂直偏移", reset = "恢復預設", hardLabel = "已鎖定", softLabel = "軟目標",
        hint = "請開啟敵方名條。金色實心為鎖定目標，藍色空心為候選目標，重合時只顯示金色。",
        tip = "開啟後按技能鍵：準星指向的敵人 → 軟目標 → 原施法邏輯。治療和巨集不變。",
        pending = "獨立軟目標設定將在脫離戰鬥後生效。", off = "軟目標交由遊戲或其他插件管理。",
        pad = "切換到手把介面後，才能使用獨立軟目標。",
        disabled = "遊戲或其他插件已關閉敵方軟目標，或限制了鎖定時的軟目標。",
        conflict = "獨立軟目標未生效，請檢查其他選敵插件的設定。",
        active = "|cff76ebc7獨立軟目標已生效。|r", help = L.help,
    }
end
BC.L = L

local panel, status, castStatus, hard, soft
local checks, values = {}, {}
local function label(parent, font, title, x, y)
    local text = parent:CreateFontString(nil, "OVERLAY", font)
    text:SetPoint("TOPLEFT", x, -y)
    text:SetText(title)
    return text
end

local function button(x, y, w, text, fn)
    local b = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    b:SetPoint("TOPLEFT", x, -y)
    b:SetSize(w, 26)
    b:SetText(text)
    b:SetScript("OnClick", fn)
end

local function check(key, x, y)
    local b = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
    b:SetPoint("TOPLEFT", x, -y)
    b:SetSize(30, 30)
    b:SetHitRectInsets(0, -180, 0, 0)
    label(b, "GameFontHighlight", L[key], 32, 7)
    b:SetScript("OnClick", function(self) BC.Save(key, not not self:GetChecked()) end)
    checks[key] = b
end

local function stepper(key, x, y)
    label(panel, "GameFontNormal", L[key], x, y+5)
    values[key] = label(panel, "GameFontHighlight", "", x+142, y+5)
    values[key]:SetWidth(42)
    button(x+112, y, 30, "-", function() BC.Save(key, BC.db[key]-2) end)
    button(x+184, y, 30, "+", function() BC.Save(key, BC.db[key]+2) end)
end

local function sample(x, isLock)
    local bar = CreateFrame("Frame", nil, panel)
    bar:SetPoint("TOPLEFT", x, -224)
    bar:SetSize(154, 20)
    local bg = bar:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(.08, .04, .07, 1)
    local fill = bar:CreateTexture(nil, "ARTWORK")
    fill:SetPoint("TOPLEFT", 2, -2)
    fill:SetSize(isLock and 119 or 150, 16)
    fill:SetColorTexture(.67,.12,.16,1)
    local text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    text:SetPoint("CENTER")
    text:SetText(isLock and L.hardLabel or L.softLabel)
    local marker = BC.NewMarker(panel, isLock)
    marker.bar = bar
    return marker
end

local function preview(marker, visible)
    BC.Style(marker)
    marker:ClearAllPoints()
    marker:SetPoint("BOTTOM", marker.bar, "TOP", 0, BC.db.offset)
    marker:SetShown(visible)
    marker.bar:SetAlpha(visible and 1 or .4)
end

function BC.RefreshPanel()
    if not panel or not panel:IsVisible() then return end
    local db = BC.db
    for k, b in pairs(checks) do b:SetChecked(db[k]) end
    for k, text in pairs(values) do text:SetText(tostring(db[k])) end
    preview(hard, db.lock)
    preview(soft, (db.free or BC.CastingActive()) and db.preview)
    status:SetText(BC.Status())
    castStatus:SetText(BC.CastStatus())
end

function BC.CreateOptions()
    if not Settings or not Settings.RegisterCanvasLayoutCategory then return end
    panel = CreateFrame("Frame")
    panel:Hide()
    local icon = panel:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 16, -9)
    icon:SetSize(58, 58)
    icon:SetTexture(BC.path .. "BattleCat.tga")
    label(panel, "GameFontNormalLarge", "|cffffcd73Battle|rCat", 84, 13)
    local hint = label(panel, "GameFontHighlightSmall", L.hint, 84, 40)
    hint:SetJustifyH("LEFT")
    hint:SetWidth(440)
    local bg = panel:CreateTexture(nil, "BACKGROUND")
    bg:SetPoint("TOPLEFT", 20, -72)
    bg:SetSize(502, 194)
    bg:SetColorTexture(.025, .055, .095, .84)
    hard, soft = sample(70, true), sample(316, false)
    check("free", 24, 269)
    check("preview", 24, 301)
    check("lock", 284, 269)
    check("spin", 284, 301)
    stepper("size", 28, 338)
    stepper("offset", 288, 338)
    check("harmful", 24, 379)
    castStatus = label(panel, "GameFontNormalSmall", "", 286, 388)
    castStatus:SetWidth(230)
    castStatus:SetJustifyH("LEFT")
    local rule = label(panel, "GameFontHighlightSmall", L.tip, 28, 414)
    rule:SetWidth(490)
    rule:SetJustifyH("LEFT")
    status = label(panel, "GameFontNormal", "", 28, 451)
    status:SetJustifyH("LEFT")
    status:SetWidth(348)
    button(386, 448, 116, L.reset, function() BC.Save("reset") end)
    panel:SetScript("OnShow", BC.RefreshPanel)
    BC.category = Settings.RegisterCanvasLayoutCategory(panel, name)
    Settings.RegisterAddOnCategory(BC.category)
end
