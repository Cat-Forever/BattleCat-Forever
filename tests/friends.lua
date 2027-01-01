-- Lua 5.1. With FOREVER_UI, exercise the real secure wrappers, action template
-- and driver. Frame handles, input events and hardware still have to be mocked.
local client = os.getenv('FOREVER_UI')
local combat, pad, calls, checks, nativeTarget, modified = false, true, 0, 0, 'enemy'
local last, header, pass, stop
local function eq(got, expected, why)
    checks=checks+1
    assert(got==expected, why..': '..tostring(got)..' ~= '..tostring(expected))
end
local function noop() end
local function no() return false end
local function yes() return true end
function InCombatLockdown() return combat end
local units={player='P',party1='A',party2='B',party3='C',party4='D',softenemy='enemy'}
local raid, count = false, 4
function IsInRaid() return raid end
function IsInGroup() return raid or count>0 end
local ring
function GetNumSubgroupMembers() return count end
function GetNumGroupMembers() return count end
function GetRaidRosterInfo(i) return 'r'..i,0,math.ceil(i/5) end
function UnitGroupRolesAssigned(u) return units[u]=='C' and 'TANK' or 'NONE' end
function UnitGUID(u) if u=='target' then return nativeTarget end; return units[u] end
UnitName=UnitGUID
function UnitIsUnit(a,b) return UnitGUID(a)==UnitGUID(b) end
function UnitExists(u) return UnitGUID(u)~=nil end
function UnitCanAssist(_,u) return UnitExists(u) and UnitGUID(u)~='enemy' end
function UnitCanAttack(_,u) return UnitGUID(u)=='enemy' end
function SecureCmdOptionParse(body)
    if body=='[group] hide; show' then return IsInGroup() and 'hide' or 'show' end
    for u,kind,result in body:gmatch('%[@(%w+),(%a+)[^%]]*%]%s*(%w+)') do
        if kind=='help' and UnitCanAssist(nil,u) or kind=='harm' and UnitCanAttack(nil,u) then return result end
    end
    return body:match('^%d+$') or body:match('; (%d+)$')
end
function IsModifiedClick(key) return modified==key end
function GetActionInfo(slot) return slot==90 and 'macro' or 'spell',slot end
function IsSpellHarmful(id) return id==92 or id==93 end
function IsSpellHelpful(id) return id==91 or id==93 end
IsPressHoldReleaseSpell=no
function UseAction(_,u) calls=calls+1;last=u end
local cv={GamePadStickAxisButtons='0',GamepadSwapTargetModifiers='0',GamePadEmulateShift='PADLSHOULDER'}
C_CVar={GetCVar=function(k)return cv[k]end, SetTempCVar=function(k,v)cv[k]=v end,
    RemoveTempCVar=function(k)cv[k]='0' end}
local right={x=0,y=0}
local device={stickCount=3,sticks={{x=0,y=1},{x=0,y=0},right}}
C_GamePad={GetDeviceMappedState=function()return device end,
    StickIndexToConfigName=function(i)return i==2 and 'Right' or 'Left' end}
local bindings={}
local Frame={}
Frame.__index=Frame
local function object(parent)
    local f=setmetatable({parent=parent,shown=true,attrs={},scripts={},children={},level=1},Frame)
    if parent then table.insert(parent.children,f) end
    return f
end
UIParent=object()
function Frame:SetParent(parent)
    for i,child in ipairs(self.parent.children) do if child==self then table.remove(self.parent.children,i);break end end
    self.parent=parent; table.insert(parent.children,self)
end
function Frame:GetParent() return self.parent end
function Frame:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
function Frame:SetScript(k,fn) self.scripts[k]=fn end
function Frame:HookScript(k,fn)
    local old=self.scripts[k]
    self.scripts[k]=function(...) if old then old(...) end; fn(...) end
end
function Frame:GetScript(k) return self.scripts[k] end
function Frame:fire(k,...)
    if self.scripts[k] then self.scripts[k](self,...) end
