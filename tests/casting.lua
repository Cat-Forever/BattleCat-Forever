-- Lua 5.1. Set FOREVER_UI to the path of an extracted Blizzard Interface/AddOns
-- tree to also run the client's SecureTemplates.lua click code (no live game).
local BC = {db={free=true, harmful=false}, Gamepad=function()return true end,L={}}
local protected, hooked, calls, checks = false, 0, 0, 0
local last, focus, overwrite
local slots = {
    [200]={'spell',1000}, [201]={'spell',1001}, [202]={'spell',1002},
    [203]={'macro',1000}, [204]={'item',1000}, [205]={'spell',1000,'assistedcombat'},
    [206]={'spell',6603}, [207]={'spell',75}, [208]={'spell',1003}, [209]={'spell',1000,'pet'},
}
local mobs={}
local function eq(actual,want,msg)
    checks=checks+1
    assert(actual==want, msg..': got '..tostring(actual)..', expected '..tostring(want))
end
local function noop() end
local function no() return false end
function InCombatLockdown() return protected end
function GetActionInfo(slot) return unpack(slots[slot] or {}) end
function UnitExists(u) return mobs[u]~=nil end
function UnitCanAttack(_,u) return mobs[u]=='hostile' end
function SecureCmdOptionParse(rule)
    for u, value in rule:gmatch('%[@(%w+),harm,nodead%]%s+(%w+)') do
        if mobs[u]=='hostile' then return value end
    end
end
function IsModifiedClick(key) return key==focus end
function IsSpellHarmful(id) return id~=1001 end
function IsSpellHelpful(id) return id==1001 or id==1002 end
function IsPressHoldReleaseSpell(id) return id==1003 end
local Frame={}
Frame.__index=Frame
function Frame:GetAttribute(key,name,suffix)
    if name then return self.attrs[key..name..suffix] or self.attrs['*'..name..suffix] or self.attrs[name] end
    return self.attrs[key]
end
function Frame:GetEffectiveAttribute(k,button) return self:GetAttribute('',k,button=='LeftButton' and '1' or '2') end
function Frame:SetAttribute(k,v)
    if self.header then assert(not protected) end
    self.attrs[k]=v
end
function Frame:IsProtected()return true,true end
function Frame:IsForbidden()return false end
function Frame:GetID() return self.id end
function Frame:GetGamepadPageUnitSlotID() return self.slot end
function Frame:CalculateAction(button) return self:GetID() end
function CreateFrame(_,_,_,template)
    assert(template=='SecureHandlerStateTemplate' and not protected)
    return setmetatable({attrs={},header=true},Frame)
end
local bar={actionButtons={}}
for i=1,8 do
    bar.actionButtons[i]=setmetatable({slot=i,id=200,attrs={type='action',actionpage=1,useOnKeyDown=true}},Frame)
end
local b=bar.actionButtons[1]
GamepadMainActionBarFrame={PageUnit={GetPageableActionBarsInIndexOrder=function()return {bar}end}}
GamepadActionBarBindingUtil={IsBindablePageUnitSlotID=function(i)return i<=4 end}
function UseAction(slot,u)
    calls=calls+1;last=u
    if overwrite then b.attrs['*unit1']='party2' end
end
local client=os.getenv('FOREVER_UI')
if client then
    function GetFrameMetatable()return {__index=Frame}end
    function CopyTable(t)return t end
    SecureActionButtonMixin={};NUM_ACTIONBAR_BUTTONS=12
    IsAltKeyDown,IsControlKeyDown,IsShiftKeyDown=no,no,no
    UnitHasVehicleUI,UnitCanAssist,GetCVarBool=no,no,no
    SpellCanTargetItem,SpellCanTargetItemID=no,no
    SpellFlyout={Hide=noop};GetCursorInfo=noop
    function securecallfunction(fn,...) return fn(...) end
    assert(loadfile(client..'/Blizzard_FrameXML/SecureTemplates.lua'))()
    Frame.CalculateAction=SecureActionButtonMixin.CalculateAction
    Frame.GetEffectiveAttribute=SecureButton_GetModifiedAttribute
else
    function SecureActionButton_OnClick(f,key,down)
        if down then UseAction(f:GetID(),f:GetEffectiveAttribute('unit',key)) end
    end
end
function SecureHandlerWrapScript(f,script,h,pre,post)
    assert(not protected and script=='OnClick' and not f.click)
    local env={control=h, IsModifiedClick=IsModifiedClick, IsSpellHarmful=IsSpellHarmful,
        IsSpellHelpful=IsSpellHelpful, IsPressHoldReleaseSpell=IsPressHoldReleaseSpell,
        GetActionInfo=GetActionInfo, SecureCmdOptionParse=SecureCmdOptionParse}
    local function snippet(args,s)
        assert(not s:find('[{}]') and not s:find('function'))
        return setfenv(assert(loadstring('return function('..args..') '..s..' end'))(),env)
    end
    local start=snippet('self,button,down',pre)
    local finish=snippet('self,message,button,down',post)
    f.click=function(key,down)
        local newKey,message=start(f,key,down)
        assert(newKey==nil,'must not suppress or replace the native press')
        SecureActionButton_OnClick(f,key,down,true,true)
        if message~=nil then finish(f,message,key,down) end
    end
    hooked=hooked+1
end
assert(loadfile('BattleCat/Casting.lua'))('BattleCat',BC)
BC.ApplyCasting();eq(hooked,0,'off at first load')
BC.db.harmful=true;BC.ApplyCasting();BC.ApplyCasting()
eq(hooked,4,'hook each bindable button once, not reserved slots')
eq(BC.CastingActive(),true,'activated')
local function cast(slot,expected,reason,key)
    local count=calls
    local old=b.attrs['*unit1']
    b.id=slot
    b.click(key or 'LeftButton',true);b.click(key or 'LeftButton',false)
    eq(calls,count+1,reason..' exactly one cast')
    eq(last,expected,reason)
    eq(b.attrs['*unit1'],overwrite and 'party2' or old,reason..' cleanup')
end
protected=true;mobs.target='hostile';mobs.softenemy='hostile'
cast(200,'softenemy','locked and soft')
mobs.mouseover='hostile';cast(200,'mouseover','crosshair first')
mobs.mouseover='friendly';cast(200,'softenemy','ignore friendly')
mobs.mouseover='dead';cast(200,'softenemy','ignore corpse')
mobs.softenemy='dead';cast(200,nil,'no eligible candidate')
mobs.mouseover=nil;mobs.softenemy='hostile';mobs.target=nil;cast(200,'softenemy','without hard target')
for i,name in ipairs({'heal','dual-use','macro','item','assisted','attack','auto shot','hold-release','pet'}) do cast(200+i,nil,name) end
focus='FOCUSCAST';cast(200,nil,'explicit focus');focus='SELFCAST';cast(200,nil,'explicit self');focus=nil
cast(200,nil,'right click','RightButton')
b.attrs['*unit1']='party1';mobs.party1='friendly';cast(200,'party1','existing unit');b.attrs['*unit1']=nil
b.attrs.pressAndHoldAction=true;cast(200,nil,'press and hold');b.attrs.pressAndHoldAction=nil
overwrite=true;cast(200,'softenemy','do not overwrite newer unit');overwrite=false;b.attrs['*unit1']=nil
BC.db.harmful=false;BC.ApplyCasting();cast(200,'softenemy','combat still uses prior state')
protected=false;BC.ApplyCasting();cast(200,nil,'after disabling')
print('Casting: '..checks..' checks passed ('..(client and 'client SecureTemplates' or 'mock click')..')')
