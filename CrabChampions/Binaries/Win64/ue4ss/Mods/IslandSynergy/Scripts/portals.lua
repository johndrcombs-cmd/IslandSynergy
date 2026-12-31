-- Read-only. No vote hooks, server calls, spawned world actors or retained handles.
return function(game,rank)
local M={}
local get,valid=game.get,game.valid
local pools={'Damage','Critical','Elemental','Speed','Luck','Health','Economy','Skill','Greed','Upgrade','Random','Anvil','Relic','Spiked','Epic','Legendary','Regeneration','Key'}
local function numeric(x) return type(x)=='number' and x==x and x>=0 and x<1e15 and x or nil end
local function state(pc)
    local lib=StaticFindObject('/Script/Engine.Default__GameplayStatics')
    if valid(lib) then return lib:GetGameState(pc) end
end
function M.context(pc)
    local ctx={}
    local ok,gs=pcall(state,pc)
    if ok and valid(gs) then ctx.island=numeric(get(gs,'CurrentIsland')) end
    for _,obj in ipairs({pc.Pawn,pc.PlayerState}) do
        local health=get(obj,'HealthInfo');local hp=numeric(get(health,'CurrentHealth'));local cap=numeric(get(health,'CurrentMaxHealth'))
        if hp and cap and cap>0 then ctx.hp=math.min(1,hp/cap);break end
    end
    return ctx
end
local function reward(o,info)
    local id,alt=get(info,'RewardLootPool'),get(info,'LootPool')
    if id and alt and id~=alt then return nil,'conflict' end
    id=id or alt or get(o,'RewardLootPool')
    if id==nil then id=get(get(info,'NextIslandInfo'),'RewardLootPool') end
    return pools[id],id
end
local function candidate(o)
    local info=get(o,'PortalInfo')
    local island=get(o,'IslandType') or get(info,'IslandType')
    local name=game.id(o) or ''
    local label,id=reward(o,info)
    local sig=name:gsub('_%d+$','')..':'..tostring(id)..'/'..tostring(island)
    if not info or get(info,'bIsInited')==false then return nil,sig..':waiting' end
    if (not numeric(island) or island<4 or island>=12) or name:find('NewRun') or name:find('ContinueRun') or name:find('Lobby') or name:find('Loop') or name:find('Biome') then return nil,sig..':travel' end
    if island==9 or name:find('_Shop') then label='Shop' end
    if not label then return nil,sig end
    local mods=get(info,'ChallengeModifiers');local danger=mods and #mods or 0
    local blessing=get(info,'Blessing') or 0
    local blessed=blessing~=0
    local oneHit,noHealing=false,false
    if danger>32 then return nil,sig..':bad modifiers' end
    -- Build 26671791: OneHit=1, NoHealing=2, DeathWish blessing=6.
    for i=1,danger do
        local value=mods[i]
        if type(value)~='number' then
            local ok,n=pcall(function() return value:get() end)
            if not ok or not numeric(n) then return nil,sig..':unknown modifier' end
            value=n
        end
        if value==1 then oneHit=true elseif value==2 then noHealing=true end
    end
    sig=sig..':mods='..danger..':blessing='..tostring(blessing)
    return {actor=o,label=label,height=blessed and 595 or danger>0 and 425 or 380,
        arena=island==4,risk=danger,oneHit=oneHit,noHealing=noHealing,deathWish=blessing==6,elite=island==10 or island==11},sig
end
local function score(p,route)
    local b=p.plan;local t=p.tags;local h=p.have;local name=route.label
    local values={
        Economy={16+31*b.econ+(h.MoneyIsPower and 5 or 0),'Build crystal income'},
        Health={18+22*b.life+30*b.urgent,'Build a health buffer'},
        Regeneration={15+19*b.heal+40*b.urgent,'Restore health'},
        Luck={20+16*b.luck,'More future loot'},
        Damage={26+13*b.late,'Scale damage'},
        Critical={19+math.min(19,7*(t.critical or 0))-(h.AntiCrit and 10 or 0),'Build on crits'},
        Elemental={19+math.min(19,10*p.elements)+(h.ElementalExpert and 4 or 0),'Build on debuffs'},
        Skill={18+math.min(17,(p.family.AbilityMod or 0)*4+(p.family.MeleeMod or 0)*2),'Develop abilities'},
        Speed={18+(h.SpeedIsPower and 12 or 0)+(h.WindUp and 6 or 0),'Improve speed'},
        Upgrade={23+13*b.late,'Upgrade your stacks'},Relic={32,'Relic options'},Epic={33,'Epic options'},Legendary={43,'Legendary options'},
        Random={19,'Mixed rewards'},Anvil={25,'Upgrade options'},Key={10,'Key'},Greed={5,'Risky trade'},Spiked={7,'Health cost'},Shop={21,'Shop'}}
    local v=values[name];if not v then return end
    local penalty=route.risk*(5+6*b.urgent)+(route.elite and 4+10*b.urgent or 0)
    if name=='Health' and b.urgent>.5 then v[2]='Low health' end
    if route.oneHit or route.deathWish or (route.noHealing and (b.urgent>.4 or not p.plan.hpKnown)) then return -100,'Risky route' end
    local growth=0
    if route.arena and v[1]>=15 then
        for _,key in ipairs({'Fortitude','Paycheck','Gemstone','RingOfVigor','RingOfWisdom','TurboRing'}) do
            if h[key] then growth=growth+1 end
        end
    end
    local boost=math.min(9,growth*3)
    if boost>=4 and b.urgent<.4 then v[2]='Arena triggers your perks' end
    return v[1]+boost-penalty,v[2]