end
function Frame:propagate(on)
    self:fire(on and 'OnShow' or 'OnHide')
    for _,child in ipairs(self.children) do if child.shown then child:propagate(on) end end
end
function Frame:SetShown(on)
    local old=self:IsVisible(); self.shown=on
    if old~=self:IsVisible() then self:propagate(on) end
end
function Frame:Show() self:SetShown(true) end
function Frame:Hide() self:SetShown(false) end
function Frame:GetAttribute(k,name,suffix)
    if name then return self.attrs[k..name..suffix] or self.attrs['*'..name..suffix] or self.attrs[name] end
    return self.attrs[k]
end
local depth=0
function Frame:SetAttribute(k,v)
    assert(not combat or depth>0 or k:match('^state%-') or k=='statehidden', 'insecure write in combat: '..k)
    if self.attrs[k]~=v then self.attrs[k]=v;self:fire('OnAttributeChanged',k,v) end
end
function Frame:IsProtected()return true,true end
Frame.IsForbidden,Frame.HasAnyForbiddenAspects,Frame.HasAccessConstraints=no,no,no
Frame.HasScript=yes
function Frame:GetID()return self.id end
Frame.IsEnabled=yes
Frame.SetButtonState=noop
function Frame:GetActionButtonByIndex(i)return self.actionButtons[i]end
function Frame:Click(key,down) self:fire('OnClick',key,down)end
function Frame:GetGamepadPageUnitSlotID()return self.slot end
function Frame:GetFrameRef(k)return self.attrs['frameref-'..k] end
function Frame:CallMethod(k,...) self[k](self,...) end
function Frame:SetBindingClick(priority,key,name,button)
    assert(priority and _G[name] and depth>0)
    bindings[key]={owner=self,frame=_G[name],button=button}
end
function Frame:ClearBindings() for k,b in pairs(bindings) do if b.owner==self then bindings[k]=nil end end end
function Frame:GetCenter()return self.x,self.y end
function Frame:GetEffectiveScale() return 1 end
function Frame:GetFrameLevel()return self.level end
function Frame:SetFrameLevel(v)self.level=v end
function Frame:SetPropagateKeyboardInput(on) if on then pass=self else stop=self end end
function Frame:SetTexCoord(a,b,c,d) assert(a>=0 and b<=1 and c>=0 and d<=1);self.tile=a*4+c*16+1 end
function Frame:CreateTexture()return object(self) end
Frame.CreateFontString=Frame.CreateTexture
function Frame:SetText(t)self.text=t end
for _,name in ipairs({'SetPoint','ClearAllPoints','SetAllPoints','SetSize','SetWidth','SetHeight','EnableGamePadStick',
    'SetFrameStrata','RegisterForClicks','RegisterEvent','SetColorTexture','EnableMouse','SetVertexColor',
    'SetWordWrap','SetTextColor','SetTexture'}) do Frame[name]=noop end
function Frame:SetFrameStrata(s)if s=='HIGH' then ring=self end end
function Frame:SetPoint(point,anchor,relative,x,y)
    self.point,self.anchor,self.relative,self.dx,self.dy=point,anchor,relative,x,y
end

-- Keep the restricted environment deliberately small: no access to insecure
-- APIs, target commands or add-on globals from any of the tested snippets.
function CallRestrictedClosure(_,args,_,h,body,...)
    assert(not body:find('[{}]') and not body:find('function'))
    local fn=assert(loadstring('return function('..args..') '..body..'\nend'))()
    setfenv(fn,{control=h,min=math.min,abs=math.abs,ipairs=ipairs,newtable=function(...)return {...}end,
        PlayerInGroup=function()return raid and 'raid' or IsInGroup() and 'party' end,
        GetGamePadState=C_GamePad.GetDeviceMappedState,SecureCmdOptionParse=SecureCmdOptionParse,
        IsModifiedClick=IsModifiedClick,IsSpellHarmful=IsSpellHarmful,IsSpellHelpful=IsSpellHelpful,
        IsPressHoldReleaseSpell=no,GetActionInfo=GetActionInfo})
    depth=depth+1;local a,b=fn(...);depth=depth-1
    return a,b
