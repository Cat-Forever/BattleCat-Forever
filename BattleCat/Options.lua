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
    freeTip = "Aim at another enemy without losing your lock. Changes made in combat apply after combat.",
    tip = "On press: hostile mouseover → soft enemy → normal cast. Independent of friendly targeting.",
    party = "Friendly soft target", stick = "Healing Stick", dpad = "Party D-Pad",
    speed = "Healing Stick speed", speeds = {"Normal", "Fast", "Fastest"},
    solo = "Solo raid test", soloPreset = "Test raid size", soloCount = "%d players",
    soloTip = "Choose 5, 10, 20 or 40 native raid frames while solo, all assigned to you. In the five-player test, the first slot is self and the second simulates focus. Use LB + Left or Right to navigate. Hidden in groups and Edit Mode. Changes apply after combat.",
    partyTip = "Grouped: LB + Up / RB + Up targets the previous / next member directly. LB + Right: Healing Stick. LB + Left: Party D-Pad. Repeat to turn off. Hold the right stick to repeat steps. Speed changes apply after combat.",
    pending = "Soft targeting will update after combat.", off = "Soft targeting is managed by the game or another addon.",
    pad = "Switch to the gamepad interface to use independent soft targeting.",
    disabled = "The game or another addon has disabled soft targeting while locked.",
    conflict = "Independent targeting is unavailable. Check other targeting addons.",
    active = "|cff76ebc7Independent soft targeting is active.|r",
    help = "/bcat   •   /bcat free|preview|lock|spin|harmful|double on|off   •   /bcat solo on|off|5|10|20|40   •   /bcat size 46   •   /bcat offset 22   •   /bcat speed normal|fast|fastest   •   /bcat reset",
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
        freeTip = "锁定后仍可用准星预选另一名敌人。战斗中的更改将在脱战后生效。",
        tip = "开启后按技能键：准星指向的敌人 → 软目标 → 原施法逻辑。与友方软目标独立。",
        party = "友方软目标", stick = "治疗摇杆", dpad = "队伍方向键",
        speed = "治疗摇杆速度", speeds = {"普通", "快", "最快"},
        solo = "单人测试团队框体", soloPreset = "测试人数", soloCount = "%d 人",
        soloTip = "单人时可显示 5、10、20 或 40 个原生团队成员框体，全部指向自己。5 人测试中 第一格是自己，第二格模拟焦点。按 LB + 左或右开启选人。入队或进入编辑模式时隐藏。战斗中修改将在脱战后生效。",
        partyTip = "组队时 LB + 上 / RB + 上直接锁定上一位 / 下一位队员。LB + 右：治疗摇杆。LB + 左：队伍方向键。再按一次关闭。速度影响持续推动右摇杆时的选人频率，战斗中修改将在脱战后生效。",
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
        freeTip = "鎖定後仍可用準星預選另一名敵人。戰鬥中的變更會在脫離戰鬥後生效。",
        tip = "開啟後按技能鍵：準星指向的敵人 → 軟目標 → 原施法邏輯。與友方軟目標獨立。",
        party = "友方軟目標", stick = "治療搖桿", dpad = "隊伍方向鍵",
        speed = "治療搖桿速度", speeds = {"普通", "快", "最快"},
        solo = "單人測試團隊框架", soloPreset = "測試人數", soloCount = "%d 人",
        soloTip = "單人時可顯示 5、10、20 或 40 個原生團隊成員框架，全部指向自己。5 人測試中 第一格是自己，第二格模擬焦點。按 LB + 左或右開啟選人。入隊或進入編輯模式時隱藏。戰鬥中修改將在脫離戰鬥後生效。",
        partyTip = "組隊時 LB + 上 / RB + 上直接鎖定上一位 / 下一位隊員。LB + 右：治療搖桿。LB + 左：隊伍方向鍵。再按一次關閉。速度影響持續推動右搖桿時的選人頻率，戰鬥中修改將在脫離戰鬥後生效。",
        pending = "獨立軟目標設定將在脫離戰鬥後生效。", off = "軟目標交由遊戲或其他插件管理。",
        pad = "切換到手把介面後，才能使用獨立軟目標。",
        disabled = "遊戲或其他插件已關閉敵方軟目標，或限制了鎖定時的軟目標。",
        conflict = "獨立軟目標未生效，請檢查其他選敵插件的設定。",
        active = "|cff76ebc7獨立軟目標已生效。|r", help = L.help,
    }
