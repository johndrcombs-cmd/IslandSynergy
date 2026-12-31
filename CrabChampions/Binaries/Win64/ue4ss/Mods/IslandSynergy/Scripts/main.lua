-- IslandSynergy | standalone experimental UE4SS chest advisor.
local dir=assert(debug.getinfo(1,'S').source:match('^@(.*[/\\])[^/\\]+$'))
local game=dofile(dir..'adapter.lua')
local rank=dofile(dir..'rank.lua')
local valid=game.valid
local routes=dofile(dir..'portals.lua')(game,rank)
local enabled,longRun=true,true
local note,lastError
local function log(msg) print('[IslandSynergy] '..msg..'\n') end
local function trace(s)
    if s~=note then log(s);note=s end
end
local function localPlayer()
    for _,pc in ipairs(FindAllOf('CrabPC') or {}) do
        if valid(pc) and pc:IsLocalController() and valid(pc.PlayerState) and valid(pc.Pawn) then return pc end
    end
end
local crown=dofile(dir..'crown.lua')
local details=false
local advice=dofile(dir..'advice.lua')(rank)
local store=dofile(dir..'shop.lua')(game)
local function hide() crown.hide();crown.notice(nil) end
local function modeLabel(status)
    local mode=longRun and 'Long Run' or 'Classic'
    local suffix=not enabled and 'Advisor disabled' or (details and status)
    crown.mode('IslandSynergy  /  '..mode..(suffix and '  /  '..suffix or ''),enabled)
end
local skipped={['too close or weak']='No clear winner',['unsupported choice']='Unsupported choice',
    ['invalid level']='Unknown item level',conflict='Build conflict'}
local function reading()
    return false,nil,nil,'Reading chest...'
end
local function reason(info)
    return info.why..(info.estimate and '  /  '..info.estimate or '')
end
local function focusNote(offer,info,other)
    if not details then return end
    if info.warning then return '!  '..offer.label..'  /  '..info.warning,true end
    if other and info.estimate then return offer.label..'  /  '..info.estimate,false end
end
local function shopAdvice(pc,focus,offer,owned,snapshot,sizes,ctx)
    local ok,q,status=pcall(store.quote,focus,pc.PlayerState)
    if not ok or not q then
        local msg=ok and status or tostring(q)
        trace(snapshot..' | No complete group; chest sizes: '..table.concat(sizes,',')..' | shop: '..tostring(msg));return reading()
    end
    local detail=advice.inspect(owned,offer,ctx)
    local good,verdict=store.evaluate(detail,q)
    local price=tostring(q.cost)
    trace(snapshot..' | Shop '..q.source..' cost='..price..' wallet='..tostring(q.wallet)..' | '..verdict)
    local message,warn=focusNote(offer,detail,false)
    if good then
        return crown.draw(pc,offer,'Shop '..price..'  /  '..reason(detail),details,'shop'),message,warn
    end
    if details and not message then message=offer.label..'  /  '..verdict end
    return false,message,warn
end
local function advise(pc)
    local focus=pc.Pawn.BestInteractable
    if not valid(focus) then note=nil;return false,nil,nil,'No item in focus' end
    if not focus:IsA('/Script/CrabChampions.CrabInteractPickup') then
        if focus:IsA('/Script/CrabChampions.CrabChest') then note=nil;return reading() end
        if not focus:IsA('/Script/CrabChampions.CrabPortal') then note=nil;return false,nil,nil,'No item in focus' end
        if not longRun then note=nil;return false,nil,nil,'Portal advice off' end
        local ctx=routes.context(pc)
        local owned=game.inventory(pc.PlayerState,pc.Pawn)
        local pick,why,signature=routes.select(pc,focus,owned,ctx)
        trace(('Portals %s | island=%s hp=%s | %s: %s'):format(signature or '-',ctx.island or '?',
            ctx.hp and math.floor(ctx.hp*100) or '?',pick and pick.label or 'skip',why))
        if pick then return crown.draw(pc,pick,why,details,'portal') end
        if why=='already voted' then return end
        return false,nil,nil,why=='close or risky' and 'No clear portal' or 'Reading portals...'
    end
    local ctx=longRun and routes.context(pc) or nil
    local inspected=game.offer(focus)
    if not inspected then trace('Pickup focused | waiting for item data');return reading() end
    local owned=game.inventory(pc.PlayerState,pc.Pawn)
    local build={}
    for id,n in pairs(owned) do build[#build+1]=id..':'..n end
    table.sort(build)
    local snapshot='Focus '..inspected.id..' level='..inspected.level..' | gear '..table.concat(build,',')
    local chests=FindAllOf('CrabChest') or {}
    local ok,choices=pcall(game.chest,chests,focus)
    if not ok then trace(snapshot..' | chest read: '..tostring(choices));return reading() end
    if not choices then
        local sizes={}
        for _,c in ipairs(chests) do
            if valid(c) then local a=game.get(c,'SpawnedPickups');sizes[#sizes+1]=a and #a or '?' end
        end
        return shopAdvice(pc,focus,inspected,owned,snapshot,sizes,ctx)
    end
    local descriptions={}
    for i,offer in ipairs(choices) do descriptions[i]=offer.id..':'..offer.level end
    local index,why,info=rank.pick(owned,choices,ctx)
    local chosen=index and advice.inspect(owned,choices[index],ctx)
    if chosen and not chosen.eligible then index=nil;why='conflict' end
    trace(snapshot..' | Options '..table.concat(descriptions,',')..' | '..(index and choices[index].id..' ('..why..', '..info.confidence..')' or 'skip: '..why))
    local message,warn
    if details then
        local other=index and choices[index].actor:GetAddress()~=focus:GetAddress()
        message,warn=focusNote(inspected,advice.inspect(owned,inspected,ctx),other)
    end
    if index then return crown.draw(pc,choices[index],reason(chosen),details,info.confidence),message,warn end
    return false,message,warn,skipped[why] or 'No clear winner'
end
local requested=false
local function tick()
    if requested then
        requested=false
        local n=dofile(dir..'inspect.lua').export(game)
        log('Exported '..n..' loaded assets to IslandSynergy-items.tsv')
    end
    local pc=localPlayer()
    if not pc then hide();crown.mode(nil);return end
    if not enabled then hide();modeLabel();return end
    local drawn,message,warn,status=advise(pc)
    if not drawn then crown.hide() end
    crown.notice(message,warn)
    modeLabel(status)
end
RegisterKeyBind(Key.F4,{ModifierKey.CONTROL},function()
    longRun=not longRun;note=nil;log(longRun and 'Long Run mode' or 'Classic mode')
end)
RegisterKeyBind(Key.F5,{ModifierKey.CONTROL},function() details=not details end)
RegisterKeyBind(Key.F7,{ModifierKey.CONTROL},function() requested=true end)
RegisterKeyBind(Key.F6,{ModifierKey.CONTROL},function() enabled=not enabled;note=nil;log(enabled and 'Advisor enabled' or 'Advisor disabled') end)
LoopInGameThreadWithDelay(125,function()
    local ok,err=pcall(tick)
    if not ok then pcall(hide);pcall(modeLabel,'Read error');if err~=lastError then log(tostring(err)) end end
    lastError=err
end)
log('0.4.2 alpha | Long Run | Ctrl+F4 mode | Ctrl+F5 details | Ctrl+F6 toggle | Ctrl+F7 local catalog')