end
function Frame:RunAttribute(k,...)return CallRestrictedClosure(self,'self,...',nil,self,assert(self.attrs[k]),self,...) end
function CreateFrame(kind,name,parent,template)
    assert(not combat,'no combat installs')
    local f=object(parent)
    assert(kind~='StatusBar','no custom health bars')
    if name then _G[name]=f end
    if template=='SecureHandlerStateTemplate' then
        header=f;f:SetScript('OnAttributeChanged',SecureHandler_StateOnAttributeChanged)
        SecureHandler_OnLoad(f)
    elseif template=='SecureHandlerClickTemplate' then
        f:SetScript('OnClick',function(self,key,down)SecureHandler_OnClick(self,'_onclick',key,down)end)
    elseif template=='SecureHandlerShowHideTemplate' then
        f:SetScript('OnShow',function(self)self:RunAttribute('_onshow')end)
        f:SetScript('OnHide',function(self)if self.attrs._onhide then self:RunAttribute('_onhide')end end)
    end
    return f
end
if client then
    function GetFrameMetatable()return {__index=Frame}end
    function CopyTable(t)return t end
    SecureActionButtonMixin={};NUM_ACTIONBAR_BUTTONS=12
    IsAltKeyDown,IsControlKeyDown,IsShiftKeyDown=no,no,no
    UnitHasVehicleUI,GetCVarBool=no,no
    SpellCanTargetItem,SpellCanTargetItemID=no,no
    SpellFlyout={Hide=noop};GetCursorInfo=noop
    function securecallfunction(fn,...)return fn(...)end
    securecall=securecallfunction;issecure=yes
    function geterrorhandler()return error end
    function table.wipe(t)for k in pairs(t)do t[k]=nil end end
    C_Widget={IsFrameWidget=yes};strmatch=string.match
    function GetFrameHandle(f)return f end
    GetManagedEnvironment=noop
    assert(loadfile(client..'/Blizzard_FrameXML/SecureTemplates.lua'))()
    Frame.CalculateAction=SecureActionButtonMixin.CalculateAction
    Frame.GetEffectiveAttribute=SecureButton_GetModifiedAttribute
    for _,file in ipairs({'SecureHandlers','SecureStateDriver'}) do
        assert(loadfile(client..'/Blizzard_RestrictedAddOnEnvironment/'..file..'.lua'))()
    end
else
    function SecureHandler_OnLoad(f)function f:Execute(body)CallRestrictedClosure(f,'self',nil,f,body,f)end end
    function SecureHandlerSetFrameRef(f,key,value)f:SetAttribute('frameref-'..key,value)end
    function SecureHandler_OnClick(f,k,b,d)CallRestrictedClosure(f,'self,button,down',nil,f,f.attrs[k],f,b,d)end
    function SecureHandler_StateOnAttributeChanged(f,k,v)
        local id=k:match('^state%-(.+)')
        if id and f.attrs['_onstate-'..id] then
            CallRestrictedClosure(f,'self,stateid,newstate',nil,f,f.attrs['_onstate-'..id],f,id,v)
        end
    end
    SecureStateDriverManager=object();local drivers={}
    local function drive(f,k,v)
        local value=SecureCmdOptionParse(v)
        if k=='visibility' then f:SetShown(value=='show') else f:SetAttribute('state-'..k,tonumber(value)) end
    end
    function RegisterStateDriver(f,k,v)drivers[k]={f,v};drive(f,k,v) end
    function UnregisterStateDriver(f,k)drivers[k]=nil end
    SecureStateDriverManager:SetScript('OnUpdate',function()
        for k,v in pairs(drivers)do drive(v[1],k,v[2]) end
    end)
    function Frame:GetEffectiveAttribute(k,b)return self:GetAttribute('',k,'1')end
    function SecureActionButton_OnClick(f,b,down)if down then UseAction(f.id,f:GetEffectiveAttribute('unit',b))end end
    function SecureHandlerWrapScript(f,script,h,pre,post)
        local old=f:GetScript(script)
        f:SetScript(script,function(self,b,d)
            local allow,msg=CallRestrictedClosure(f,'self,button,down',nil,h,pre,self,b,d)
            if allow==false then return end
            old(self,b,d)
            if msg then CallRestrictedClosure(f,'self,message,button,down',nil,h,post,self,msg,b,d) end
        end)
    end