end
if locale == "zhCN" then
    L.double = "双击扳机动作条（预览）"
    L.doubleTip = "第 1 页双击 LT 或 RT 并按住第二下，使用或编辑第 3 页同侧的 8 个技能。完整模式常驻两侧，简洁模式按需显示。战斗中更改需脱战生效。"
    L.doubleConflict = "另一个手柄插件已加载，双击功能暂停。"
elseif locale == "zhTW" then
    L.double = "連按兩次扳機快捷列（預覽）"
    L.doubleTip = "在第 1 頁連按兩次 LT 或 RT 並按住第二下，使用或編輯第 3 頁同側的 8 個技能。戰鬥中變更需脫戰生效。"
    L.doubleConflict = "另一個手把插件已載入，暫停此功能。"
else
    L.double = "Double-tap bars (preview)"
    L.doubleTip = "On page 1, double-tap LT or RT and hold to use or edit that side of page 3. Changes apply after combat."
    L.doubleConflict = "Paused while another controller addon is loaded."
end
BC.L = L

local panel
local checks, values, settings = {}, {}, {}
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

local function soloOptions()
    local choices = Settings.CreateControlTextContainer()
    for index, count in ipairs(BC.soloSizes) do
        choices:Add(index, L.soloCount:format(count))
    end
    return choices:GetData()
end

local function valueText(key, v)
    local index = math.floor(v + .5)
    if key == "speed" then return L.speeds[index] end
    if key == "soloPreset" then return tostring(BC.soloSizes[index]) end
    return ("%.0f"):format(v)
end

local function stepper(key, x, y)
    local step = (key == "speed" or key == "soloPreset") and 1 or 2
    local width = key == "speed" and 80 or 42
    label(panel, "GameFontNormal", L[key], x, y+5)
    values[key] = label(panel, "GameFontHighlight", "", x+142, y+5)
    values[key]:SetWidth(width)
    button(x+112, y, 30, "-", function() BC.Save(key, BC.db[key]-step) end)
    button(x+142+width, y, 30, "+", function() BC.Save(key, BC.db[key]+step) end)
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
    for k, text in pairs(values) do text:SetText(valueText(k, db[k])) end
    preview(panel.hard, db.lock)
    preview(panel.soft, (db.free or BC.CastingActive()) and db.preview)
    panel.status:SetText(BC.Status())
    panel.castStatus:SetText((panel.castPrefix or "") .. BC.CastStatus())
end

local function artwork()
    local icon = panel:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 16, -9)
    icon:SetSize(58, 58)
    icon:SetTexture(BC.path .. "BattleCat.tga")
    local bg = panel:CreateTexture(nil, "BACKGROUND")
    bg:SetPoint("TOPLEFT", 20, -72)
    bg:SetSize(502, 194)
    bg:SetColorTexture(.025, .055, .095, .84)
    panel.hard, panel.soft = sample(70, true), sample(316, false)
    panel:SetScript("OnShow", BC.RefreshPanel)
end

-- Only the read-only sample uses a custom row. All interactive rows belong
-- to the game's SettingsList, which supplies the controller focus and keys.
local function initPreview(_, frame)
    panel = frame
    if not panel.hard then
        artwork()
        panel.castPrefix = L.harmful .. ":  "
        panel.status = label(panel, "GameFontNormal", "", 84, 10)
        panel.castStatus = label(panel, "GameFontHighlightSmall", "", 84, 41)
        for _, text in ipairs({panel.status, panel.castStatus}) do
            text:SetWidth(440)
            text:SetJustifyH("LEFT")
        end
    end
    BC.RefreshPanel()
