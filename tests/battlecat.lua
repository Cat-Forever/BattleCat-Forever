-- Run with Lua 5.1 from the project root. This mock exercises the actual addon
-- files and UI callbacks; no game install, CF sources or account files required.
local pad, combat, refuse, direct = true, false, false, true
local log, writes, timers, frames, seen, secret = {}, {}, {}, {}, {}, {}
local cv = { SoftTargetEnemy="1", SoftTargetWithLocked="1", SoftTargetMatchLocked="1" }
local units = {}
local n = 0
local function check(test, why) n=n+1; assert(test, why) end
local function noop() end
local f = {}
f.__index=f
local function object(t, parent)
    return setmetatable({kind=t, parent=parent, scripts={}, visible=true, level=1}, f)
end
UIParent=object('ui')
function CreateFrame(t, _, parent)
    local frame=object(t, parent)
    frames[#frames+1]=frame
    return frame
end
for _,method in ipairs({'SetSnapToPixelGrid','SetTexelSnappingBias','SetAllPoints',
    'SetHitRectInsets','SetJustifyH','SetWidth','SetColorTexture','SetAlpha','EnableMouse'}) do f[method]=noop end
function f:CreateTexture() return object('Texture',self) end
function f:CreateFontString() return object('FontString',self) end
function f:SetTexture(v) self.path=v end
function f:SetTexCoord(left,right,top,bottom)
    assert(left>=0 and right<=1 and right-left==1/16 and top>=0 and bottom<=1 and bottom-top==1/8)
    self.cell=left*16 + top*128
end
function f:Show() self:SetShown(true) end
function f:Hide() self:SetShown(false) end
function f:SetShown(v)
    if v==self.visible then return end
    self.visible=v
    local cb=self.scripts[v and 'OnShow' or 'OnHide']
    if cb then cb(self) end
end
function f:IsShown() return self.visible end
function f:IsVisible() return self.visible and (not self.parent or self.parent:IsVisible()) end
function f:IsForbidden() return self.forbidden end
function f:SetPoint(_,anchor,_,x,y) self.relative,self.dy=anchor,y end
function f:ClearAllPoints() self.relative=nil end
function f:SetFrameStrata(strata) self.strata=strata end
function f:GetFrameStrata() return self.strata or (self.parent and self.parent:GetFrameStrata()) or 'MEDIUM' end
function f:SetFrameLevel(x) self.level=x end
function f:GetFrameLevel() return self.level end
function f:SetSize(x,y) self.width,self.height=x,y end
function f:SetText(t) self.text=t end
function f:SetChecked(b) self.checked=b end
function f:GetChecked() return self.checked end
function f:GetUnit() return self.unitToken end
function f:RegisterEvent(e) seen[e]=self end
f.RegisterUnitEvent=f.RegisterEvent
function f:UnregisterEvent(e) seen[e]=nil end
function f:SetScript(s,fn) self.scripts[s]=fn end
local function fire(event, ...)
    local frame=assert(seen[event],event)
    frame.scripts.OnEvent(frame,event,...)
end
C_Timer={After=function(_,fn) timers[#timers+1]=fn end}
local function flush()
    local batch=timers; timers={}
    for _,call in ipairs(batch) do call() end
    assert(#timers==0,'unexpected retry loop')
end
local function signal(...) fire(...);flush() end
function GetLocale() return TEST_LOCALE or 'zhCN' end
function issecretvalue(v) return v==secret end
function InCombatLockdown() return combat end
InputUtil={IsGamepadUIEnabled=function() return pad end}
C_CVar={GetCVar=function(k) return cv[k] end,SetTempCVar=function(k,v)
    writes[#writes+1]=v
    assert(not combat and k=='SoftTargetMatchLocked')
    if refuse then error('Unavailable') end
    cv[k]=v
    fire('CVAR_UPDATE',k,v)
end}
local function plate(id)
    local p=object('nameplate')
    p.UnitFrame=object('unit',p);p.UnitFrame.healthBar=object('bar',p.UnitFrame)
    p.unitToken='nameplate'..id
    units[p.unitToken]=p
    return p
end
local A,B=plate(1),plate(2)
C_NamePlate={GetNamePlates=function() return {A,B} end,GetNamePlateForUnit=function(alias)
    if direct then return units[alias] end
end}
function UnitCanAttack(_,u) return not units[u].friend end
function UnitExists(u) return units[u]~=nil end
function UnitIsUnit(a,b) if units[b].hidden then return secret end; return units[a]==units[b] end
function UnitIsDeadOrGhost(u) return units[u] and units[u].dead or false end
SlashCmdList={}
local panel
Settings={RegisterCanvasLayoutCategory=function(p)panel=p; return {GetID=function()return 'BattleCat' end} end,
    RegisterAddOnCategory=noop, OpenToCategory=function(id)assert(id=='BattleCat');panel:Show() end}
local out=print
print=function(s)log[#log+1]=s end
local function loadAddon()
    local ns={}
    for line in io.lines('BattleCat/BattleCat.toc') do
        local src=line:match('^([%w]+%.lua)')
        if src then assert(loadfile('BattleCat/'..src))('BattleCat',ns) end
    end
    return ns
end
local ns=loadAddon()
local gold,blue=frames[1],frames[2]
BattleCatSettings={size=TEST_SIZE or 32,offset=22,spin=false,free=true}
fire('ADDON_LOADED','OtherAddon'); check(not ns.db,'addon name filter')
fire('ADDON_LOADED','BattleCat')
fire('PLAYER_LOGIN')
check(ns.db.size==(TEST_SIZE==40 and 40 or 46) and ns.db.spin==false and ns.db.lock,'saved settings normalized')
check(ns.db.harmful==false and not ns.CastingActive(),'casting defaults off')
check(ns.db.speed==2 and ns.db.partyMode==nil,'fast stick, no picker on first load')
check(ns.db.solo==false and ns.soloSizes[ns.db.soloPreset]==10,'solo raid test defaults off with 10 players')
local cmd=assert(SlashCmdList.BATTLECAT)
units.target,units.softenemy=A,B
signal('PLAYER_ENTERING_WORLD')
check(#writes==1 and cv.SoftTargetMatchLocked=='0','independent mode')
check(gold.relative==A.UnitFrame.healthBar and blue.relative==B.UnitFrame.healthBar,'two distinct plates')
check(gold:GetFrameStrata()=='LOW' and blue:GetFrameStrata()=='LOW','both world markers below MEDIUM map and bags')
check(gold:GetFrameLevel()>blue:GetFrameLevel(),'gold still wins when the markers overlap')
check(gold:IsVisible() and blue:IsVisible() and not gold.scripts.OnUpdate,'static setting')
cmd('');check(panel:IsVisible(),'options open')
check(panel.hard:GetFrameStrata()==panel:GetFrameStrata() and panel.soft:GetFrameStrata()==panel:GetFrameStrata(),
    'settings samples stay on their panel')
cmd('spin on');check(gold.scripts.OnUpdate and blue.scripts.OnUpdate and not gold.icon:IsShown(),'spin')
-- Run the actual marker callback at the apex and for the full 57s joint cycle.
-- At 57 seconds both the 0.95s hop and the 3s atlas loop come back to zero.
for _,m in ipairs({gold,blue}) do
    local tick=m.scripts.OnUpdate
    local anchor=m.relative
    tick(m,.474); local left=m.atlas.dy
    tick(m,.001); local top=m.atlas.dy
    ns.RefreshMarkers(true)
    tick(m,.001); local right=m.atlas.dy
    check(math.abs(top-13)<1e-7 and left<top and top-left<.001 and math.abs(right-left)<1e-7,'continuous apex across refresh')
    check(m.atlas.cell==20 and m.scripts.OnUpdate==tick and m.atlas:IsVisible(),'no atlas/visibility reset at apex')
    for _,fps in ipairs({30,60,90,120,144,165,240}) do
        m:Hide(); m:Show()
        local previous=0
        for frame=1,57*fps do
            tick(m,1/fps)
            local y=m.atlas.dy
            assert(y>=0 and y<=13.000001 and math.abs(y-previous)<=52/(.95*fps)+.000001,'position jump')
            assert(m.atlas:IsVisible() and not m.icon:IsShown() and m.relative==anchor,'unexpected texture or anchor change')
            local expected=(frame/fps%3)*128/3
            assert(math.abs((m.atlas.cell-expected+64)%128-64)<=1.00001,'wrong rotation cell')
            previous=y
        end
        check(math.abs(previous)<1e-6,'closed hop cycle at '..fps..' fps')
    end
end
cmd('spin off');check(not gold.scripts.OnUpdate and not blue.scripts.OnUpdate and gold.icon:IsShown(),'static icons do not move')
cmd('spin on')
cmd('size 90');cmd('offset -90');check(gold.width==64 and blue.width==53 and gold.dy==-12,'limits')
cmd('reset');check(gold.width==46 and blue.width==38 and gold.dy==22,'reset')
cmd('preview off');check(not blue:IsVisible() and gold:IsVisible() and cv.SoftTargetMatchLocked=='0','preview independent')
cmd('preview on');cmd('lock off');check(not gold:IsShown() and blue:IsVisible() and not gold.scripts.OnUpdate,'lock only hidden')
cmd('lock on');panel:Hide()
units.softenemy=A
signal('PLAYER_SOFT_ENEMY_CHANGED');check(not blue:IsVisible() and not blue.scripts.OnUpdate and gold:IsVisible(),'coincident')
units.target=nil
signal('PLAYER_TARGET_CHANGED');check(blue:IsVisible() and not gold:IsVisible(),'soft without lock')
units.target=B
fire('PLAYER_TARGET_CHANGED');fire('NAME_PLATE_UNIT_ADDED','nameplate2');fire('PLAYER_SOFT_ENEMY_CHANGED')
check(#timers==1,'batched events');flush()
check(gold.plate==B and blue.plate==A,'swap')
check(gold:GetFrameStrata()=='LOW' and blue:GetFrameStrata()=='LOW','animation and target swaps keep markers below panels')
check(gold.atlas.cell==0 and gold.atlas.dy==0 and blue.atlas.cell==0 and blue.atlas.dy==0,'face-on after swap')
fire('NAME_PLATE_UNIT_REMOVED','nameplate2')
check(not gold:IsVisible() and not gold.relative and blue:IsVisible(),'immediate detach')
B:Hide();flush();check(not gold:IsVisible(),'hidden')
B:Show(); B.forbidden=true;signal('NAME_PLATE_UNIT_ADDED','nameplate2');check(not gold:IsVisible(),'forbidden')
B.forbidden=nil;B.friend=true;signal('UNIT_FACTION','target');check(not gold:IsVisible(),'friendly')
B.friend=nil;signal('UNIT_FACTION','target');check(gold:IsVisible(),'hostile')
B.dead=true;signal('UNIT_HEALTH','target');check(not gold:IsVisible(),'dead')
B.dead=false;direct=false;signal('PLAYER_TARGET_CHANGED');check(gold.plate==B and blue.plate==A,'alias fallback')
A.hidden=true;signal('PLAYER_SOFT_ENEMY_CHANGED');check(not blue:IsVisible(),'restricted comparison')
A.hidden=nil;direct=true
B.UnitFrame.healthBar.forbidden=true;signal('PLAYER_TARGET_CHANGED');check(gold.relative==B,'fallback anchor')
combat=true;cmd('free off');check(#writes==1 and ns.Status()==ns.L.pending and not blue:IsVisible(),'defer restore')
combat=false;signal('PLAYER_REGEN_ENABLED');check(#writes==2 and cv.SoftTargetMatchLocked=='1','restore after combat')
combat=true;cmd('free on');cmd('free off');combat=false;signal('PLAYER_REGEN_ENABLED');check(#writes==2,'cancel queued activation')
cmd('free on');check(#writes==3,'enabled again')
pad=false;cv.SoftTargetMatchLocked='1';signal('INPUT_DEVICE_INTERFACE_TRANSITION')
check(#writes==3 and gold:IsVisible() and not blue:IsVisible() and ns.Status()==ns.L.pad,'keyboard mode')
pad=true;combat=true;signal('INPUT_DEVICE_INTERFACE_TRANSITION');check(#writes==3 and ns.Status()==ns.L.pending,'defer in combat')
combat=false;signal('PLAYER_REGEN_ENABLED');check(#writes==4 and cv.SoftTargetMatchLocked=='0','restore on pad')
cv.SoftTargetMatchLocked='1';signal('CVAR_UPDATE','SoftTargetMatchLocked');cmd('free off');check(#writes==4,'external value respected')
cv.SoftTargetMatchLocked='0';cmd('free on');cmd('free off');check(#writes==4,'do not undo pre-existing setting')
cv.SoftTargetMatchLocked='1';refuse=true;cmd('free on');check(ns.Status()==ns.L.conflict,'refused write')
refuse=false;signal('GAME_PAD_ACTIVE_CHANGED');check(ns.Status()==ns.L.active,'reconnect')
cv.SoftTargetEnemy='0';check(ns.Status()==ns.L.disabled,'external soft enemy disable');cv.SoftTargetEnemy='1'
fire('PLAYER_TARGET_CHANGED');fire('PLAYER_LEAVING_WORLD');flush()
check(not gold:IsVisible() and not blue:IsVisible(),'no late reattach')
signal('PLAYER_ENTERING_WORLD');check(gold:IsVisible() and blue:IsVisible(),'rezoning')
-- Exercise the real settings checkbox, including the case of missing bars.
cmd(''); local opt={}
for _,v in ipairs(frames) do if v.kind=='CheckButton' then opt[#opt+1]=v end end
local harmful=opt[5];check(harmful and not harmful:GetChecked(),'harmful checkbox exists and is clear')
cmd('solo on');check(ns.db.solo and opt[6]:GetChecked(),'solo command updates canvas')
cmd('solo off');check(not ns.db.solo and not opt[6]:GetChecked(),'disable solo test')
cmd('solo 40');check(ns.db.solo and ns.db.soloPreset==4 and opt[6]:GetChecked(),'canvas set and enable 40')
cmd('solo off');cmd('solo 15');check(not ns.db.solo and ns.db.soloPreset==4,'reject unsupported count')
cmd('solo on');check(ns.db.solo and ns.db.soloPreset==4,'on restores saved count')
cmd('solo off')
harmful:SetChecked(true);harmful.scripts.OnClick(harmful)
check(ns.db.harmful and not ns.CastingActive() and ns.CastStatus()==ns.L.noBars,'no bars -> safe fallback')
cmd('harmful off');check(not ns.db.harmful and not harmful:GetChecked(),'chat cmd and panel stay in sync')
local key=object('gamepad')
key.IsProtected=function()return true end
key.GetGamepadPageUnitSlotID=function()return 11 end
function f:SetAttribute(k,v) assert(not combat); self[k]=v end
local wraps=0
function SecureHandlerWrapScript() assert(not combat); wraps=wraps+1 end
GamepadActionBarBindingUtil={IsBindablePageUnitSlotID=function(i)return i==11 end}
GamepadMainActionBarFrame={PageUnit={GetPageableActionBarsInIndexOrder=function() return {{actionButtons={key}}} end}}
function SecureCmdOptionParse() return units.mouseover and 'mouseover' or 'softenemy' end
combat=true;cmd('harmful on');check(not ns.CastingActive() and ns.CastPending() and wraps==0,'no combat installs')
combat=false;signal('PLAYER_REGEN_ENABLED');check(ns.CastingActive() and wraps==1,'activate after combat')
local C=plate(3);units.mouseover=C;signal('UPDATE_MOUSEOVER_UNIT')
check(blue.plate==C and gold.plate==B,'preview follows casting priority')
combat=true;cmd('harmful off');check(ns.CastingActive() and ns.CastStatus()==ns.L.pendingOff,'defer combat disable')
combat=false;signal('PLAYER_REGEN_ENABLED');check(not ns.CastingActive() and blue.plate==A,'preview returns to softenemy')
cmd('harmful on');cmd('free off');check(not ns.CastingActive(),'disabling independent mode also disables redirect')
cmd('free on');check(ns.CastingActive() and wraps==1,'no double-wrapping')
cmd('reset');check(not ns.db.harmful and not ns.CastingActive(),'reset disarms casting')
signal('PLAYER_LOGOUT');check(cv.SoftTargetMatchLocked=='1','logout restore')
check(not TargetUnit and not SetBinding and not CastSpell,'no casting or binding APIs required')

-- A second login with the native controller list, loaded after PLAYER_LOGIN.
Settings=nil
ns=loadAddon()
fire('ADDON_LOADED','BattleCat');fire('PLAYER_LOGIN')
check(not ns.category and seen.ADDON_LOADED,'wait for the Settings module')
local order={}
local rows,category,sample={}, {GetID=function() return 42 end}, object('preview')
local layout={AddInitializer=function(self,row) self.preview=row end}
MinimalSliderWithSteppersMixin={Label={Right=1}}
Settings={
    VarType={Boolean='boolean',Number='number'},
    RegisterCanvasLayoutCategory=function() error('canvas would bypass the gamepad list') end,
    RegisterVerticalLayoutCategory=function(name) assert(name=='BattleCat');return category,layout end,
    CreateElementInitializer=function(template) assert(template=='BattleCatPreviewTemplate');return {} end,
    RegisterProxySetting=function(cat,id,kind,title,default,get,set)
        assert(cat==category and id:match('^BATTLECAT_') and not rows[id] and title~='')
        assert(type(default)==kind and type(get())==kind)
        local row={default=default,get=get,set=set,NotifyUpdate=function(self)self.display=get()end}
        order[#order+1]=id
        rows[id]=row
        return row
    end,
    CreateCheckbox=function(_,row) assert(type(row.get())=='boolean');row.checkbox=true end,
    CreateControlTextContainer=function()
        return {Add=function(self,id,text) self[id]=text end,GetData=function(self)return self end}
    end,
    CreateDropdown=function(_,row,options) row.choices=options() end,
    CreateSliderOptions=function(low,high,step) return {low=low,high=high,step=step,
        SetLabelFormatter=function(self,_,format)self.format=format end} end,
    CreateSlider=function(_,row,options) row.options=options end,
    RegisterAddOnCategory=function(cat)assert(cat==category and not category.registered);cat.registered=true end,
    OpenToCategory=function(id)assert(id==42);layout.preview:InitFrame(sample) end,
}
fire('ADDON_LOADED','OtherAddon');check(not ns.category,'unrelated module ignored')
fire('ADDON_LOADED','Blizzard_Settings_Shared')
check(category.registered and not seen.ADDON_LOADED,'register once and release listener')
signal('PLAYER_ENTERING_WORLD')
cmd=SlashCmdList.BATTLECAT
cmd(''); local marker=sample.hard;cmd('')
check(marker and marker==sample.hard and sample.status.text==ns.L.active,'reusable inline preview and live status')
for _,key in ipairs({'FREE','PREVIEW','LOCK','SPIN','HARMFUL','SOLO'}) do
    check(rows['BATTLECAT_'..key].checkbox,'native checkbox: '..key)
end
check(ns.db.double and rows.BATTLECAT_DOUBLE.default,'double bars enabled on preview build')
cmd('double off');check(not ns.db.double and not rows.BATTLECAT_DOUBLE.display,'disable double bars')
rows.BATTLECAT_DOUBLE.set(true);check(ns.db.double,'restore double bars from settings')
local size,offset=rows.BATTLECAT_SIZE,rows.BATTLECAT_OFFSET
local speed=rows.BATTLECAT_SPEED
local preset=rows.BATTLECAT_SOLOPRESET
check(order[1]=='BATTLECAT_SOLO' and order[2]=='BATTLECAT_SOLOPRESET','test controls first')
check(preset.default==2 and #preset.choices==4,'four native dropdown choices')
for i,count in ipairs({5,10,20,40})do
    check(preset.choices[i]==ns.L.soloCount:format(count),'show actual size '..count)
    preset.set(i);check(not ns.db.solo and ns.db.soloPreset==i,'choose without enabling')
end
rows.BATTLECAT_SOLO.set(true);preset.set(3)
check(ns.db.solo and ns.soloSizes[ns.db.soloPreset]==20,'enable and select using native rows only')
for i,count in ipairs({5,10,20,40})do
    cmd('solo '..count)
    check(preset.display==i and rows.BATTLECAT_SOLO.display,'command updates both native rows '..count)
end
rows.BATTLECAT_SOLO.set(true);check(ns.db.solo and rows.BATTLECAT_SOLO.get(),'solo option is saved')
check(speed.default==2 and speed.options.high==3 and speed.options.format(2)==ns.L.speeds[2],'localized fast default')
cmd('speed fastest');check(speed.display==3 and ns.db.speed==3,'fastest command')
speed.set(1);check(ns.db.speed==1,'normal still selectable')
check(size.options.low==16 and size.options.high==64 and size.default==46 and size.options.step==1,'size range')
check(offset.options.low==-12 and offset.options.high==80 and offset.options.format(-5)=='-5','signed offset')
size.set(41);offset.set(-5)
check(marker.width==41 and marker.dy==-5 and ns.db.size==41,'slider updates saved values and sample')
rows.BATTLECAT_LOCK.set(false);check(not marker:IsVisible(),'native toggle updates preview')
combat=true;rows.BATTLECAT_HARMFUL.set(true)
check(ns.CastPending() and not ns.CastingActive(),'controller respects combat deferral')
combat=false;signal('PLAYER_REGEN_ENABLED');check(ns.CastingActive(),'deferred controller change applied')
cmd('size 63');check(size.display==63,'command updates native slider')
cmd('reset');check(size.display==46 and offset.display==22 and speed.display==2 and preset.display==2 and rows.BATTLECAT_SOLO.display==false and rows.BATTLECAT_HARMFUL.display==false
    and not ns.CastingActive() and marker:IsVisible(),'reset synchronizes native rows, sample and casting')
BattleCatSettings={speed=1,partyMode='stick'}
ns=loadAddon();fire('ADDON_LOADED','BattleCat')
check(ns.db.speed==2 and ns.db.partyMode==nil,'upgrade speed but discard the old saved party mode')
SlashCmdList.BATTLECAT('speed normal');SlashCmdList.BATTLECAT('solo 20')
ns=loadAddon();fire('ADDON_LOADED','BattleCat')
check(ns.db.speed==1,'normal chosen after upgrade survives reload')
check(ns.db.solo and ns.db.soloPreset==3,'solo count survives reload')
BattleCatSettings={speed=3}
ns=loadAddon();fire('ADDON_LOADED','BattleCat')
check(ns.db.speed==3,'preserve saved fastest')
out(GetLocale()..': '..n..' checks passed')