end
local function tick() SecureStateDriverManager:fire('OnUpdate',.21) end
local function bar(start)
    local b=object(UIParent);b.actionButtons={}
    for i=1,8 do
        local f=object(b);f.slot=start+i;f.id=91;f.attrs={type='action',actionpage=1,useOnKeyDown=true}
        f:SetScript('OnClick',function(self,key,down)SecureActionButton_OnClick(self,key,down,true,true)end)
        b.actionButtons[i]=f
    end
    return b
end
local top,lt,rt,both,lb,rb=bar(0),bar(8),bar(16),bar(24),bar(32),bar(40)
local stance=bar(48)
lb:Hide();rb:Hide()
local page={TopCenteredAnchor=object(UIParent),actionBars={topBar=top,friendlyTargetingBar=lb,hostileTargetingBar=rb,stanceBar=stance},
    GetPageableActionBarsInIndexOrder=function()return {top,lt,rt,both}end}
GamepadMainActionBarFrame=object(UIParent);GamepadMainActionBarFrame.PageUnit=page
GamepadActionBarBindingUtil={IsBindablePageUnitSlotID=function(i)return i<5 or i>8 end}
if client then
    function CreateAndInitFromMixin(m)return m end
    C_GamepadTargeting={SetFilter=noop,Enable=noop,Disable=no}
    Enum={GamepadTargetingFilters={Friendly=1}}
    CVarCallbackRegistry={GetCVarValueBool=yes}
    assert(loadfile(client..'/Blizzard_GamepadTargeting/TargetLogic.lua'))()
    assert(loadfile(client..'/Blizzard_GamepadActionBars/MainActionBarFrame.lua'))()
    GamepadMainActionBarFrame.buttonOwners={}
    GamepadMainActionBarFrame.PressActionButton=GamepadMainActionBarFrameMixin.PressActionButton
else
    GamepadTargetLogic={ConsumeModifier=function(self)self.wasModifierUsed=true end,
        BeginTargeting=function(self)self.wasModifierUsed=false end,EndTargeting=noop}
end
local function press(key)
    local b=assert(bindings[key],key); b.frame:fire('OnClick',b.button,true)
    b.frame:fire('OnClick',b.button,false)
end
local function chord(key)
    GamepadTargetLogic:BeginTargeting(1);lb:Show();press(key);lb:Hide()
    eq(GamepadTargetLogic.wasModifierUsed,true,'LB tap consumed')
    GamepadTargetLogic:EndTargeting() -- would call TargetNearestFriend on an unconsumed tap
    eq(bindings.PADDLEFT,nil,'no global dpad binding')
    eq(bindings['SHIFT-PADDLEFT'],nil,'emulated modifier released')
    eq(nativeTarget,'enemy','enemy lock intact')
end
local function native(b,i,spell,unit)
    local change=calls;local f=b.actionButtons[i];f.id=spell or 91
    if client then
        page.GetActiveBar=function()return b end
        GamepadMainActionBarFrame:PressActionButton(i,'LeftButton',true)
        GamepadMainActionBarFrame:PressActionButton(i,'LeftButton',false)
    else
        f:Click('LeftButton',true);f:Click('LeftButton',false)
    end
    eq(calls-change,spell and 1 or 0,'native presses')
    if spell then eq(last,unit,'UseAction unit') end
    eq(f.attrs['*unit1'],nil,'native button cleanup')