end

local function legacyCanvas()
    panel = CreateFrame("Frame")
    panel:Hide()
    artwork()
    label(panel, "GameFontNormalLarge", "|cffffcd73Battle|rCat", 84, 13)
    local hint = label(panel, "GameFontHighlightSmall", L.hint, 84, 40)
    hint:SetJustifyH("LEFT")
    hint:SetWidth(440)
    check("free", 24, 269)
    check("preview", 24, 301)
    check("lock", 284, 269)
    check("spin", 284, 301)
    stepper("size", 28, 338)
    stepper("offset", 288, 338)
    check("harmful", 24, 379)
    panel.castStatus = label(panel, "GameFontNormalSmall", "", 286, 388)
    panel.castStatus:SetWidth(230)
    panel.castStatus:SetJustifyH("LEFT")
    local rule = label(panel, "GameFontHighlightSmall", L.tip, 28, 414)
    rule:SetWidth(490)
    rule:SetJustifyH("LEFT")
    panel.status = label(panel, "GameFontNormal", "", 28, 451)
    panel.status:SetJustifyH("LEFT")
    panel.status:SetWidth(348)
    button(386, 448, 116, L.reset, function() BC.Save("reset") end)
    stepper("speed", 28, 485)
    check("solo", 292, 483)
    stepper("soloPreset", 296, 518)
    check("double", 24, 518)
    return Settings.RegisterCanvasLayoutCategory(panel, name)
end

-- Slash commands (including reset) also update an already visible slider or checkbox.
function BC.NotifyOptions(key)
    for field, setting in pairs(settings) do
        if (key == field or key == "reset") and setting.NotifyUpdate then setting:NotifyUpdate() end
    end
end

function BC.CreateOptions(defaults, bounds)
    if BC.category or not (Settings and Settings.RegisterAddOnCategory) then return end
    if Settings.RegisterVerticalLayoutCategory and Settings.RegisterProxySetting and Settings.VarType
        and Settings.CreateCheckbox and Settings.CreateSliderOptions and Settings.CreateSlider then
        local category, layout = Settings.RegisterVerticalLayoutCategory(name)
        BC.category = category
        if layout and Settings.CreateElementInitializer then
            local row = Settings.CreateElementInitializer("BattleCatPreviewTemplate", {})
            row.InitFrame = initPreview
            layout:AddInitializer(row)
        end
        local function add(key, tooltip)
            local range = bounds[key]
            local kind = range and Settings.VarType.Number or Settings.VarType.Boolean
            local setting = Settings.RegisterProxySetting(category, "BATTLECAT_" .. key:upper(), kind,
                L[key], defaults[key], function() return BC.db[key] end, function(v) BC.Save(key, v, true) end)
            settings[key] = setting
            if not range then return Settings.CreateCheckbox(category, setting, tooltip) end
            if key == "soloPreset" and Settings.CreateDropdown and Settings.CreateControlTextContainer then
                return Settings.CreateDropdown(category, setting, soloOptions, tooltip)
            end
            local options = Settings.CreateSliderOptions(range[1], range[2], 1)
            if options.SetLabelFormatter and MinimalSliderWithSteppersMixin and MinimalSliderWithSteppersMixin.Label then
                options:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(v)
                    return valueText(key, v)
                end)
            end
            Settings.CreateSlider(category, setting, options, tooltip)
        end
        add("solo", L.soloTip)
        add("soloPreset", L.soloTip)
        add("free", L.freeTip)
        add("preview", L.hint)
        add("lock", L.hint)
        add("spin")
        add("size")
        add("offset")
        add("harmful", L.castNeedsPad .. " " .. L.tip)
        add("speed", L.partyTip)
        add("double", L.doubleTip)
    elseif Settings.RegisterCanvasLayoutCategory then
        BC.category = legacyCanvas()
    else
        return
    end
    Settings.RegisterAddOnCategory(BC.category)
end
