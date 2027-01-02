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
local cursor
function GetNumSubgroupMembers() return count end
function GetNumGroupMembers() return count end
function GetRaidRosterInfo(i) return 'r'..i,0,math.ceil(i/5) end
function UnitGroupRolesAssigned(u) return units[u]=='C' and 'TANK' or 'NONE' end
function UnitGUID(u) if u=='target' then return nativeTarget end; return units[u] end
UnitName=UnitGUID
function SetPortraitTexture(texture,unit,disableMasking)
    assert(disableMasking==true,"portraits must not use a circular mask")
    assert(unit=='player' or unit=='focus' and UnitCanAssist('player','focus'))
    texture.portraitUnit=unit
end
function UnitIsUnit(a,b) return UnitGUID(a)==UnitGUID(b) end
function UnitExists(u) return UnitGUID(u)~=nil end
function UnitCanAssist(_,u) return UnitExists(u) and UnitGUID(u)~='enemy' end
function UnitCanAttack(_,u) return UnitGUID(u)=='enemy' end
function SecureCmdOptionParse(body)
    if body=='[combat] 1; 0' then return combat and '1' or '0' end
    if body=='[group] 1; 0' then return IsInGroup() and '1' or '0' end
    if body=='[group] hide; show' then return IsInGroup() and 'hide' or 'show' end
    for u,kind,result in body:gmatch('%[@(%w+),(%a+)[^%]]*%]%s*(%w+)') do
        if kind=='exists' and UnitExists(u) or kind=='help' and UnitCanAssist(nil,u) or kind=='harm' and UnitCanAttack(nil,u) then return result end
    end
    return body:match('^%d+$') or body:match('; (%d+)$')
end
function IsModifiedClick(key) return modified==key end
function GetActionInfo(slot) if slot==0 then return end;return slot==89 and 'flyout' or slot==90 and 'macro' or 'spell',slot end
function IsSpellHarmful(id) return id==92 or id==93 end
function IsSpellHelpful(id) return id==91 or id==93 end
IsPressHoldReleaseSpell=no
function UseAction(_,u) calls=calls+1;last=u end
local targets,cleared=0,0
function ClearTarget()
    assert(UnitCanAssist('player','target'),'must never clear enemy/empty target')
    cleared=cleared+1;nativeTarget=nil
end
function TargetUnit(unit)
    assert(unit and UnitExists(unit))
    targets=targets+1;nativeTarget=UnitGUID(unit)
