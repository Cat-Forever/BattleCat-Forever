-- Extension to the secure input fixture in friends.lua. Only the extra frame
-- artwork, device and cursor are stubs; the installed UI can dispatch clicks
-- and process external binds through its real mixins.
local client,Frame,object,bar,device,BC,h,eq,tick,combat=...
local main=GamepadMainActionBarFrame
local edit=object(UIParent); GamepadActionBarEditFrame=edit;edit:Hide()
local page=main.PageUnit
local top,lt,rt,both=unpack(page:GetPageableActionBarsInIndexOrder())
local keys={false,false,false,false}; device.buttons=keys
local index={PADLTRIGGER=0,PADRTRIGGER=1,PADLSHOULDER=2,PADRSHOULDER=3}
C_GamePad.ButtonBindingToIndex=function(k)return index[k] end
local now=0
function GetTime() return now end
function IsKeyDown(k)return keys[index[k]+1]end
GamepadMode={IsLeftModifierDown=function()return keys[1] end,IsRightModifierDown=function()return keys[2] end}
local function noop()end
local function setup(p,l,r)
    setmetatable(p,Frame);p.children={};p.shown=true;p.num=1;p.actionBars={topBar=top,leftBar=l,rightBar=r,bottomBar=both}
    p.GetCurrentPage=function()return p.num end
    p.GetActiveBar=function()return p.activeBar end
    p.SetActiveActionBar=function()error('addon must not take over native focus')end
    p.ShouldUseCompactLayout=function()return p.compact end
    p.simulateNativeModifier=function()
        p.activeBar=keys[1] and keys[2] and both or keys[1] and l or keys[2] and r or top
    end
    p.ActionBarModKeyDownStateCheck=function()error('addon must not drive native modifier refresh')end
    p.LeftCenteredAnchor=object();p.RightCenteredAnchor=object();p.BottomCenteredAnchor=object()
    p:simulateNativeModifier()
end
setup(page,lt,rt);edit.PageUnit={};setup(edit.PageUnit,bar(8),bar(16))
if client then
    Constants={GamepadActionBarConstants={NUM_PAGES_PER_GAMEPAD_ACTION_BAR_PAGE_UNIT=4,
        NUM_STANDARD_PAGES_PER_GAMEPAD_ACTION_BAR_PAGE_UNIT=3,NUM_RESERVED_SLOTS_PER_GAMEPAD_ACTION_BAR_PAGE_UNIT=4,
        NUM_PAGEABLE_SLOTS_PER_GAMEPAD_ACTION_BAR_PAGE_UNIT_STANDARD_PAGE=32}}
    C_GamepadUI={GetFirstGamepadActionStorageSlotIndex=function()return 101 end,
        IsValidGamepadActionStorageSlotIndex=function(i)return i>=101 and i<=184 end}
    function import()return {}end
    for _,f in ipairs({'ActionBindingUtil','ActionBarEditFrame'})do
        assert(loadfile(client..'/Blizzard_GamepadActionBars/'..f..'.lua'))()
    end
else
    GamepadActionBarBindingUtil.GetGamepadStorageSlotIndexFromPageAndPageUnitSlotID=function(p,i)return 96+(p-1)*28+i end
end
local slot=GamepadActionBarBindingUtil.GetGamepadStorageSlotIndexFromPageAndPageUnitSlotID
local editL,editR=edit.PageUnit.actionBars.leftBar,edit.PageUnit.actionBars.rightBar
for _,b in ipairs({lt,rt,editL,editR})do
    for _,key in ipairs(b.actionButtons)do
        key.id=slot(1,key.slot);key.SlotArt=object(key);key.SlotArt:SetAtlas('idle'..key.slot)
    end
end
Frame.SetTextColor=noop;Frame.SetSwipeTexture=noop;Frame.Clear=noop
function Frame:GetAtlas()return self.atlas end
function Frame:SetCooldownFromDurationObject(d)self.duration=d end
local emptySlot
C_ActionBar={GetActionTexture=function(i)return i==emptySlot and 0 or i end,GetActionDisplayCount=function()return '' end,
    GetActionCooldownDuration=function(i)return {slot=i}end}
