-- Native raid fixture for friends.lua. Supply the XML children normally created
-- by the client. With FOREVER_UI use Blizzard's setup, name/color, group
-- sizing and flow code; actual widget rendering still requires a running game.
local client, Frame, object = ...
local function noop() end
local function no() return false end
local function yes() return true end
function geterrorhandler()return function(err)error(err)end end
-- The 1.60.1 client makes both returns of UnitInRange secret. Lua 5.1
-- cannot model secret booleans, so reject the whole call on the preview.
function UnitInRange()error('checkedRange: secret boolean in addon context')end
function UnitGetIncomingHeals()error('secret heal prediction')end
local function opaque()return setmetatable({}, {__lt=error, __le=error, __add=error, __sub=error})end
local hp,maxHP,power,maxPower=opaque(),opaque(),opaque(),opaque()
function UnitHealth()return hp end
function UnitHealthMax()return maxHP end
function UnitPower()return power end
function UnitPowerMax()return maxPower end
function Frame:SetMinMaxValues(_,maxValue)self.maxValue=maxValue end
function Frame:SetValue(value)self.value=value end
function Frame:GetValue()error('read back a secret bar value')end
function Frame:GetMinMaxValues()error('read back secret bar bounds')end
function Frame:UnregisterAllEvents()self.events={}end
function Frame:GetStatusBarColor()return 0,0,0 end
Frame.SetStatusBarColor=noop
GROUP_NUMBER='Group %d';MEMBERS_PER_RAID_GROUP=5
CompactRaidGroupTypeEnum={Raid=1,Party=2,Arena=3}
CompactRaidFrameContainer=object(UIParent)
CompactRaidFrameContainer:Hide()
CompactRaidFrameContainer.groupMode='discrete'
CompactRaidFrameContainer.flowOrientation='vertical'
function CompactRaidFrameContainer:GetGroupMode()return self.groupMode end
EditModeManagerFrame={
    IsEditModeActive=function(self)return self.editing end,
    ShouldRaidFrameUseHorizontalRaidGroups=function()return CompactRaidFrameContainer.flowOrientation=='horizontal' end,
    ShouldRaidFrameDisplayBorder=no,
    GetRaidFrameWidth=function()return 93 end, GetRaidFrameHeight=function()return 42 end,
    GetRaidFrameIconScale=function()return 1 end,GetRaidFrameAuraOrganizationType=function()return 0 end,
}
function Frame:SetSize(w,h)self.w=w;self.h=h end
function Frame:SetScale(scale)self.scale=scale end
UIParent:SetSize(1280,720)
function Frame:GetWidth()return self.w end
function Frame:GetHeight()return self.h end
function Frame:GetName()return self.frameName end
function Frame:SetID(id)self.id=id end
function Frame:IsShown()return self.shown end
function Frame:GetStatusBarTexture()return self end
function Frame:GetFont()return 'default',12 end
for _,k in ipairs({'UnregisterEvent','SetFormattedText','RegisterUnitEvent','SetClampedToScreen','SetDrawLayer',
    'SetShouldAdjustHealthBarAnchor','InitializeMaxHealthLossBar','SetBlendMode','SetJustifyH','SetFontHeight',
    'UpdatePrivateAuras','SetDebuffBorderScale','SetBuffBorderScale','SetDebuffAuraSize','SetBuffAuraSize',
    'SetBigDefensiveAuraSize','SetAuraOrganizationType','SetPowerBarUsedHeight','SetGUIDMatch','SetAlpha','Disable'}) do Frame[k]=noop end