end
local BC={db={speed=1,partyMode='off',free=false,harmful=false,solo=false},path='',L={solo='Solo raid test'},Gamepad=function()return pad end}
for _,file in ipairs({'Casting','Party','Friends'}) do assert(loadfile('BattleCat/'..file..'.lua'))('BattleCat',BC) end
local function picked(u)eq(BC.PartyUnit(),u,'selection');if u then eq(header:RunAttribute('recipient'),u,'cast matches highlight')end end
combat=true;BC.ApplyParty();eq(header,nil,'login in combat waits')
combat=false;BC.ApplyParty();BC.ApplyParty();tick();picked(nil)
rb:Show();eq(bindings.PADDUP,nil,'RB unaffected');rb:Hide()
native(top,1,91,nil)
combat=true
chord('PADDUP');chord('PADDDOWN');picked(nil)
chord('PADDLEFT');picked('player');native(top,4);picked('party1')
native(lt,1,91,'party1');native(rt,3,91,'party1');native(both,4,91,'party1')
native(lt,1,92,nil);native(lt,1,93,'party1');native(lt,1,90,nil)
native(lt,1,20473,'party1');native(stance,2,91,'party1')
modified='SELFCAST';native(rt,1,91,nil);modified=nil
native(top,1);picked('party3') -- no focus: tank
units.focus='B';native(top,1);picked('focus');native(top,1);picked('party3')
native(top,3);picked('player');native(top,2);picked('party4');native(top,4);picked('player')
nativeTarget='A';tick();picked('target');native(top,4);picked('party1');native(top,4);picked('party2')
nativeTarget='enemy';tick();picked('party2')
units.party3=nil;native(top,4);picked('party4');units.party3='C'
chord('PADDRIGHT');eq(BC.db.partyMode,'stick','exclusive switch');picked('party4')
eq(cv.GamePadStickAxisButtons,'1','enable axis');native(top,2,91,'party4')
pass:fire('OnGamePadStick','Left',0,1,1);pass:fire('OnGamePadStick','Right',0,1,1)
eq(stop.shown,false,'movement still passes');pass:fire('OnGamePadStick','Movement',0,1,1)
eq(stop.shown,true,'camera captured');stop:fire('OnGamePadStick','Camera',1,0,1);eq(stop.shown,false,'released')
press('PADRSTICKDOWN');picked('party4');press('PADRSTICKUP');picked('party3')
right.y=1;tick();picked('party3');tick();picked('party2');tick();picked('party1')
right.y=0;tick();tick();picked('party1');eq(SecureStateDriverManager.attrs.updatetime,nil,'normal leaves driver alone')
BC.db.speed=3;BC.ApplyParty();eq(BC.PartyPending(),true,'defer speed');eq(header.attrs.interval,.2,'unchanged')
combat=false;BC.ApplyParty();tick();eq(SecureStateDriverManager.attrs.updatetime,1/15,'fastest')
BC.db.free=true;BC.db.harmful=true;BC.ApplyCasting();combat=true
native(lt,1,92,'softenemy');native(lt,1,91,'party1')
chord('PADDLEFT');tick();eq(SecureStateDriverManager.attrs.updatetime,.2,'clock restored')
eq(bindings.PADRSTICKRIGHT,nil,'release stick');eq(cv.GamePadStickAxisButtons,'0','restore axis')
chord('PADDLEFT');picked(nil);native(top,2,91,nil);native(lt,1,92,'softenemy')
combat=false
stance:SetParent(page.TopCenteredAnchor);BC.ApplyParty();chord('SHIFT-PADDLEFT')
native(stance,4);picked('party2');native(stance,5,91,'party2');chord('PADDLEFT')
stance:SetParent(UIParent);BC.ApplyParty()
CompactPartyFrame=object(UIParent);CompactPartyFrame.memberUnitFrames={}
for i,u in ipairs({'party4','player','party1','party3','party2'}) do
    local f=object(CompactPartyFrame);f.unit=u;f.x=i*100;f.y=50;CompactPartyFrame.memberUnitFrames[i]=f