function Frame:SetAlpha(a)self.alpha=a end
InputIconTextureSetUtility.GetNormalActiveInputIconButtonTexture=function(k)return k..'-normal' end
function Frame:SetBlendMode(mode)self.blend=mode end
function Frame:CreateAnimationGroup()return object()end
function Frame:CreateAnimation(kind)assert(kind=='Alpha');return object(self)end
function Frame:SetToFinalAlpha(value)self.final=value end
function Frame:SetTarget(texture)self.texture=texture end
function Frame:SetDuration(d)self.duration=d end
function Frame:SetFromAlpha(value)self.from=value end
function Frame:SetToAlpha(value)self.to=value end
function Frame:Play()self.playing=true;self.starts=(self.starts or 0)+1 end
function Frame:Stop()self.playing=false end
InputIconTextureSetUtility.GetActiveInputIconButtonTextures=function(k)return {[1]=k..'-normal',[4]=k..'-focus'} end
local create,driver=CreateFrame
function CreateFrame(kind,name,parent,template)
    local art=template=='GamepadActionBarEditModeFocusBackground'
    assert(not template or template=='CooldownFrameTemplate' or art,'only passive mirrors allowed')
    local f=create(kind,name,parent,template)
    if art then
        for _,k in ipairs({'EditBackgroundFocus','AnimEditDustLeft','AnimEditDustRight','AnimEditBgLeft','AnimEditBgRight',
            'FocusParticles1','FocusParticles2','FocusParticles3','EditFocusLeftStart','EditFocusRightStart','EditFocusAllStart'})do
            f[k]=object(f)
        end
    end
    if not name and not template and parent==UIParent then driver=f end
    return f
end
local last,unavailable
function UseAction(id)last=id end
function GetActionInfo(id) if id~=unavailable then return 'spell',id end end
local function input(side,dt)
    now=now+(dt or .07)
    local l,r=side==1 or side==3,side==2 or side==3
    local changed=keys[1]~=l or keys[2]~=r
    keys[1],keys[2]=l,r
    if changed then page:simulateNativeModifier();edit.PageUnit:simulateNativeModifier() end
    if InCombatLockdown() then tick() end
    if driver and driver:IsShown() then driver:fire('OnUpdate',dt or .07) end
end
local function double(side)input(0);input(side);input(0);input(side)end
local function press(b,i,expect)
    last=nil;local k=b.actionButtons[i];local original=k.id
    if client then main:PressActionButton(i,'LeftButton',true) else k:Click('LeftButton',true) end
    eq(last,expect,'cast from correct page');eq(k.id,original,'restore ID on down')
    if client then main:PressActionButton(i,'LeftButton',false) else k:Click('LeftButton',false) end
    eq(k.id,original,'restore ID on up');eq(k.attrs.bcDoubleOwner,nil,'no latched owner')
end
assert(loadfile('BattleCat/Double.lua'))('BattleCat',BC)
BC.db.double=true;BC.ApplyDouble();input(0)
eq(BC.DoubleStatus(),'ON','double bars ready')
local left,right=BattleCatDoubleHUD1,BattleCatDoubleHUD2
local idle=BattleCatIdleHUD
-- Use the per-slot footprints, not the transparent rectangular group bounds.
-- Include the initial binding glow on the expanded side in both directions.
local function checkDiagonal(bank,side,owner)
    local frame=bank.frame
    eq(frame.anchor,side==1 and owner.LeftCenteredAnchor or owner.RightCenteredAnchor,'relative to same trigger')
    eq(frame.dx,side==1 and -195 or 195,'native horizontal step')
    eq(frame.dy,66,'lift for binding clearance')
    local narrow={{-92,0},{-58,17},{-24,0},{-58,-17},{25,0},{55,18},{85,0},{55,-18}}
    local wide={{-119,0},{-75,23},{-31,0},{-75,-23},{32,0},{70,23},{108,0},{70,-23}}
    for i,cell in ipairs(bank.cells)do
        eq(cell.dx,wide[i][1],'native expanded X');eq(cell.dy,wide[i][2],'native expanded Y')
        eq(cell.w,i<=4 and 40 or 38,'expanded icon size')
        for j,xy in ipairs(narrow)do
            local extent=cell.w/2+(i<=4 and 5 or 4)+(j<=4 and 16 or 15)
            for _,sign in ipairs({-1,1})do
                local dx=math.abs(frame.dx+sign*(cell.dx-xy[1]))
                local dy=math.abs(frame.dy+sign*(cell.dy-xy[2]))
                assert(dx>extent or dy>extent,'expanded and idle slots overlap')
            end
        end
    end