local create=CreateFrame
function CreateFrame(kind,name,parent,template)
    local f=create(kind,name,parent,template)
    f.template,f.frameName=template,name
    if template=='CompactRaidGroupTemplate' then
        f.groupType=CompactRaidGroupTypeEnum.Raid;f.minUnitFrames=1;f.isFlowGroup=true
        f.title=object(f);f.title.h=14;f.borderFrame=object(f);f.memberUnitFrames={}
        for i=1,5 do
            f.memberUnitFrames[i]=CreateFrame('Button',name..'Member'..i,f,'CompactRaidGroupUnitFrameTemplate')
        end
        CompactRaidGroup_OnLoad(f)
    elseif template=='CompactRaidGroupUnitFrameTemplate' then
        for _,key in ipairs({'healthBar','powerBar','selectionHighlight','aggroHighlight','TempMaxHealthLoss','myHealPrediction','otherHealPrediction','totalAbsorb',
            'overAbsorbGlow','overHealAbsorbGlow','totalAbsorbOverlay','roleIcon','name','statusText','readyCheckIcon',
            'centerStatusIcon','pingIconFrame'}) do f[key]=object(f) end
        if client then
            CompactUnitFrame_OnLoad(f)
            f:SetScript('OnShow',CompactUnitFrame_OnShow)
            f:SetScript('OnHide',CompactUnitFrame_OnHide)
        end
    end
    return f
end
if client then
    tinsert=table.insert;min=math.min;max=math.max
    function Clamp(x,low,high)return math.max(low,math.min(high,x)) end
    InputUtil={IsGamepadUIEnabled=function()return true end}
    GameRulesUtil={ShouldShowNamePlateCastBar=no}
    ShouldShowRaidFrames=no;ArenaUtil={IsArenaUnit=no};IsUnitInRaid=no;UnitIsGameObject=no
    Enum.RaidAuraOrganizationType={Legacy=0,BuffsTopDebuffsBottom=1,BuffsRightDebuffsLeft=2}
    Enum.EditModeUnitFrameSetting={};TextureKitConstants={};SetTextureWithAddressModeOptions=noop
    Enum.GameRule={};Enum.GameMode={Plunderstorm=1}
    C_GameRules={IsGameRuleActive=no,GetActiveGameMode=function()return 0 end}
    DefaultCompactUnitFrameOptions={displayName=true,useClassColors=true,fadeOutOfRange=true}
    UnitIsConnected,UnitIsDead,UnitIsPlayer,UnitInPartyIsAI=yes,no,yes,no
    GetUnitName=UnitName;C_Commentator={IsSpectating=no};UnitFrameUtil={UpdateUnitFrameRoleIcon=noop}
    function UnitClass()return 'Priest','PRIEST'end
    RAID_CLASS_COLORS={PRIEST={r=1,g=1,b=1}}
    function UnitPowerType()return 0,'MANA'end
    GetUnitPowerBarInfo=noop;PowerBarColor={MANA={r=0,g=0,b=1}}
    function CreateFromMixins()return {} end
    function CreateColor()return {GetRGBA=noop} end
    assert(loadfile(client..'/Blizzard_FrameXMLBase/FlowContainer.lua'))()
    assert(loadfile(client..'/Blizzard_UnitFrame/Shared/CompactUnitFrame.lua'))()
    assert(loadfile(client..'/Blizzard_UnitFrame/Shared/CompactRaidGroup.lua'))()
    local ok,err=pcall(CompactUnitFrame_UpdateInRange,{optionTable=DefaultCompactUnitFrameOptions,displayedUnit='player'})
    assert(not ok and err:find('checkedRange'),'fixture must catch the range regression')
else
    function FlowContainer_RemoveAllObjects(f)f.flowFrames={} end
    FlowContainer_Initialize=FlowContainer_RemoveAllObjects
    FlowContainer_PauseUpdates=noop;FlowContainer_ResumeUpdates=noop
    FlowContainer_SetOrientation=noop;FlowContainer_SetMaxPerLine=noop
    function FlowContainer_AddObject(f,child)table.insert(f.flowFrames,child) end
    function FlowContainer_GetUsedBounds()return 186,224 end
    function DefaultCompactUnitFrameSetup(f)f.updateAllSetupFunc=DefaultCompactUnitFrameSetup;f:SetSize(93,42)end
    function CompactUnitFrame_UpdateName(f)f.name:SetText(UnitName(f.unit))end
    CompactUnitFrame_UpdatePowerColor=noop;CompactUnitFrame_UpdateHealthColor=noop
    CompactUnitFrame_UpdateRoleIcon=noop;CompactRaidGroup_UpdateBorder=noop
    function CompactRaidGroup_OnLoad(f)for _,m in ipairs(f.memberUnitFrames)do m.groupType=f.groupType end end
end
function CompactUnitFrame_UpdateAll()error('full raid updater must not run on preview frames')end