end
SpellIsTargeting=no;CursorHasItem=no
local cv={GamePadEmulateCtrl='PADRSHOULDER',GamePadStickAxisButtons='0',GamepadSwapTargetModifiers='0',GamePadEmulateShift='PADLSHOULDER'}
-- Model the regression: removing a temporary layer can read back as 0
-- without an explicit reset of stick-to-button input.
local axisWrites={}
local function writeAxis(k,v)
    assert(k=='GamePadStickAxisButtons')
    axisWrites[#axisWrites+1]=v
    cv[k]=v
    return true
end
C_CVar={GetCVar=function(k)return cv[k]end,SetCVar=writeAxis,SetTempCVar=writeAxis,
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
PixelUtil={GetPixelToUIUnitFactor=function()return .75 end}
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
function Frame:SetID(id)assert(not combat or depth>0);self.id=id end
Frame.IsEnabled=yes
function Frame:Enable()assert(not combat or depth>0);self.enabled=true end
function Frame:Disable()assert(not combat or depth>0);self.enabled=false end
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
function Frame:SetTexCoord(a,b,c,d)
    assert(a>=0 and b<=1 and c>=0 and d<=1)
    self.uvLeft,self.uvRight,self.uvTop,self.uvBottom=a,b,c,d
end
function Frame:CreateTexture()return object(self) end
Frame.CreateFontString=Frame.CreateTexture
Frame.CreateMaskTexture=Frame.CreateTexture
Frame.AddMaskTexture=noop
Frame.SetJustifyH=noop
function Frame:SetAlpha(a)self.alpha=a end
function Frame:GetAlpha()return self.alpha or 1 end
function Frame:GetEffectiveAlpha()
    return self:GetAlpha() * (self.parent and self.parent:GetEffectiveAlpha() or 1)
end
function Frame:SetAtlas(a)
    self.atlas=assert(a)
    if a=='Navigation-Tracked-Arrow' then cursor=self.parent end
end
function Frame:SetRotation(r)self.angle=r end
function Frame:SetSize(w,h)self.w=w;self.h=h end
GAMEPAD_DPAD='DIRPAD';GAMEPAD_STICK_RIGHT='PADRSTICKAXIS'
InputIconTextureSetUtility={GetNormalActiveInputIconButtonTexture=function(key)
    return ({DIRPAD='gamepad-xbox1-dpadall-normal',PADRSTICKAXIS='gamepad-xbox1-stick-r-normal'})[key]
end}
function Frame:SetText(t)self.text=t end
for _,name in ipairs({'ClearAllPoints','SetWidth','SetHeight','EnableGamePadStick',
    'SetFrameStrata','RegisterForClicks','RegisterEvent','SetColorTexture','EnableMouse','SetVertexColor',
    'SetWordWrap','SetTextColor','SetTexture'}) do Frame[name]=noop end
function Frame:SetTexture(path)self.path=path end
function Frame:SetColorTexture(r,g,b,a)self.solid=true;self.r,self.g,self.b,self.a=r,g,b,a end
function Frame:SetWidth(w)self.w=w end
function Frame:SetHeight(h)self.h=h end
function Frame:SetAllPoints(f)self.cover=f end
function Frame:SetFrameStrata(s)self.strata=s end
function Frame:ClearAllPoints()self.points={};self.cover=nil end
function Frame:SetPoint(point,anchor,relative,x,y)
    self.points=self.points or {}
    self.points[point]={anchor=anchor,relative=relative,x=x,y=y}
    self.point,self.anchor,self.relative,self.dx,self.dy=point,anchor,relative,x,y
end

-- Keep the restricted environment deliberately small: no access to insecure
-- APIs, target commands or add-on globals from any of the tested snippets.
function CallRestrictedClosure(_,args,_,h,body,...)
    assert(not body:find('[{}]') and not body:find('function'))
    local fn=assert(loadstring('return function('..args..') '..body..'\nend'))()
    setfenv(fn,{control=h,min=math.min,abs=math.abs,ipairs=ipairs,newtable=function(...)return {...}end,
        PlayerInCombat=InCombatLockdown,PlayerInGroup=function()return raid and 'raid' or IsInGroup() and 'party' end,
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
    if template=='SecureActionButtonTemplate' then
        f:SetScript('OnClick',function(self,b,d)SecureActionButton_OnClick(self,b,d)end)
    elseif template=='SecureHandlerStateTemplate' then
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
        if k=='visibility' then f:SetShown(value=='show') else f:SetAttribute('state-'..k,tonumber(value) or value) end
    end
    function RegisterStateDriver(f,k,v)drivers[k]={f,v};drive(f,k,v) end
    function UnregisterStateDriver(f,k)drivers[k]=nil end
    SecureStateDriverManager:SetScript('OnUpdate',function()
        for k,v in pairs(drivers)do drive(v[1],k,v[2]) end
    end)
    function Frame:GetEffectiveAttribute(k,b)return self:GetAttribute('',k,b=='BattleCatClear' and '-BattleCatClear' or '1')end
    function SecureActionButton_OnClick(f,b,down)
        if not down then return end
        local u=f:GetEffectiveAttribute('unit',b)
        if f:GetEffectiveAttribute('type',b)=='target' then
            if u=='none' then ClearTarget() else TargetUnit(u) end
        else UseAction(f.id,u) end
    end
    function SecureHandlerWrapScript(f,script,h,pre,post)
        local old=f:GetScript(script)
        f:SetScript(script,function(self,b,d)
            local allow,msg=CallRestrictedClosure(f,'self,button,down',nil,h,pre,self,b,d)
            if allow==false then return end
            b=allow or b;old(self,b,d)
            if msg~=nil then CallRestrictedClosure(f,'self,message,button,down',nil,h,post,self,msg,b,d) end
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
-- Counts sit above the navigation rim; the flyout arrow extends beyond it.
for _,b in ipairs({top,stance})do
    for _,i in ipairs({1,3})do
        local f=b.actionButtons[i]
        f.TextOverlayContainer=object(f);f.TextOverlayContainer:SetFrameLevel(500)
        f.Count=object(f.TextOverlayContainer);f.Count:SetText(i==1 and '59' or '30')
    end
    b.actionButtons[4].Arrow=object(b.actionButtons[4])
    b.actionButtons[4]:SetAlpha(.75)
end
-- The native flyout path runs before the secure action. Changing the click
-- suffix alone must NOT make these tests pass. Use the real cache refresh
-- and click routing when FOREVER_UI is available; stub rendering only.
local flyoutPress=assert(loadfile('tests/partyflyout.lua'))(client,top.actionButtons[4],eq)
for _,b in ipairs({lb,rb})do
    for _,f in ipairs(b.actionButtons)do
        f.SpecialActionIcon=object(f);f.IconOverlay=object(f);f.SlotArt=object(f)
        f.SpecialActionIcon:SetAlpha(.7)
    end
end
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
-- The friendly bar normally starts native navigation and subscribes to
-- roster changes. Exercise the client's actual entry point when available.
local nativeStarts,portraits=0,0
local function nativeShow(self)
    self:RegisterEvent('GROUP_ROSTER_UPDATE');self:RefreshGroupTargeting()
end
if client then
    local env=setmetatable({import=function()return {}end,CreateFromMixins=function()return {}end},{__index=_G})
    setfenv(assert(loadfile(client..'/Blizzard_GamepadActionBars/TargetActionBars/FriendlyTargetingActionBar.lua')),env)()
    nativeShow=env.GamepadFriendlyTargetingActionBarMixin.OnShow
    env.GroupTargeting={IsActive=no}
    lb:SetScript('OnHide',env.GamepadFriendlyTargetingActionBarMixin.OnHide)
else
    lb:SetScript('OnHide',function(self)self.events={} end)
end
local legend,blue=object(UIParent),object(UIParent)
legend:SetAlpha(.75);blue:SetAlpha(.9)
RaidTargetingFreeSelection={raidTargetingFooter={inputLegend=legend}}
GroupTargeting={TargetHighlight=blue,IsActive=function(self)return self.active end,
    RegisterGroupTargetingStateChanged=function(self,callback)self.refresh=callback end}
lb.events={}; lb.faceLeftButton=lb.actionButtons[5];lb.faceRightButton=lb.actionButtons[7]
function lb:RegisterEvent(e)self.events[e]=true end
lb.RegisterUnitEvent=lb.RegisterEvent
function lb:UnregisterEvent(e)self.events[e]=nil end
function lb:RefreshGroupTargeting()nativeStarts=nativeStarts+1 end
function lb:RefreshPlayerPortrait()portraits=portraits+1 end
lb.RefreshAssistButton,lb.RefreshPetButton=noop,noop
GamepadMainActionBarFrame.SetShoulderIcons,GamepadMainActionBarFrame.ResetShoulderIcons=noop,noop
lb:SetScript('OnShow',nativeShow)
local function press(key)
    local b=assert(bindings[key],key); b.frame:fire('OnClick',b.button,true)
    b.frame:fire('OnClick',b.button,false)
end
local function chord(key)
    local before=nativeTarget
    GamepadTargetLogic:BeginTargeting(2);rb:Show()
    eq(bindings.PADDUP,nil,'RB up stays native');eq(bindings.PADDDOWN,nil,'RB down stays native')
    press(key);rb:Hide()
    eq(GamepadTargetLogic.wasModifierUsed,true,'RB tap consumed')
    GamepadTargetLogic:EndTargeting()
    eq(bindings.PADDLEFT,nil,'no global dpad binding')
    eq(bindings['CTRL-PADDLEFT'],nil,'emulated modifier released')
    eq(nativeTarget,before,'mode toggle preserves lock')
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
    assert(not f.attrs['*type-BattleCatClear'] and not f.attrs['*unit-BattleCatClear'],'clear action leaked')
end
local BC={db={speed=1,free=false,harmful=false,solo=false,soloPreset=2},path='',L={solo='Solo raid test'},Gamepad=function()return pad end}
for _,file in ipairs({'Casting','Party','Friends'}) do assert(loadfile('BattleCat/'..file..'.lua'))('BattleCat',BC) end
local function picked(u)eq(BC.PartyUnit(),u,'selection');if u then eq(header:RunAttribute('recipient'),u,'cast matches highlight')end end
pad=false;BC.db.stickAxisSaved='0';cv.GamePadStickAxisButtons='1';BC.ApplyParty()
eq(cv.GamePadStickAxisButtons,'0','retry saved exit without gamepad bars after reload')
eq(BC.db.stickAxisSaved,nil,'forget verified recovery');pad=true
combat=true;BC.ApplyParty();eq(header,nil,'login in combat waits')
combat=false;BC.ApplyParty();BC.ApplyParty();tick();picked(nil)
local function art(b,i)
    for _,child in ipairs(b.children)do if child.cover==b.actionButtons[i] then return child end end
end
local function badge(bar, mode)
    local found
    for _,child in ipairs(bar.children)do
        if child.path=='PartyMode.tga' then
            assert(not found,'only one mode badge per cluster')
            found=child
        end
    end
    assert(found,'missing mode badge')
    eq(found.anchor,bar.actionButtons[2],'badge follows the top key')
    eq(found.relative,'TOP','above the key');eq(found.dx,0,'centred on the D-pad')
    eq(found:IsVisible(),mode~=nil,'only active modes show a badge')
    local dpad=mode=='dpad'
    local buttons=bar.actionButtons
    eq(buttons[4].Arrow:GetEffectiveAlpha(),dpad and 0 or .75,'flyout triangle follows native art')
    for _,i in ipairs({1,3})do
        eq(buttons[i].Count:GetEffectiveAlpha(),dpad and 0 or 1,'no native count over navigation')
    end
    for i=1,4 do
        eq(buttons[i]:IsVisible(),true,'keep the native input button live')
        if dpad then eq(art(bar,i):GetEffectiveAlpha(),1,'navigation remains opaque') end
    end
    eq(buttons[5]:GetAlpha(),1,'leave the face buttons alone')
    if mode then
        local y=mode=='dpad' and 0 or .5
        eq(found.uvTop,y,'correct badge tile');eq(found.uvBottom,y+.5,'one tile only')
    end
end
local function icons(bar,focusKey,hasFocus)
    for i=1,4 do
        local key=art(bar,i)
        local focus=i==focusKey
        local self=focusKey and i==focusKey+2
        local portrait=self or (focus and hasFocus) or false
        eq(key.icon:IsVisible(),not focus and not self,'only movement keys show arrows')
        eq(key.portrait:IsVisible(),portrait,'visible native portrait')
        eq(key.shade,nil,'no circular portrait overlay')
        if portrait then eq(key.portrait.portraitUnit,self and 'player' or 'focus','correct unit portrait') end
        if key.reticle then eq(key.reticle:IsVisible(),focus and not hasFocus,'reticle only without friendly focus') end
    end
end
local function reserved(b,muted)
    for i=1,4 do
        local button=b.actionButtons[i]
        local covered=muted and (i==1 or i==3)
        eq(button.SpecialActionIcon:GetAlpha(),covered and 0 or .7,'shortcut art restored or muted')
        eq(button.IconOverlay:GetAlpha(),covered and 0 or 1,'portrait overlay restored or muted')
        eq(button.SlotArt:GetAlpha(),1,'native empty slot intact')
        if art(b,i) then eq(art(b,i).shown,covered,'overlay only on available RB left/right') end
    end
end
reserved(lb,false);reserved(rb,true)
eq(art(rb,1).icon.atlas,'gamepad-xbox1-dpadall-normal','native D-pad')
eq(art(rb,3).icon.atlas,'gamepad-xbox1-stick-r-normal','native stick')
eq(art(top,1).shown,false,'normal action visible when off')
badge(top,nil)
eq(art(rb,2),nil,'no RB up override');eq(art(rb,4),nil,'no RB down override')
for i=1,3,2 do eq(art(rb,i).icon.points,nil,'shoulder art has no inset') end
local function checkLB()
    local before=nativeStarts
    eq(lb:GetScript('OnShow'),nativeShow,'no script replacement on LB')
    lb:Show();eq(nativeStarts,before+1,'native team navigation invoked')
    eq(lb.events.GROUP_ROSTER_UPDATE,true,'native roster updates')
    for _,key in ipairs({'PADDUP','PADDDOWN','PADDLEFT','PADDRIGHT'})do
        eq(bindings[key],nil,'no LB binding');eq(bindings['SHIFT-'..key],nil,'no modified LB binding')
    end
    lb:Hide()
end
local function soloNative()
    rb:Show();eq(next(bindings),nil,'all inputs native in solo');rb:Hide()
    reserved(rb,false);picked(nil);native(top,4,91,nil);native(lt,1,91,nil)
    eq(pass:IsVisible(),false,'solo camera released');eq(cv.GamePadStickAxisButtons,'0','solo axis released')
    eq(cursor:IsVisible(),false,'no idle arrow outside a group or preview')
badge(top,nil)
end
checkLB();native(top,1,91,nil)
combat=true
chord('PADDLEFT');picked('player')
for i,dir in ipairs({'left','up','right','down'})do
    eq(art(top,i).icon.atlas,'gamepad-targeting-'..dir,'native targeting direction')
    local arrow=art(top,i).icon.points
    eq(arrow.TOPLEFT.x,3,'inset left');eq(arrow.TOPLEFT.y,-3,'inset top')
    eq(arrow.BOTTOMRIGHT.x,-3,'inset right');eq(arrow.BOTTOMRIGHT.y,3,'inset bottom')
    eq(art(top,i).rim.points,nil,'native rim has no inset')
    eq(art(top,i).shown,true,'D-pad overlay')
end
icons(top,1,false)
eq(art(top,1).reticle.cover,art(top,1).icon,'full reticle without friendly focus')
eq(art(rb,1).checked.shown,true,'active switch')
eq(cursor.shown,false,'no orphan cursor')
badge(top,'dpad')
local function unitFrame()
    local frame=object(UIParent)
    frame.name=object(frame);frame.healthbar=object(frame);frame.manabar=object(frame);frame.portrait=object(frame)
    return frame
end
PlayerFrame,TargetFrame,FocusFrame=unitFrame(),unitFrame(),unitFrame()
PlayerFrame.threatIndicator=object(PlayerFrame)
function PlayerFrame.threatIndicator:GetAtlas()error('do not reuse combat flash')end
BC.RefreshParty(false)
eq(cursor.points.TOP.anchor,PlayerFrame.name,'include player name')
eq(cursor.points.LEFT.anchor,PlayerFrame.portrait,'begin at portrait')
eq(cursor.points.LEFT.relative,'RIGHT','exclude portrait circle')
eq(cursor.points.LEFT.x,.75,'player left edge moves inward one physical pixel')
eq(cursor.points.BOTTOM.anchor,PlayerFrame.manabar,'include player resource bar')
PlayerFrame.manabar:Hide();BC.RefreshParty(false)
eq(cursor.points.BOTTOM.anchor,PlayerFrame.healthbar,'hidden resource bar falls back to health')
PlayerFrame.manabar:Show();BC.RefreshParty(false)
local function checkHintLayer()
    eq(cursor.strata,'MEDIUM','friendly cursor stratum')
    eq(#GamepadMainActionBarFrame.children,0,'no added name panel over D-pad')
    eq(cursor.level,2,'cursor stays low within MEDIUM even on level 500 units')
    eq(cursor.tip.parent,cursor,'arrow stays on cursor layer')
    eq(cursor.prompt.parent,cursor,'prompt stays on cursor layer')
end
checkHintLayer()
eq(cursor.tip.atlas,'Navigation-Tracked-Arrow','native gold arrow')
eq(cursor.tip.angle,math.pi/4,'diagonal rest angle')
eq(cursor.prompt.anchor,cursor.tip,'attached mode prompt')
eq(cursor.prompt.atlas,art(rb,1).icon.atlas,'matches D-pad switch')
eq(cursor.prompt:IsVisible(),true,'visible prompt')
eq(cursor.prompt.w,30,'larger mode prompt');eq(art(rb,1).icon.w,nil,'shoulder art still fills native button')
local function checkHints()
    eq(cursor.up:IsVisible(),true,'up hint visible');eq(cursor.down:IsVisible(),true,'down hint visible')
    eq(cursor.up.anchor,cursor.prompt,'up follows mode icon');eq(cursor.down.anchor,cursor.prompt,'down follows mode icon')
    eq(cursor.up.relative,'TOP','above icon');eq(cursor.down.relative,'BOTTOM','below icon')
    eq(cursor.up.path,[[Interface\Common\ReputationStar]],'native hint')
    eq(cursor.down.path,cursor.up.path,'matching pair')
    eq(cursor.up.uvTop,cursor.down.uvBottom,'flipped hint')
    eq(cursor.up.uvBottom,cursor.down.uvTop,'flipped hint bottom')
end
checkHints()
local function solidOutline()
    local edges=0
    for _,tex in ipairs(cursor.children) do
        if tex.solid then
            edges=edges+1
            assert(tex.r==.25 and tex.g==1 and tex.b==.72 and tex.a==1,'original mint green')
            assert(tex.h==2 or tex.w==2,'two-pixel outline')
        end
        assert(tex.atlas~='UI-HUD-CoolDownManager-Selected-yellow','no gold rim')
    end
    eq(edges,4,'continuous edges')
    eq(cursor:IsVisible(),true,'outline visible')
end
solidOutline()
chord('PADDRIGHT');eq(cursor.prompt.atlas,art(rb,3).icon.atlas,'stick at same unit');checkHints()
badge(top,'stick')
chord('PADDLEFT');eq(cursor.prompt.atlas,art(rb,1).icon.atlas,'back to D-pad at same unit')
top.actionButtons[4]:Click('LeftButton',true)
eq(art(top,4).rim.atlas,'gamepad-actionbar-squareslot-border-pressed','pressed art')
top.actionButtons[4]:Click('LeftButton',false)
eq(art(top,4).rim.atlas,'gamepad-actionbar-squareslot-border-normal','released art');picked('party1')
native(lt,1,91,'party1');native(rt,3,91,'party1');native(both,4,91,'party1')
native(lt,1,92,nil);native(lt,1,93,'party1');native(lt,1,90,nil)
native(lt,1,20473,'party1');native(stance,2,91,'party1')
modified='SELFCAST';native(rt,1,91,nil);modified=nil
native(top,1);picked('party3') -- no focus: tank
units.focus='enemy';BC.RefreshParty(false);icons(top,1,false)
units.focus='B';BC.RefreshParty(false);icons(top,1,true)
eq(art(top,1).reticle.shown,false,'unobstructed focus portrait')
native(top,1);picked('focus')
solidOutline()
checkHintLayer()
eq(cursor.points.RIGHT.anchor,FocusFrame.portrait,'mirrored focus portrait')
eq(cursor.points.RIGHT.relative,'LEFT','exclude right portrait')
eq(cursor.points.BOTTOM.anchor,FocusFrame.manabar,'include focus mana')
eq(cursor.points.TOP.y,4.75,'focus gains one physical pixel above name')
eq(cursor.points.LEFT.anchor,FocusFrame.healthbar,'avoid masked focus mana overhang')
eq(cursor.points.LEFT.x,0,'flush focus left edge')
FocusFrame.manabar:Hide();BC.RefreshParty(false)
eq(cursor.points.BOTTOM.anchor,FocusFrame.manabar,'focus retains hidden power slot')
eq(cursor.points.BOTTOM.y,-3,'same focus bottom padding without mana')
eq(cursor.points.LEFT.anchor,FocusFrame.healthbar,'focus left anchor stable without mana')
eq(cursor.points.LEFT.x,0,'focus left inset stable without mana')
FocusFrame.manabar:Show();BC.RefreshParty(false)
eq(cursor.tip.relative,'LEFT','cursor does not cover focus portrait')
native(top,1);picked('party3')
native(top,3);picked('player');native(top,2);picked('party4');native(top,4);picked('player')
TargetFrame.level=500
nativeTarget='A';tick();BC.RefreshParty(false);picked('target')
solidOutline()
checkHintLayer()
eq(cursor.points.TOP.anchor,TargetFrame.name,'include target name')
eq(cursor.points.TOP.y,4,'target retains original top edge')
eq(cursor.points.BOTTOM.anchor,TargetFrame.manabar,'include target mana')
eq(cursor.points.LEFT.anchor,TargetFrame.healthbar,'avoid masked target mana overhang')
eq(cursor.points.LEFT.x,0,'flush target left edge')
local targetPower=TargetFrame.manabar
targetPower:Hide();BC.RefreshParty(false)
eq(cursor.points.BOTTOM.anchor,targetPower,'target retains hidden power slot')
TargetFrame.manabar=nil;BC.RefreshParty(false)
eq(cursor.points.BOTTOM.anchor,TargetFrame.healthbar,'no power widget fallback')
eq(cursor.points.BOTTOM.y,-12,'fallback includes reserved height')
TargetFrame.manabar=targetPower;targetPower:Show();BC.RefreshParty(false)
native(lt,1,91,'target');nativeTarget='C';native(lt,1,91,'target') -- friendly to friendly, no tick
flyoutPress();picked('party1');eq(nativeTarget,nil,'D-pad clears the hard friend');eq(cleared,1,'one clear per pick')
native(lt,1,91,'party1');native(top,4);picked('party2');eq(cleared,1,'no empty target clear')
nativeTarget='enemy';tick();picked('party2')
units.party3=nil;native(top,4);picked('party4');units.party3='C'
chord('PADDRIGHT');eq(header.attrs.mode,'stick','exclusive switch');picked('party4')
eq(art(top,1).shown,false,'stick restores action bar')
badge(top,'stick')
eq(cv.GamePadStickAxisButtons,'1','enable axis');native(top,2,91,'party4')
pass:fire('OnGamePadStick','Left',0,1,1);pass:fire('OnGamePadStick','Right',0,1,1)
eq(stop.shown,false,'movement still passes');pass:fire('OnGamePadStick','Movement',0,1,1)
eq(stop.shown,true,'camera captured');stop:fire('OnGamePadStick','Camera',1,0,1);eq(stop.shown,false,'released')
nativeTarget='B';picked('target');native(lt,1,91,'target')
right.y=1;tick();tick();tick();right.y=0;tick()
eq(header.attrs.cursor,'party4','automatic repeats cannot steal a manual selection')
press('PADRSTICKDOWN');picked('target');eq(nativeTarget,'B','edge without movement preserves lock')
press('PADRSTICKUP');picked('party3');eq(nativeTarget,nil,'stick clears the friend');eq(cleared,2,'one stick clear')
native(lt,1,91,'party3');nativeTarget='enemy'
right.y=1;tick();picked('party3');tick();picked('party2');tick();picked('party1')
right.y=0;tick();tick();picked('party1');eq(SecureStateDriverManager.attrs.updatetime,nil,'normal leaves driver alone')
BC.db.speed=3;BC.ApplyParty();eq(BC.PartyPending(),true,'defer speed');eq(header.attrs.interval,.2,'unchanged')
combat=false;BC.ApplyParty();tick();eq(SecureStateDriverManager.attrs.updatetime,1/15,'fastest')
BC.db.free=true;BC.db.harmful=true;BC.ApplyCasting();combat=true
native(lt,1,92,'softenemy');native(lt,1,91,'party1')
chord('PADDLEFT');tick();eq(SecureStateDriverManager.attrs.updatetime,.2,'clock restored')
eq(bindings.PADRSTICKRIGHT,nil,'release stick');eq(cv.GamePadStickAxisButtons,'0','restore axis')
eq(axisWrites[#axisWrites],'0','D-pad switch explicitly restores axis input')
chord('PADDLEFT');picked(nil);native(top,2,91,nil);native(lt,1,92,'softenemy')
do
    local before=#axisWrites
    chord('PADDRIGHT')
    pass:fire('OnGamePadStick','Right',0,-1,1);eq(stop:IsVisible(),true,'camera capture armed')
    header.attrs.stickElapsed=.04
    chord('PADDRIGHT');picked(nil)
    badge(top,nil)
    eq(table.concat(axisWrites,',',before+1),'1,0','direct exit explicitly restores axis input')
    eq(header.attrs.stickElapsed,nil,'no partial repeat on next activation')
    eq(pass:IsVisible() or stop:IsVisible(),false,'release camera even during a push')
    flyoutPress(false,true) -- native popup must still open after leaving Healing Stick
    for key in pairs(bindings) do assert(not key:find('PADRSTICK'),key) end
    cv.GamePadStickAxisButtons='1';before=#axisWrites
    chord('PADDRIGHT');chord('PADDRIGHT')
    eq(#axisWrites,before,'leave an existing stick-button setting alone')
    cv.GamePadStickAxisButtons='0'
    chord('PADDRIGHT');before=#axisWrites;cv.GamePadStickAxisButtons='0';chord('PADDRIGHT')
    eq(#axisWrites,before,'respect external change while active')
    eq(BC.db.stickAxisSaved,nil,'no stale ownership after external change')
    for _,refuse in ipairs({function()error('blocked')end,function()return false end,function()return true end})do
        combat=true;chord('PADDRIGHT');C_CVar.SetCVar=refuse;chord('PADDRIGHT')
        eq(cv.GamePadStickAxisButtons,'1','simulated refused restore')
        eq(BC.PartyPending(),true,'restore still pending until verified')
        C_CVar.SetCVar=writeAxis;combat=false;BC.ApplyParty()
        eq(cv.GamePadStickAxisButtons,'0','restore after combat even when already off')
        eq(BC.PartyPending(),false,'successful retry clears pending')
    end
end
combat=false
stance:SetParent(page.TopCenteredAnchor);BC.ApplyParty();chord('CTRL-PADDLEFT')
icons(stance,1,true)
badge(stance,'dpad')
eq(art(stance,4).icon.atlas,'gamepad-targeting-down','same form art')
eq(art(stance,4).icon.points.TOPLEFT.x,3,'same inset on form replacement')
native(stance,4);picked('party2');native(stance,5,91,'party2');chord('PADDLEFT')
badge(stance,nil)
stance:SetParent(UIParent);BC.ApplyParty()
CompactPartyFrame=object(UIParent);CompactPartyFrame.memberUnitFrames={}
for i,u in ipairs({'party4','player','party1','party3','party2'}) do
    local f=object(CompactPartyFrame);f.unit=u;f.healthBar=object(f);f.x=i*100;f.y=50;CompactPartyFrame.memberUnitFrames[i]=f
end
BC.RefreshParty(true);chord('PADDLEFT');native(top,4);picked('player')
icons(top,2,true)
eq(cursor.anchor,CompactPartyFrame.memberUnitFrames[2],'follow player')
checkHintLayer()
solidOutline()
eq(cursor.points.TOPLEFT.x,-2,'outside compact left edge')
eq(cursor.points.BOTTOMRIGHT.y,-2,'outside compact bottom edge')
native(top,1);picked('party4')
eq(cursor.anchor,CompactPartyFrame.memberUnitFrames[1],'follow party member')
eq(cursor.tip.relative,'BOTTOM','keep prompt below horizontal party')
eq(cursor.tip.angle,math.pi/2,'moving left')
cursor:fire('OnUpdate',.21);eq(cursor.tip.angle,math.pi/4,'arrow settles diagonally')
eq(cursor:GetScript('OnUpdate'),nil,'no idle animation loop')
eq(cursor.point,'BOTTOMRIGHT','outline follows compact unit')
native(top,2);picked('focus');native(top,2);picked('party4');native(top,3);picked('player')
native(top,3);picked('party1');units.party1,units.party2='B','A';BC.RefreshParty(true);picked('party2')
checkLB();picked('party2')
raid=true;count=8;CompactRaidFrameContainer=object(UIParent)
local raidFrames={}
for i=1,8 do
    local unit='raid'..i
    units[unit]=i==1 and 'P' or 'r'..i
    local f=object(CompactRaidFrameContainer);f.unit=unit;f.healthBar=object(f)
    f.x=100*math.ceil(i/5);f.y=300-30*((i-1)%5);raidFrames[i]=f
end
function CompactRaidFrameContainer:ApplyToFrames(which,fn)
    assert(which=='all');for _,f in ipairs(raidFrames)do fn(f)end
end
BC.RefreshParty(true);picked('raid1');icons(top);native(top,2);picked('raid5');native(top,3);picked('raid8');native(top,3);picked('raid3')
native(top,2);picked('raid2');native(top,4);picked('raid3');native(lt,1,91,'raid3')
chord('PADDLEFT');picked(nil);combat=true;checkLB();native(lt,1,91,nil)
local function idle(unit)
    picked(nil);eq(header.attrs.choice,nil,'no mode chosen');eq(header.attrs.cursor,unit,'idle position')
    badge(top,nil)
    eq(header:RunAttribute('recipient'),nil,'no recipient for the idle arrow')
    eq(cursor.tip:IsVisible(),true,'idle position visible');eq(cursor.prompt:IsVisible(),false,'no mode prompt')
    for _,edge in ipairs(cursor.edges)do eq(edge:IsVisible(),false,'no idle selection outline') end
    eq(art(top,4).shown,false,'plain D-pad is free');eq(bindings.PADRSTICKDOWN,nil,'stick is free')
    native(top,4,91,nil);native(lt,1,91,nil)
end
idle('raid3');eq(cursor.anchor,raidFrames[3],'idle arrow remembers cell in same team')
chord('CTRL-PADDLEFT');picked('raid3');eq(cursor.anchor,raidFrames[3],'resume at remembered cell')
GroupTargeting.active=true;GroupTargeting.refresh();eq(cursor.shown,false,'yield to native LB highlight')
nativeTarget='r6';GroupTargeting.active=false;GroupTargeting.refresh();picked('target');native(lt,1,91,'target')
eq(cursor.anchor,raidFrames[6],'manual LB pick takes precedence')
native(top,2);picked('raid2');eq(nativeTarget,nil,'clear raid friend in combat');native(lt,1,91,'raid2')
units.raid3=nil;native(top,4);picked('raid4');units.raid3='r3';native(top,2);picked('raid3')
combat=false;BC.ApplyParty();picked('raid3')
eq(legend:GetAlpha(),.75,'native raid prompt preserved');eq(blue:GetAlpha(),.9,'native highlight preserved')
chord('PADDRIGHT');press('PADRSTICKRIGHT');picked('raid8');press('PADRSTICKRIGHT');picked('raid8')
checkLB();eq(header.attrs.mode,'stick','native LB leaves mode unchanged')
BC.db.speed=2;BC.ApplyParty();tick();eq(SecureStateDriverManager.attrs.updatetime,.1,'fast')
pad=false;BC.ApplyParty();BC.ApplyCasting();tick();picked(nil);eq(next(bindings),nil,'keyboard releases controls')
badge(top,nil)
eq(legend:GetAlpha(),.75,'restore native prompt');eq(blue:GetAlpha(),.9,'restore native highlight')
reserved(lb,false);eq(cursor.shown,false,'keyboard hides cursor');eq(lb:GetScript('OnShow'),nativeShow,'keyboard returns native bar')
eq(header.attrs.choice,'stick','remember choice within group');eq(cv.GamePadStickAxisButtons,'0','keyboard returns camera')
pad=true;BC.ApplyParty();tick();picked('raid8');BC.LeaveParty();eq(cv.GamePadStickAxisButtons,'0','logout returns camera')
raid=false;count=0;units.focus=nil;CompactPartyFrame:Hide();BC.ApplyParty();soloNative()
eq(header.attrs.choice,nil,'leave forgets stick mode');eq(header.attrs.cursor,'player','leave forgets raid cursor')
cv.GamepadSwapTargetModifiers='1';count=2;BC.ApplyParty();reserved(lb,true);reserved(rb,false);idle('player')
rb:Show();eq(bindings.PADDLEFT,nil,'swapped physical LB untouched');rb:Hide()
lb:Show();press('CTRL-PADDLEFT');lb:Hide();eq(header.attrs.mode,'dpad','physical RB after swap')
count=0;cv.GamepadSwapTargetModifiers='0';BC.ApplyParty();soloNative()
eq(header.attrs.choice,nil,'leave forgets D-pad mode');BC.db.speed=1;BC.ApplyParty();tick();soloNative()
-- Solo grid: ten distinct navigation stops and highlights, one real recipient.
assert(loadfile('tests/raidframes.lua'))(client,Frame,object)
eq(BattleCatSoloRaid,nil,'test frame not created by default')
cv.GamepadSwapTargetModifiers='0';BC.db.solo=true;BC.ApplyCasting();BC.ApplyParty()
local demo=BattleCatSoloRaid
eq(demo.strata,'MEDIUM','preview stratum')
eq(demo.level<cursor.level,true,'preview below cursor')
eq(#demo.flowFrames,2,'two native groups');eq(demo:IsVisible(),true,'visible before choosing a mode')
local function centered()
    eq(demo.anchor,UIParent,'solo preview anchored to screen')
    eq(demo.point,'CENTER','center of the complete group')
    eq(demo.relative,'CENTER','center of screen')
    eq(demo.dx,0,'no horizontal offset');eq(demo.dy,0,'no vertical offset')
end
centered()
eq(CompactRaidFrameContainer.shown,false,'do not force the live container')
idle('player');native(top,1,91,nil)
local function member(i)
    if demo.flowFrames[1].isFlowGroup then return demo.flowFrames[math.ceil(i/5)].memberUnitFrames[(i-1)%5+1] end
    return demo.flowFrames[i]
end
eq(cursor.anchor,member(1),'practice starts with just the arrow on the first cell')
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
    picked('player');eq(BC.SoloSlot(header),i,'test cursor');eq(cursor.anchor,member(i),'correct native frame highlighted')
end
combat=true;checkLB();reserved(rb,true);picked(nil)
nativeTarget='A';chord('PADDLEFT');slot(1);icons(top)
badge(top,'dpad');badge(stance,nil)
checkHintLayer()
solidOutline()
eq(cursor.tip.relative,'LEFT','first column outside')
eq(cursor.prompt.dx,-19,'prompt mirrored with tip')
flyoutPress();slot(2);eq(nativeTarget,nil,'first Down clears a friendly lock');native(lt,1,91,'player')
flyoutPress();slot(3);eq(nativeTarget,nil,'second Down without a lock')
top.actionButtons[4].Arrow:Hide();top.actionButtons[4].Arrow:Show();badge(top,'dpad')
nativeTarget='enemy';flyoutPress();slot(4);eq(nativeTarget,'enemy','Down preserves enemy lock')
top.actionButtons[4].attrs['*action1']=99
nativeTarget='B';flyoutPress(true);slot(5);eq(nativeTarget,nil,'single-spell flyout cannot cast on pick')
top.actionButtons[4].attrs['*action1']=nil
chord('PADDLEFT');flyoutPress(false,true);chord('PADDLEFT');slot(5)
nativeTarget='enemy';native(top,4);slot(1);eq(nativeTarget,'enemy','practice D-pad preserves an enemy lock')
member(1).healthBar.value=nil;demo:fire('OnEvent','UNIT_HEALTH','player')
eq(member(1).healthBar.value,UnitHealth(),'health updates in combat')
member(1).powerBar.value=nil;demo:fire('OnEvent','UNIT_DISPLAYPOWER','player')
eq(member(1).powerBar.value,UnitPower(),'resource updates in combat')
for i=2,5 do native(top,4);slot(i) end
native(top,3);slot(10);eq(cursor.tip.relative,'RIGHT','last column outside')
eq(cursor.prompt.dx,19,'prompt on right')
native(top,4);slot(6);native(top,1);slot(1)
chord('PADDRIGHT');press('PADRSTICKRIGHT');slot(6);press('PADRSTICKRIGHT');slot(6)
for i=7,10 do press('PADRSTICKDOWN');slot(i) end
press('PADRSTICKDOWN');slot(10)
-- Changing size in combat only records the request. After combat the native
-- groups are rebuilt, with the cursor retained or clamped to a valid slot.
BC.db.soloPreset=4;BC.ApplyParty();slot(10);eq(#demo.flowFrames,2,'combat defers preview resize')
combat=false;BC.ApplyParty();slot(10);eq(#demo.flowFrames,8,'eight groups for forty')
for i=15,40,5 do press('PADRSTICKRIGHT');slot(i) end
local lastGroup,lastMember=demo.flowFrames[8],member(40)
eq(lastMember.healthBar.value,UnitHealth(),'last health bar initialized')
BC.db.soloPreset=1;BC.ApplyParty();slot(5);eq(#demo.flowFrames,1,'one group for five')
eq(lastGroup.shown,false,'unused group hidden');eq(lastMember.shown,false,'unused unit hidden')
eq(lastMember:GetAttribute('unit'),nil,'release unused button');eq(header.attrs['solo-columns'],1,'smaller grid')
press('PADRSTICKRIGHT');slot(5)
combat=true;chord('PADDLEFT');icons(top,1,false)
native(top,1);slot(2);native(top,1);slot(5)
units.focus='B';BC.RefreshParty(false);icons(top,1,true)
native(top,3);slot(1);native(top,4);slot(2);native(top,4);slot(3)
native(top,1);slot(2);native(lt,1,91,'player');native(top,1);slot(3)
native(top,2);slot(2);native(top,3);slot(1);native(top,2);slot(5)
chord('PADDRIGHT');combat=false;units.focus=nil
BC.db.soloPreset=3;BC.ApplyParty();slot(5);eq(#demo.flowFrames,4,'four groups for twenty')
for i=10,20,5 do press('PADRSTICKRIGHT');slot(i) end
BC.db.soloPreset=4;BC.ApplyParty();slot(20);eq(member(40),lastMember,'reuse pooled buttons')
eq(lastMember.unit,'player','reinitialized pooled button')
BC.db.soloPreset=2;BC.ApplyParty();slot(10);centered();combat=true
nativeTarget='A';units.focus='B';tick();slot(10);native(lt,1,91,'player');native(lt,1,92,'softenemy')
press('PADRSTICKDOWN');slot(10);eq(nativeTarget,'A','practice stick edge preserves lock')
press('PADRSTICKUP');slot(9);eq(nativeTarget,nil,'practice stick clears a friendly lock');native(lt,1,91,'player')
nativeTarget='enemy';press('PADRSTICKDOWN');slot(10);eq(nativeTarget,'enemy','practice stick preserves an enemy lock')
nativeTarget='A'
count=2;tick();BC.RefreshParty(true);eq(demo.shown,false,'native visibility driver hides protected frames in combat')
idle('player');eq(nativeTarget,'A','join does not replace a hard target');eq(cv.GamePadStickAxisButtons,'0','test stick released')
combat=false;BC.ApplyParty();nativeTarget='enemy';tick();idle('player')
chord('PADDRIGHT');press('PADRSTICKDOWN');picked('party1')
count=0;BC.RefreshParty(true);picked(nil);eq(demo.shown,true,'returns when solo')
eq(header.attrs.cursor,'player','forget live cursor on return to practice')
idle('player');eq(BC.SoloSlot(header),1,'reset preview position');eq(cursor.anchor,member(1),'no old position after leave')
chord('PADDRIGHT');slot(1);press('PADRSTICKRIGHT');for i=7,10 do press('PADRSTICKDOWN');slot(i) end
badge(top,'stick')
EditModeManagerFrame.editing=true;BC.RefreshParty(true);eq(demo.shown,false,'yield to native edit preview')
eq(BattleCatRaidGroup1Member1.unit,nil,'release player while hidden')
EditModeManagerFrame.editing=false;CompactRaidFrameContainer.flowOrientation='horizontal';BC.RefreshParty(true)
centered()
slot(10);press('PADRSTICKUP');slot(5);press('PADRSTICKLEFT');slot(4)
CompactRaidFrameContainer.groupMode='flush';CompactRaidFrameContainer.flowMaxPerLine=4;BC.RefreshParty(true)
centered()
eq(#demo.flowFrames,10,'combined raid style');eq(member(4).template,'CompactRaidGroupUnitFrameTemplate','combined native unit')
slot(4);press('PADRSTICKDOWN');slot(8);eq(member(8).unit,'player','combined real unit')
BC.db.soloPreset=4;CompactRaidFrameContainer.flowMaxPerLine=40;BC.ApplyParty();slot(8)
eq(#demo.flowFrames,40,'forty ungrouped members');eq(header.attrs['solo-columns'],40,'forty horizontal stops')
if client then
    eq(demo:GetWidth(),40*93,'wide layout does not wrap unexpectedly')
    eq(demo:GetWidth()*demo.scale<=UIParent:GetWidth(),true,'wide preview fits on screen')
end
local oldLast=member(40)
BC.db.soloPreset=1;BC.ApplyParty();slot(5);eq(#demo.flowFrames,5,'shrink combined grid')
eq(oldLast.shown,false,'hide surplus combined members');eq(oldLast.unit,nil,'clear combined units')
eq(demo.scale,1,'restore normal scale on shrink')
CompactRaidFrameContainer.flowMaxPerLine=3;BC.RefreshParty(true)
eq(header.attrs['solo-columns'],5,'horizontal five-person preview stays one row')
checkLB();slot(5)
chord('PADDLEFT');icons(top,2,true)
native(top,2);slot(2);native(top,2);slot(5);native(top,4);slot(1)
native(top,1);slot(5);chord('PADDRIGHT')
BC.db.soloPreset=2;CompactRaidFrameContainer.flowMaxPerLine=4;BC.ApplyParty();slot(5)
press('PADRSTICKRIGHT');press('PADRSTICKRIGHT');press('PADRSTICKRIGHT');slot(8)
CompactRaidFrameContainer.flowOrientation='vertical';CompactRaidFrameContainer.flowMaxPerLine=10;BC.RefreshParty(true)
centered()
press('PADRSTICKRIGHT');slot(8);press('PADRSTICKDOWN');slot(9);press('PADRSTICKDOWN');slot(10)
pad=false;BC.ApplyParty();eq(demo.shown,false,'no test grid in keyboard UI')
pad=true;BC.ApplyParty();slot(10)
combat=true;BC.db.solo=false;BC.ApplyParty();slot(10);eq(BC.PartyPending(),true,'setting waits for combat end')
combat=false;BC.ApplyParty();eq(demo.shown,false,'option off');eq(BC.SoloSlot(header),nil,'real grid restored');soloNative()
eq(header.attrs.choice,nil,'closing practice forgets mode');eq(header.attrs['solo-cursor'],1,'closing practice forgets cursor')
-- A future client change must not leave the persisted toggle retrying at
-- every login or prevent real group targeting and the RB gate from starting.
local failure,notified
function geterrorhandler()return function(err)failure=err end end
function BC.NotifyOptions(key)notified=key end
local nameUpdater=CompactUnitFrame_UpdateName
CompactUnitFrame_UpdateName=function()error('preview failure')end
BC.db.solo=true;BC.ApplyParty();CompactUnitFrame_UpdateName=nameUpdater
assert(failure and failure:find('preview failure'))
eq(BC.db.solo,false,'preview fails closed');eq(notified,'solo','restore option')
eq(demo.shown,false,'no partial raid preview');soloNative()
count=2;BC.RefreshParty(true);idle('player');chord('PADDRIGHT');press('PADRSTICKDOWN');picked('party1')
PartyFrame={MemberFrame1=object(UIParent)}
local portrait=PartyFrame.MemberFrame1
portrait.unit='party1';portrait.HealthBarContainer={HealthBar=object(portrait)}
portrait.ManaBar=object(portrait);portrait.Name=object(portrait);portrait.Portrait=object(portrait)
BC.RefreshParty(true)
solidOutline()
checkHintLayer()
eq(cursor.points.TOP.anchor,portrait.Name,'include party member name')
eq(cursor.points.LEFT.relative,'RIGHT','skip party portrait')
eq(cursor.points.BOTTOM.anchor,portrait.ManaBar,'include party member power')
nativeTarget=units.party1;tick();BC.RefreshParty(false);picked('target')
native(lt,1,91,'target');press('PADRSTICKDOWN');picked('party2');eq(nativeTarget,nil,'cleared friendly selection')
native(lt,1,91,'party2');press('PADRSTICKUP');picked('party1')
eq(cursor.points.BOTTOM.anchor,portrait.ManaBar,'soft pick portrait')
nativeTarget=units.party2;chord('PADDRIGHT');picked(nil);BC.RefreshParty(false)
idle('party1');eq(nativeTarget,units.party2,'exit preserves original manual target')
nativeTarget='enemy';chord('PADDRIGHT');picked('party1');native(lt,1,91,'party1')
combat=true;rb:Show();assert(bindings.PADDLEFT);count=0;tick();BC.RefreshParty(true)
eq(next(bindings),nil,'combat leave releases held RB and stick');rb:Hide();soloNative()
combat=false;BC.ApplyParty();soloNative();combat=true;count=2;tick();BC.RefreshParty(true)
reserved(rb,true);idle('player');chord('PADDRIGHT');press('PADRSTICKDOWN');picked('party1');native(lt,1,91,'party1')
chord('PADDLEFT');native(top,4);picked('party2');eq(nativeTarget,'enemy','enemy stays locked')
count=0;tick();BC.RefreshParty(true);soloNative()
eq(header.attrs['fallback-row'],nil,'combat leave drops fallback position')
count=2;tick();BC.RefreshParty(true);idle('player');chord('PADDLEFT');picked('player');native(top,4);picked('party1')
combat=false;BC.ApplyParty();picked('party1');chord('PADDLEFT');idle('party1')
-- Even with the mode already off, leaving can't carry the old pick into a new raid.
count=0;BC.RefreshParty(true);soloNative()
CompactRaidFrameContainer=raidFrames[1]:GetParent();raid=true;count=8;BC.RefreshParty(true)
idle('raid1');eq(cursor.anchor,raidFrames[1],'entry points at self');eq(nativeTarget,'enemy','entry retains enemy')
chord('PADDLEFT');picked('raid1');for _,edge in ipairs(cursor.edges)do eq(edge:IsVisible(),true,'explicit mode shows selection')end
BC.ApplyParty(true);idle('raid1')
eq(targets,0,'BattleCat never selects a hard target');assert(not CastSpell and not ControllerForever)
function Frame:SetID(id)assert(not combat or depth>0);self.id=id end
assert(loadfile('tests/double.lua'))(client,Frame,object,bar,device,BC,header,eq,tick,function(on)combat=on end)
print('Friends: '..checks..' checks passed ('..(client and 'client secure wrappers, driver, action bar, targeting and casting' or 'mock')..')')