end
local function checkStyle(bank,side,editing)
    eq(bank.cluster.w,266,'expanded width');eq(bank.cluster.h,86,'expanded height')
    eq(bank.background:IsShown(),true,'section focus')
    eq(bank.prompts[1].atlas,(side==1 and 'PADLTRIGGER' or 'PADRTRIGGER')..'-focus','trigger focused')
    for i,cell in ipairs(bank.cells)do
        eq(cell.shadow:IsShown(),false,'hide idle shadow')
        eq(cell.focusShadow:IsShown(),true,'focused shadow')
        eq(cell.fade.children[1].to,editing and .6 or .4,'native focus strength')
        if editing then
            eq(cell.checked:IsShown(),true,'persistent binding edge')
            eq(cell.checked.blend,'ADD','additive gold edge')
            eq(cell.glow.atlas,i<=4 and 'gamepad-actionbar-fx-squareglw' or 'gamepad-actionbar-fx-circglw','binding flash')
            eq(cell.fade.children[2].duration,.33,'flash length')
            eq(cell.fade.children[2].to,0,'flash fades')
        else
            eq(cell.checked,nil,'no gold gameplay border')
            eq(cell.glow,nil,'no binding flash in gameplay')
        end
    end
    if editing then
        eq(bank.editFX:IsShown(),true,'keybind background')
        eq(bank.editFX.EditFocusAllStart.playing,true,'keybind particles')
    end
end
local function checkIdle(mirror,side,source,editing)
    eq(source:GetAlpha(),0,'expanded native art is not visible')
    eq(mirror:IsShown(),true,'normal-size art visible')
    eq(mirror.anchor,source,'aligned with held trigger')
    eq(mirror.prompt.atlas,(side==1 and 'PADLTRIGGER' or 'PADRTRIGGER')..'-normal','single trigger prompt')
    eq(mirror.scale or 1,1,'normal-size layer never expands')
    for i,cell in ipairs(mirror.cells)do
        local base=slot(1,side*8+i)
        eq(cell.icon.path,base,'idle picture always shows page 1')
        eq(cell.w,i<=4 and 32 or 30,'native collapsed button width')
        eq(cell.glow,nil,'no active glow on the regular layer')
        if not editing then eq(cell.cooldown.duration.slot,base,'cooldown belongs to page 1') end
    end
end
eq(idle:IsShown(),false,'no idle duplicate at rest')
eq(left:IsShown(),true,'full left');eq(right:IsShown(),true,'full right')
local first=left.children[1].children[2]
eq(first.icon.path,slot(3,9),'page 3 mirror texture')
emptySlot=slot(3,9);driver:fire('OnEvent','ACTIONBAR_SLOT_CHANGED');input(0)
eq(first.empty:IsShown(),true,'empty slot after removing action')
emptySlot=nil;driver:fire('OnEvent','ACTIONBAR_SLOT_CHANGED');input(0)
eq(first.empty:IsShown(),false,'filled slot after binding')
for side,b in ipairs({lt,rt})do
    double(side)
    checkIdle(idle,side,b,false)
    checkDiagonal(idle.bank,side,page);checkStyle(idle.bank,side,false)
    emptySlot=slot(1,side*8+1);driver:fire('OnEvent','ACTIONBAR_SLOT_CHANGED');input(side)
    eq(idle.cells[1].empty:IsShown(),true,'base updates while holding')
    eq(idle.bank.cells[1].icon.path,slot(3,side*8+1),'base update independent of extension')
    emptySlot=nil;driver:fire('OnEvent','ACTIONBAR_SLOT_CHANGED');input(side)
    for i,k in ipairs(b.actionButtons) do press(b,i,slot(3,k.slot)) end
    input(0);eq(b:GetAlpha(),1,'restore native brightness')
    eq(idle:IsShown(),false,'release removes substitute')
    input(side);eq(idle:IsShown(),false,'single press stays native');press(b,1,slot(1,b.actionButtons[1].slot))
    input(0);input(side);eq(h:GetAttribute('doubleSide'),nil,'ordinary cast not a tap');input(0)
