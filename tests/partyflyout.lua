local client,button,eq=...
local opened,cast,changes=0,0,0
local function popup()opened=opened+1 end
local function spell()cast=cast+1 end
local function noop()end
local function mix(...)
    local o={}
    for i=1,select('#',...)do for k,v in pairs(select(i,...) or {})do o[k]=v end end
    return o
end
if client then
    local env=setmetatable({CreateFromMixins=mix,CreateAndInitFromMixin=function(m)local o=mix(m);o:Init();return o end,
        CallbackRegistryMixin={SetUndefinedEventsAllowed=noop,OnLoad=noop},C_PetBattles={IsInBattle=noop},
        CastSpellByID=spell,C_Spell={IsActiveSpell=noop}}, {__index=_G})
    for _,name in ipairs({'Blizzard_ActionBar/Shared/ActionButton','Blizzard_GamepadActionBars/ActionBarButton'}) do
        setfenv(assert(loadfile(client..'/'..name..'.lua')),env)()
    end
    local native=env.GamepadActionBarStandardButtonMixin
    env.ActionBarActionButtonMixin.UpdateAction=function(f)f.action=f:CalculateAction()end
    button.UpdateFlyout=env.BaseActionButtonMixin.UpdateFlyout
    button.UpdateAction=native.UpdateAction
    button.UpdateFlyoutActionInfo=native.UpdateFlyoutActionInfo
    button.GetSingleSpellID=native.GetSingleSpellID
    button.HandleFlyoutClickOverride=native.HandleFlyoutClickOverride
    button.CacheFlyoutSpellInfo=function(f)f.spellID=f.isFlyoutAction and f.single or nil end
    button.RegisterUnitEvent=noop;button.UnregisterEvent=noop;button.ApplyPressedStyle=noop
    button.popup={Toggle=popup,Hide=noop}
    button:SetScript('OnAttributeChanged',env.ActionBarActionButtonDerivedMixin.ActionBarActionButtonDerivedMixin_OnAttributeChanged)
    button:SetScript('OnClick',native.TriggerSecureClick)
else
    function button:UpdateAction()
        self.action=self.id>0 and self.id or self:GetEffectiveAttribute('action','LeftButton') or 1
        self.isFlyoutAction=GetActionInfo(self.action)=='flyout'
    end
    button:SetScript('OnAttributeChanged',button.UpdateAction)
    button:SetScript('OnClick',function(f,key,down)
        if f.isFlyoutAction then
            if down then if f.single then spell() else popup() end end
            return
        end
        SecureActionButton_OnClick(f,key,down,true,true)
    end)
end
-- Only clearing a friendly lock requires a temporary action override.
button:HookScript('OnAttributeChanged',function()changes=changes+1 end)
return function(single,normal)
    local previous=button.id
    local original=button:GetAttribute('*action1')
    button.single=single and 123 or nil
    button.id=89;button:UpdateAction(true)
    eq(button.isFlyoutAction,true,'flyout cached before press')
    local before,initialChanges=opened,changes
    local clearing=not normal and UnitCanAssist('player','target')
    button:Click('LeftButton',true)
    if not clearing then eq(changes,initialChanges,'no unnecessary flyout changes') end
    eq(button.id,89,'native slot unchanged')
    eq(button.isFlyoutAction,true,'native flyout restored on press')
    eq(button:GetAttribute('*action1'),original,'restore prior action override')
    eq(button:GetAttribute('bcSavedAction'),nil,'no stale backup')
    eq(button:GetAttribute('*unit-BattleCatClear'),nil,'no leaked clear unit')
    eq(button:GetAttribute('*type-BattleCatClear'),nil,'no clear action left behind')
    button:Click('LeftButton',false)
    eq(opened-before,normal and 1 or 0,'only open popup outside D-pad mode')
    eq(cast,0,'no single flyout spell cast during navigation')
    button.id=previous;button:UpdateAction(true)
end