end
-- Resolve map keys or values inside ForEach while wrappers are valid.
local function address(param)
    if type(param)~='table' and type(param)~='userdata' then return end
    local ok,value=pcall(function() return param:get() end)
    if not ok then value=param end
    if type(value)~='table' and type(value)~='userdata' then return end
    local success,id=pcall(function() return valid(value) and value:GetAddress() end)
    if success and id and id~=0 then return id end
end
local function members(pc,actors)
    local ok,gs=pcall(state,pc)
    if not ok or not valid(gs) then return nil,nil,'no-state' end
    local list=get(gs,'CurrentPortals');if not list then return nil,nil,'world' end
    local readable,count=pcall(function() return #list end)
    if not readable then return nil,0,'count' end
    if count<2 or count>8 then return nil,0,'count='..count end
    local allowed,side,seen,bad={},nil,0,false
    local function collect(k,v)
        local a,b=address(k),address(v)
        local key,value=a and actors[a],b and actors[b]
        if (not key and not value) or (key and value) then bad=true;return end
        local which=key and 'key' or 'value';local id=key and a or b
        if allowed[id] or (side and side~=which) then bad=true;return end
        side=which;allowed[id]=true;seen=seen+1
    end
    local success=pcall(function()
        if type(list)=='table' and not list.ForEach then
            for i=1,count do collect(i,list[i]) end
        else list:ForEach(collect) end
    end)
    if not success then return nil,0,'iteration' end
    if bad or seen~=count then return nil,0,('membership=%d/%d'):format(seen,count) end
    return allowed,count,side..'='..count
end
function M.select(pc,focus,owned,ctx)
    if ctx and ctx.hp==0 then return nil,'downed' end
    if not valid(focus) or valid(get(pc.PlayerState,'ChosenPortal')) then return nil,'already voted' end
    local world=pc:GetWorld();if not valid(world) then return nil,'world unavailable' end
    local p=rank.profile(owned,ctx or {});local found,parts={},{}
    local complete,matched=true,false
    local actors={}
    for _,o in ipairs(FindAllOf('CrabPortal') or {}) do
        if valid(o) and not get(o,'bHidden') and not get(o,'bActorIsBeingDestroyed') then
            local w=o:GetWorld()
            if valid(w) and w:GetAddress()==world:GetAddress() then actors[o:GetAddress()]=o end
        end
    end
    local ok,allowed,expected,source=pcall(members,pc,actors)
    if not ok then return nil,'unreadable group','collection' end
    local focused=focus:GetAddress()
    for addr,o in pairs(actors) do
        if not allowed or allowed[addr] then
            local success,r,sig=pcall(candidate,o)
            if not success then r=nil;sig='unreadable reward' end
            parts[#parts+1]=sig
            if r then
                found[#found+1]=r
                if addr==focused then matched=true end
            else complete=false end
        end
    end
    table.sort(parts);local report=source..' '..table.concat(parts,',')
    if expected==0 then return nil,'unreadable group',report end
    if (expected and #found~=expected) or not matched or not complete or #found<2 or #found>8 then return nil,'no complete choice',report end
    local best,second,winner,why=-math.huge,-math.huge
    for _,r in ipairs(found) do
        local v,w=score(p,r);if not v then return nil,'unknown reward',report end
        if v>best then second,best,winner,why=best,v,r,w elseif v>second then second=v end
    end
    if best<23 or best-second<4 then return nil,'close or risky',report end
    return winner,why,report
end
return M
end