end
input(1);input(0);input(1,.5);eq(h:GetAttribute('doubleSide'),nil,'expired tap')
input(3);eq(page:GetActiveBar(),both,'combined native');input(0)
lt:SetAlpha(.75);double(1);eq(idle:GetAlpha(),.75,'honor original opacity')
input(3);eq(idle:IsShown(),false,'combined cancels substitute');eq(lt:GetAlpha(),.75,'combined restores original opacity')
input(0);lt:SetAlpha(1);double(1);lt:SetAlpha(.6);input(1)
eq(idle:IsShown(),false,'other owner took over native opacity')
input(0);eq(lt:GetAlpha(),.6,'do not clobber external change');lt:SetAlpha(1)
page.compact=true;input(0);eq(left:IsShown(),false,'compact idle')
double(1);eq(left:IsShown(),true,'compact lt');eq(right:IsShown(),false,'compact hides rt');eq(lt:GetAlpha(),0,'no overlap')
eq(idle:IsShown(),false,'no idle layer in compact mode')
eq(left.anchor,page.BottomCenteredAnchor,'compact still centered')
page.compact=false;input(1);checkIdle(idle,1,lt,false)
page.compact=true;input(1);eq(idle:IsShown(),false,'changing back to compact hides substitute')
unavailable=slot(3,9);press(lt,1,nil);unavailable=nil
page.num=2;input(0);eq(left:IsShown(),false,'no second page mirrors');eq(lt:GetAlpha(),1,'page switch restores native')
page.num=1
local p=edit.PageUnit
if client then
    -- Replay the logged BindSpellBookItem -> EnterBindingMode transition.
    -- The actual client taint tracker is not available in offline Lua.
    local native=GamepadActionBarEditFrameMixin
    edit.SetDisplayedActionPickupInfo=native.SetDisplayedActionPickupInfo
    edit.EnterBindingMode=native.EnterBindingMode;edit.StartListeningForButtons=native.StartListeningForButtons
    edit.DisplaySpellBookItem=noop;edit.RepositionActionDisplayTooltip=noop
    edit.AttemptBindDown=native.AttemptBindDown;edit.BindingInfoFrame=object(edit)
    edit.editModeFooter={HideAndDeactivateBindings=noop};edit.bindingModeFooter={ShowAndActivateBindings=noop}
    GamepadMode.FrameControlsManager={IsFrameSuspended=function()return true end}
    GamepadMode.RegisterInputModifierStateChangeCallback=noop
    C_SpellBook={PickupSpellBookItem=noop}
    local entered=false
    function ShowUIPanel(f)main:Hide();f:Show()end
    function GamepadMode.SetOverrideAllowLeftRightModifiers(on)
        eq(p:GetActiveBar(),top,'binding entry keeps native focus')
        eq(editL.actionButtons[1].id,slot(1,9),'binding entry keeps native IDs')
        entered=on
    end
    native.BindSpellBookItem(edit,2,0)
    eq(entered,true,'native binding transition');eq(edit:GetScript('OnGamePadButtonDown'),native.AttemptBindDown,'native listener installed')
else
    main:Hide();edit:Show()