end
BC.RefreshParty(true);chord('PADDLEFT');native(top,4);picked('player');native(top,1);picked('party4')
native(top,2);picked('focus');native(top,2);picked('party4');native(top,3);picked('player')
native(top,3);picked('party1');units.party1,units.party2='B','A';BC.RefreshParty(true);picked('party2')
raid=true;count=8;for i=1,8 do units['raid'..i]=i==1 and 'P' or 'r'..i end
BC.RefreshParty(true);picked('raid1');native(top,2);picked('raid5');native(top,3);picked('raid8');native(top,3);picked('raid3')
chord('PADDRIGHT');press('PADRSTICKRIGHT');picked('raid8');press('PADRSTICKRIGHT');picked('raid8')
BC.db.speed=2;BC.ApplyParty();tick();eq(SecureStateDriverManager.attrs.updatetime,.1,'fast')
pad=false;BC.ApplyParty();BC.ApplyCasting();tick();picked(nil);eq(next(bindings),nil,'keyboard releases controls')
eq(BC.db.partyMode,'stick','remember preference');eq(cv.GamePadStickAxisButtons,'0','keyboard returns camera')
pad=true;BC.ApplyParty();tick();picked('raid8');BC.LeaveParty();eq(cv.GamePadStickAxisButtons,'0','logout returns camera')
raid=false;count=0;units.focus=nil;CompactPartyFrame:Hide();BC.ApplyParty();chord('PADDLEFT')
native(top,1);picked('player');native(top,4);picked('player')
cv.GamepadSwapTargetModifiers='1';BC.ApplyParty();lb:Show();eq(bindings.PADDUP,nil,'swap does not take RB');lb:Hide()
rb:Show();press('SHIFT-PADDRIGHT');rb:Hide();eq(BC.db.partyMode,'stick','physical LB after swap')
BC.db.partyMode='off';BC.db.speed=1;BC.ApplyParty();tick();picked(nil);eq(next(bindings),nil,'reset releases bindings')
-- Solo grid: ten distinct navigation stops and highlights, one real recipient.
assert(loadfile('tests/raidframes.lua'))(client,Frame,object)
eq(BattleCatSoloRaid,nil,'test frame not created by default')
cv.GamepadSwapTargetModifiers='0';BC.db.solo=true;BC.ApplyCasting();BC.ApplyParty()
local demo=BattleCatSoloRaid
eq(#demo.flowFrames,2,'two native groups');eq(demo:IsVisible(),true,'visible before choosing a mode')
local function centered()
    eq(demo.anchor,UIParent,'solo preview anchored to screen')
    eq(demo.point,'CENTER','center of the complete group')
    eq(demo.relative,'CENTER','center of screen')
    eq(demo.dx,0,'no horizontal offset');eq(demo.dy,0,'no vertical offset')
end
centered()
eq(CompactRaidFrameContainer.shown,false,'do not force the live container')
eq(ring.shown,false,'no pick when off');native(top,1,91,nil)
local function member(i)
    if demo.flowFrames[1].isFlowGroup then return demo.flowFrames[math.ceil(i/5)].memberUnitFrames[(i-1)%5+1] end
    return demo.flowFrames[i]
end
for i=1,10 do
    local f=member(i)
    eq(f.template,'CompactRaidGroupUnitFrameTemplate','native unit template')
    eq(f:GetAttribute('unit'),'player','real unit')
    eq(f.groupType,CompactRaidGroupTypeEnum.Raid,'raid settings')
    eq(f.updateAllSetupFunc,DefaultCompactUnitFrameSetup,'native setup')
    eq(f:GetWidth(),93,'width from Edit Mode')
    eq(f:GetScript('OnUpdate'),nil,'no deferred secret math')
    eq(f.name.text,'P','real player name')
    eq(f.healthBar.value,UnitHealth(),'opaque health passed through')
    eq(f.healthBar.maxValue,UnitHealthMax(),'opaque maximum passed through')
    eq(f.powerBar.value,UnitPower(),'opaque power passed through')
end
local function slot(i)
    picked('player');eq(BC.SoloSlot(header),i,'test cursor');eq(ring.anchor,member(i),'correct native frame highlighted')
end
combat=true;chord('PADDLEFT');slot(1)
member(1).healthBar.value=nil;demo:fire('OnEvent','UNIT_HEALTH','player')
eq(member(1).healthBar.value,UnitHealth(),'health updates in combat')
member(1).powerBar.value=nil;demo:fire('OnEvent','UNIT_DISPLAYPOWER','player')
eq(member(1).powerBar.value,UnitPower(),'resource updates in combat')
for i=2,5 do native(top,4);slot(i) end
native(top,3);slot(10);native(top,4);slot(6);native(top,1);slot(1)
chord('PADDRIGHT');press('PADRSTICKRIGHT');slot(6);press('PADRSTICKRIGHT');slot(6)
for i=7,10 do press('PADRSTICKDOWN');slot(i) end
press('PADRSTICKDOWN');slot(10)
nativeTarget='A';units.focus='B';tick();slot(10);native(lt,1,91,'player');native(lt,1,92,'softenemy')
count=2;tick();BC.RefreshParty(true);eq(demo.shown,false,'native visibility driver hides protected frames in combat')
picked('target');native(lt,1,91,'target')
combat=false;BC.ApplyParty();nativeTarget='enemy';tick();press('PADRSTICKDOWN');picked('party1')
count=0;BC.RefreshParty(true);slot(10);eq(demo.shown,true,'returns when solo')
EditModeManagerFrame.editing=true;BC.RefreshParty(true);eq(demo.shown,false,'yield to native edit preview')
eq(BattleCatRaidGroup1Member1.unit,nil,'release player while hidden')
EditModeManagerFrame.editing=false;CompactRaidFrameContainer.flowOrientation='horizontal';BC.RefreshParty(true)
centered()
slot(10);press('PADRSTICKUP');slot(5);press('PADRSTICKLEFT');slot(4)
CompactRaidFrameContainer.groupMode='flush';CompactRaidFrameContainer.flowMaxPerLine=4;BC.RefreshParty(true)
centered()
eq(#demo.flowFrames,10,'combined raid style');eq(member(4).template,'CompactRaidGroupUnitFrameTemplate','combined native unit')
slot(4);press('PADRSTICKDOWN');slot(8);eq(member(8).unit,'player','combined real unit')
CompactRaidFrameContainer.flowOrientation='vertical';CompactRaidFrameContainer.flowMaxPerLine=10;BC.RefreshParty(true)
centered()
press('PADRSTICKRIGHT');slot(8);press('PADRSTICKDOWN');slot(9);press('PADRSTICKDOWN');slot(10)
pad=false;BC.ApplyParty();eq(demo.shown,false,'no test grid in keyboard UI')
pad=true;BC.ApplyParty();slot(10)
combat=true;BC.db.solo=false;BC.ApplyParty();slot(10);eq(BC.PartyPending(),true,'setting waits for combat end')
combat=false;BC.ApplyParty();eq(demo.shown,false,'option off');eq(BC.SoloSlot(header),nil,'real grid restored');picked('player')
-- A future client change must not leave the persisted toggle retrying at
-- every login or prevent real group targeting and the LB gate from starting.
local failure,notified
function geterrorhandler()return function(err)failure=err end end
function BC.NotifyOptions(key)notified=key end
local nameUpdater=CompactUnitFrame_UpdateName
CompactUnitFrame_UpdateName=function()error('preview failure')end
BC.db.solo=true;BC.ApplyParty();CompactUnitFrame_UpdateName=nameUpdater
assert(failure and failure:find('preview failure'))
eq(BC.db.solo,false,'preview fails closed');eq(notified,'solo','restore option')
eq(demo.shown,false,'no partial raid preview');picked('player')
count=2;BC.RefreshParty(true);press('PADRSTICKDOWN');picked('party1')
assert(not TargetUnit and not ClearTarget and not CastSpell and not ControllerForever)
print('Friends: '..checks..' checks passed ('..(client and 'client secure wrappers, driver, action bar, targeting and casting' or 'mock')..')')
