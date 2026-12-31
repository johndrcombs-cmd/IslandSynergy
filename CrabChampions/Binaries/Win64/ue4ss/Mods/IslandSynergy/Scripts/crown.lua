-- HUD primitives only: gold pixel crown, dark contour and three highlights.
-- No font glyph, texture download, or changes to stock item cards required.
local M={}
local ink={R=.035,G=.014,B=.009,A=.95}
local gold={R=1,G=.54,B=.015,A=1}
local shine={R=1,G=.91,B=.35,A=1}
local shade={R=.68,G=.21,B=.008,A=1}
local function rect(parent,w,x,y,width,height)
    local slot=parent:AddChildToCanvas(w)
    slot:SetPosition({X=x,Y=y});slot:SetSize({X=width,Y=height})
    return slot
end
local function mount(tree,root)
    local function create(kind,name)
        local class=StaticFindObject('/Script/UMG.'..kind)
        local obj=StaticConstructObject(class,tree,FName('IslandSynergy_'..name,1))
        assert(obj and obj:IsValid(),'cannot create '..kind);return obj
    end
    local frame=create('CanvasPanel','Pick');frame:SetVisibility(1)
    local function block(x,y,w,h,c)
        local b=create('Border','Tile'..frame:GetChildrenCount()); b:SetBrushColor(c)
        b:SetVisibility(3);rect(frame,b,x,y,w,h)
    end
    -- Pixel coordinates in a 32x26 widget. Layer outlines before fills.
    block(1,5,7,10,ink);block(24,5,7,10,ink);block(12,0,8,13,ink)
    block(4,9,24,15,ink);block(9,5,14,6,ink)
    block(3,7,3,6,gold);block(26,7,3,6,gold);block(14,2,4,11,gold)
    block(11,7,10,7,gold);block(6,11,20,7,gold);block(6,19,20,3,gold)
    block(6,15,20,2,shade);block(14,11,4,4,shine);block(14,2,4,3,shine)
    block(3,7,3,3,shine);block(26,7,3,3,shine);block(9,19,14,1,shine)
    local text=create('TextBlock','Reason');text:SetVisibility(1);text:SetJustification(1)
    pcall(function() local font=text.Font;font.Size=11;text:SetFont(font) end)
    text:SetColorAndOpacity({SpecifiedColor=shine,ColorUseRule=0})
    text:SetShadowOffset({X=1,Y=1});text:SetShadowColorAndOpacity(ink)
    rect(frame,text,-294,-24,620,24)
    local slot=rect(root,frame,0,0,32,26);slot:SetAlignment({X=.5,Y=1});slot:SetZOrder(45)
    return frame
end
local function mountNotice(tree,root)
    local w=StaticConstructObject(StaticFindObject('/Script/UMG.TextBlock'),tree,FName('IslandSynergy_Focus',1))
    assert(w and w:IsValid(),'cannot create focus notice')
    w:SetVisibility(1);w:SetJustification(1)
    pcall(function() local f=w.Font;f.Size=12;w:SetFont(f) end)
    w:SetShadowOffset({X=1,Y=1});w:SetShadowColorAndOpacity(ink)
    local slot=rect(root,w,0,0,710,38)
    slot:SetAnchors({Minimum={X=.5,Y=.15},Maximum={X=.5,Y=.15}})
    slot:SetAlignment({X=.5,Y=.5});slot:SetZOrder(44)
    return w
end
local modeKey
local function mountMode(tree,root)
    modeKey=nil -- a new HUD may reuse the old widget address
    local w=StaticConstructObject(StaticFindObject('/Script/UMG.TextBlock'),tree,FName('IslandSynergy_Mode',1))
    assert(w and w:IsValid(),'cannot create mode label')
    w:SetVisibility(1);w:SetJustification(1)
    pcall(function() local f=w.Font;f.Size=11;w:SetFont(f) end)
    w:SetShadowOffset({X=1,Y=1});w:SetShadowColorAndOpacity(ink)
    local slot=rect(root,w,0,-18,540,22)
    slot:SetAnchors({Minimum={X=.5,Y=1},Maximum={X=.5,Y=1}})
    slot:SetAlignment({X=.5,Y=1});slot:SetZOrder(43)
    return w