end
input(0)
for side=1,2 do
    double(side);local b=p:GetActiveBar()
    eq(b,side==1 and editL or editR,'native edit focus untouched')
    checkIdle(BattleCatIdleEdit,side,b,true)
    local bank=BattleCatIdleEdit.bank
    checkDiagonal(bank,side,p);checkStyle(bank,side,true)
    local plays=bank.editFX.EditFocusAllStart.starts
    input(side);eq(bank.editFX.EditFocusAllStart.starts,plays,'hold must not restart binding flash')
    for i=1,8 do
        eq(b.actionButtons[i]:GetID(),slot(3,side*8+i),'only the edit destination changes')
        eq((side==1 and lt or rt).actionButtons[i]:GetID(),slot(1,side*8+i),'gameplay IDs untouched')
    end
    local target=slot(3,side*8+5)
    eq(b.actionButtons[5]:GetID(),target,'edit uses page 3');eq(p.num,1,'no page change')
    if client then
        GamepadRadial={IsShown=function()return false end};p.IsPossessBarActiveBarForPageUnit=function()return false end
        local cursor,placed
        function ClearCursor()cursor=nil end
        function GetCursorInfo()if cursor then return 'spell',cursor end end
        function PlaceAction(i)placed=i;cursor=nil end
        unavailable=target
        setmetatable(edit,{__index=GamepadActionBarEditFrameMixin})
        edit.buttonBindingInfos={{gamepadKey='PAD3',buttonIndex=5}};edit.activeMode='BIND_ACTION'
        edit.pickupFunc=function()cursor=123 end;edit.pickupParams={};edit.ExitBindingMode=noop
        eq(edit:AttemptBindDown('PAD3'),false,'consume external bind');eq(placed,target,'native PlaceAction')
        setmetatable(edit,Frame);unavailable=nil
    end
    input(0);eq(p:GetActiveBar(),top,'edit focus restored')
    eq(bank.editFX:IsShown(),false,'binding backdrop hidden')
    eq(bank.editFX.EditFocusAllStart.playing,false,'stop looping particles')
    eq(bank.cells[1].checked:IsShown(),false,'no gold after release')
    eq(bank.cells[1].glow:IsShown(),false,'no flash after release')
    eq(bank.cells[1].w,32,'collapses on release')
    for i=1,8 do eq(b.actionButtons[i]:GetID(),slot(1,side*8+i),'release restores all edit IDs') end
end
double(1);edit:Hide();eq(editL.actionButtons[1].id,slot(1,9),'exit with trigger down restores edit IDs')
edit:Show();input(0);double(2);p.num=3
for _,k in ipairs(editR.actionButtons)do k.id=slot(3,k.slot) end
input(0);eq(editR.actionButtons[4].id,slot(3,20),'manual page change wins')
p.num=1;for _,k in ipairs(editR.actionButtons)do k.id=slot(1,k.slot) end
input(0);double(2);keys[3]=true;input(2);eq(editR.actionButtons[4].id,slot(1,20),'LB restores slots')
keys[3]=false;input(0);double(1);combat(true);edit:Hide();eq(BC.DoublePending(),true,'no insecure ID restore during combat')
combat(false);BC.ApplyDouble();eq(editL.actionButtons[3].id,slot(1,11),'delayed restore')
main:Show();input(0);combat(true);input(0);input(0);input(0)
eq(SecureStateDriverManager:GetAttribute('updatetime'),.05,'borrow secure sample tick')
double(2);eq(right:IsShown(),true,'combat display');press(rt,8,slot(3,24))
input(0);eq(rt:GetAlpha(),1,'combat restores opacity')
page.compact=false;double(2);checkIdle(idle,2,rt,false);checkStyle(idle.bank,2,false);press(rt,1,slot(3,17))
input(0);eq(idle:IsShown(),false,'full combat release');eq(rt:GetAlpha(),1,'full combat restores native')
input(1);press(lt,1,slot(1,9));input(0);input(1);press(lt,1,slot(1,9))
input(0);double(1);keys[3]=true;input(1);eq(h:GetAttribute('doubleSide'),nil,'LB cancels')
keys[3]=false;input(0);BC.db.double=false;BC.ApplyDouble();eq(BC.DoublePending(),true,'combat defer')
combat(false);tick();tick();BC.ApplyDouble();tick();eq(BC.DoubleStatus(),'OFF','disable')
eq(SecureStateDriverManager:GetAttribute('updatetime'),.2,'restore secure clock')
eq(left:IsShown(),false,'left hidden');eq(right:IsShown(),false,'right hidden')
BC.db.double=true;C_AddOns={IsAddOnLoaded=function(name)return name=='GamepadUIPlus' end}
BC.L.doubleConflict='conflict';BC.ApplyDouble();eq(BC.DoubleStatus(),'conflict','avoid duplicate router')