end
local function find(create,notice)
    local wanted=notice=='mode' and 'IslandSynergy_Mode' or notice and 'IslandSynergy_Focus' or 'IslandSynergy_Pick'
    for _,ui in ipairs(FindAllOf('UI_Gameplay_OLD_C') or {}) do
        if ui:IsValid() and ui:IsInViewport() and ui.WidgetTree:IsValid() then
            local root=ui.WidgetTree.RootWidget
            if root:IsValid() and root:IsA('/Script/UMG.CanvasPanel') then
                for i=root:GetChildrenCount()-1,0,-1 do
                    local w=root:GetChildAt(i)
                    if w:IsValid() and w:GetFName():ToString()==wanted then return w end
                end
                if create then return (notice=='mode' and mountMode or notice and mountNotice or mount)(ui.WidgetTree,root) end
            end
        end
    end
end
function M.mode(label,enabled)
    if not label and not modeKey then return end
    local w=find(label~=nil,'mode')
    if not w then modeKey=nil;return end
    if not label then w:SetVisibility(1);modeKey=nil;return end
    local key=tostring(w:GetAddress())..':'..label
    if key~=modeKey then
        local tint=enabled and shine or {R=1,G=.59,B=.34,A=1}
        w:SetColorAndOpacity({SpecifiedColor=tint,ColorUseRule=0})
        w:SetText(FText(label));modeKey=key
    end
    w:SetVisibility(3)
end
local noticeVisible,lastNotice=false,nil
function M.notice(message,isWarning)
    if not message and not noticeVisible then return end
    local w=find(message~=nil,true)
    if not w then return end
    if not message then
        w:SetVisibility(1);noticeVisible=false;lastNotice=nil;return
    end
    local key=tostring(w:GetAddress())..':'..tostring(isWarning)..':'..message
    if lastNotice~=key then
        local color=isWarning and {R=1,G=.43,B=.18,A=1} or shine
        w:SetColorAndOpacity({SpecifiedColor=color,ColorUseRule=0})
        w:SetText(FText(message));lastNotice=key
    end
    w:SetVisibility(3);noticeVisible=true
end
local function project(pc,actor,height)
    local lib=StaticFindObject('/Script/UMG.Default__WidgetLayoutLibrary')
    if not lib or not lib:IsValid() then return end
    local pos=actor:K2_GetActorLocation();local screen={X=0,Y=0}
    local success=lib:ProjectWorldLocationToWidgetPosition(pc,{X=pos.X,Y=pos.Y,Z=pos.Z+(height or 95)},screen,true)
    if success==false then return false end
    if success and type(screen.X)=='number' and type(screen.Y)=='number' and
       (screen.X~=0 or screen.Y~=0) then return {X=screen.X,Y=screen.Y} end
end
local shown,lastMode,lastLabel=false,nil,nil
function M.hide()
    if not shown then return end
    local w=find(false);if w then w:SetVisibility(1) end
    shown=false;lastLabel=nil
end
function M.draw(pc,pick,why,detail,confidence)
    local ok,xy=pcall(project,pc,pick.actor,pick.height)
    if ok and xy==false then return end
    local fallback=not ok or not xy
    local frame=find(true);if not frame then return end
    local text=frame:GetChildAt(frame:GetChildrenCount()-1)
    local anchor=fallback and {X=.5,Y=.23} or {X=0,Y=0}
    local slot=frame.Slot
    slot:SetAnchors({Minimum=anchor,Maximum=anchor});slot:SetPosition(fallback and {X=0,Y=0} or xy)
    if detail or fallback then
        local label=pick.label..(detail and ('  /  '..why..(confidence=='lean' and '  (lean)' or '')) or '')
        local key=tostring(text:GetAddress())..':'..label
        if key~=lastLabel then text:SetText(FText(label));lastLabel=key end
        text:SetVisibility(3)
    else text:SetVisibility(1);lastLabel=nil end
    frame:SetVisibility(3);shown=true
    local mode=fallback and 'HUD fallback' or 'world projection'
    if mode~=lastMode then print('[IslandSynergy] Crown: '..mode..'\n');lastMode=mode end
    return true
end
return M
