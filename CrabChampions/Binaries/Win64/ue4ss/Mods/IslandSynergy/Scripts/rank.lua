-- IslandSynergy 0.4.0: comparative estimates, not a combat meter.
local dir=assert(debug.getinfo(1,'S').source:match('^@(.*[/\\])[^/\\]+$'))
local db=dofile(dir..'catalog.lua')
local strategy=dofile(dir..'strategy.lua')
local M={}
function M.tags(id) return db[id] and db[id].tags end
local element={fire=true,ice=true,poison=true,lightning=true,arcane=true}
local counter={FireRing='ice',IceRing='fire',LightningRing='poison',PoisonRing='lightning'}
local function tagsOf(row)
    local t={}; for _,tag in ipairs(row.tags) do t[tag]=true end;return t
end
local function profile(owned,ctx)
    local p={tags={},have={},family={},disabled={},elements=0,owned=owned,diversity=0}
    local ids={};for id,n in pairs(owned) do if n>0 and db[id] then ids[#ids+1]=id end end
    table.sort(ids)
    for _,id in ipairs(ids) do
        local r=db[id];local n=owned[id];local v=math.min(3,1+math.log(n,2)*.4)
        p.have[r.key]=n
        if r.family=='Weapon' then p.gun=r end
        if counter[r.key] then p.disabled[counter[r.key]]=true end
        p.family[r.family]=(p.family[r.family] or 0)+v
        local tags=tagsOf(r)
        for _,tag in ipairs(r.tags) do
            if not (element[tag] and tags.amp) then p.tags[tag]=(p.tags[tag] or 0)+v end
        end
        if r.offer then p.diversity=p.diversity+1 end
    end
    for tag in pairs(element) do
        if p.disabled[tag] then p.tags[tag]=nil end
        if p.tags[tag] then p.elements=p.elements+1 end
    end
    if ctx then p.plan=strategy.plan(p,ctx) end
    return p
end
M.profile=profile
-- Unconditional shot multipliers only. Static base buffs are additive within a
-- bucket. Full magazines, perfect hits, no proc damage, no other sources.
local direct={DamageShot=true,BlindFire=true,RecoilShot=true,HeavyHitter=true,
    HighCaliber=true,AcceleratingShot=true,BigShot=true,GlueShot=true,TimeShot=true,
    HeavyShot=true,SnakeShot=true,ZigZagShot=true,ChaoticShot=true,SpiralShot=true,
    BoomerangShot=true,OrbitingShot=true,Juiced=true}
local function normalized(p,extra,level)
    local w=p.gun;if not w or not w.rate or w.rate<=0 or w.mag<=0 then return end
    local dmg,rate,mag,speed=1,1,1,1
    local function add(row,n)
        local key=row.key;local v=n*(row.buff or 0)/100
        if direct[key] then dmg=dmg+v end
        if key=='RapidFire' or key=='Supercharged' or key=='Juiced' then rate=rate+v end
        if key=='Juiced' or key=='RingOfReloading' then speed=speed+v end
        if key=='HeavyHitter' then rate=rate-n*row.debuff/100 end
        if key=='BigMag' then mag=mag+v end
    end
    for id,n in pairs(p.owned) do if n>0 and db[id] then add(db[id],n) end end
    if extra then add(extra,level) end
    if rate<=0 then return end
    if p.have.AmmoCache then mag=mag*2 end
    local reload=w.infinite and 0 or w.reload/speed
    local capacity=w.mag*mag/(1+.25*((p.have.HighCaliber or 0)+(extra and extra.key=='HighCaliber' and level or 0)))
    return dmg*capacity/(capacity/(w.rate*rate)+reload)
end
local function gain(p,r,n)
    if not r or not (direct[r.key] or r.key=='RapidFire' or r.key=='Supercharged' or r.key=='BigMag' or r.key=='RingOfReloading') then return end
    local before,after=normalized(p),normalized(p,r,n)
    if before and after then return after/before-1 end
end
function M.gain(owned,id,n) return gain(profile(owned),db[id],n or 1) end
local function score(p,id,n)
    local r=db[id];local k,f=r.key,r.family;local h,t=p.have,p.tags
    local flags=tagsOf(r);local prev=p.owned[id] or 0
    local near=(t.near or 0)>(t.far or 0);local far=(t.far or 0)>(t.near or 0)
    local fast=p.gun and p.gun.rate>=8
    local score=r.base;local why=({WeaponMod='shot output',MeleeMod='melee',AbilityMod='ability'})[f] or r.tags[1]
    local weight=0
    local function adjust(v,reason)
        score=score+v
        if reason and v>weight then why,weight=reason,v end
    end
    -- A weak affinity never beats an actual disabling effect.
    for _,tag in ipairs(r.tags) do
        if p.disabled[tag] then return -100,'disabled by ring' end
        if element[tag] and t[tag] then adjust((flags.amp and 16 or 9)+math.min(7,3*t[tag]),tag..' synergy')
        elseif tag=='turret' or tag=='critical' or tag=='knockback' or tag=='healing' or tag=='rocks' or tag=='combo' or tag=='armor' or tag=='dot' then
            if t[tag] then adjust(math.min(11,t[tag]*5),tag..' synergy') end
        end
    end
    if counter[k] and t[counter[k]] then adjust(-20) end
    if flags.amp and weight==0 then adjust(-8) end
    if flags.near then adjust(near and 11 or far and -10 or 0,'close range') end
    if flags.far then adjust(far and 12 or near and -14 or 0,'long range') end
    if f=='WeaponMod' then
        adjust(3+math.min(5,(p.family.WeaponMod or 0)*.7),'weapon fit')
        if fast and (flags.trigger or flags.ammo or flags.multishot) then adjust(5,'rapid hits') end
        if flags.multishot and (t.trigger or h.FireShot or h.PoisonShot or h.IceShot) then adjust(4,'more hit rolls') end
        if flags.trigger and h.DiceShot then adjust(6,'trigger boost') end
        if flags.pattern then adjust(near and -2 or -9) end
        if k=='BlindFire' or k=='RecoilShot' then
            if h.GripTape then adjust(4,'reduced handling cost')
            elseif near then adjust(-2);adjust(4,'close range') else adjust(far and -21 or -9) end
        elseif k=='AcceleratingShot' or k=='BigShot' or k=='HeavyShot' then adjust(far and -10 or near and 2 or -4,'short travel')
        elseif k=='GripTape' and (h.BlindFire or h.RecoilShot) then adjust(12,'offset spread / recoil')
        elseif k=='EscalatingShot' or k=='WindUp' then
            adjust(k=='EscalatingShot' and -9 or -3)
            if h.EfficientShot or h.BigMag or h.AmmoCache then adjust(5,'longer bursts') end
            if p.gun and p.gun.mag>=65 then adjust(10,'large magazine') end
        elseif k=='DiceShot' then adjust(math.min(15,(t.trigger or 0)*5)-5,'trigger stacking')
        elseif k=='BouncingShot' then adjust(h.BlindFire and 6 or 1,'second hit chances')
        elseif k=='SharpShot' and fast then adjust(8,'fast flat damage')
        elseif k=='MagShot' and h.BigMag then adjust(8,'magazine synergy') end
        if flags.reload and (h.EfficientShot or h.BigMag) then adjust(-5) end
    elseif f=='MeleeMod' or f=='AbilityMod' then
        adjust(math.min(14,(p.family[f] or 0)*3),f=='MeleeMod' and 'melee build' or 'ability build')
        if f=='MeleeMod' and near then adjust(3,'close range') end
        if k=='IronExplosion' or k=='IronClaws' then adjust(-5) end
        if k=='ImplodingExplosion' then adjust(h.BiggerBoom and 0 or -4) end
        if k=='PotentClaws' then adjust(math.min(12,4*p.elements),'debuff stacks') end
    end
    if k=='ElementalSpecialist' then adjust(p.elements==1 and 17 or -13,'one element')
    elseif k=='ElementalExpert' then adjust(math.min(24,p.elements*7),'multiple elements')
    elseif k=='AntiCrit' and t.critical then adjust(-15)
    elseif k=='CriticalThinking' then adjust(t.critical and 6 or -7,'critical build')
    elseif k=='HealthIsPower' or k=='Banana' then adjust(math.min(13,4*(t.health or 0)),'health scaling')
    elseif k=='MoneyIsPower' then adjust(math.min(12,(t.economy or 0)*5),'crystal income')
    elseif k=='SpeedIsPower' then adjust(h.SpeedDemon and 9 or -7,'movement scaling')
    elseif k=='Collector' then adjust(math.min(17,p.diversity),'inventory scaling')
    elseif k=='Minimalist' then adjust(-math.min(12,p.diversity))
    elseif k=='BigChests' and h.LimitedLoot then adjust(14,'restore choices')
    elseif k=='Regenerator' and h.AmberResin then adjust(10,'healing boost') end
    local g=gain(p,r,n)
    if g then
        adjust(math.min(65,24*math.log(1+math.max(-.8,g),2)), 'shot output')
    else
        adjust(math.min(12,5*math.log(1+n/(1+prev),2))-5)
    end
    if prev>0 then
        if f=='Relic' then return -100,'already equipped' end
        adjust(3,'existing stack')
        if r.limited then adjust(-math.min(12,prev*1.5)) end
    end
    if p.plan then adjust(strategy.bonus(p,k,flags)) end
    return score,why,g
end
-- Evaluate one offer without turning it into an unconditional recommendation.
function M.inspect(owned,id,n,ctx)
    local row=db[id]
    if not row or type(n)~='number' or not math.tointeger(n) or n<1 or n+(owned[id] or 0)>255 then return end
    local p=profile(owned,ctx)
    local s,why,delta
    if row.offer then s,why,delta=score(p,id,n) end
    return {profile=p,row=row,tags=tagsOf(row),score=s,reason=why,model=delta}
end
-- Scores are preferences, not percentages. Unknown mechanics and close calls
-- abstain instead of forcing an arbitrary winner. Never rely on offer order.
function M.pick(owned,offers,ctx)
    if #offers<2 then return nil,'not a choice' end
    local p=profile(owned,ctx)
    local best,second,index,why,delta=-math.huge,-math.huge
    local scores={}
    for i,o in ipairs(offers) do
        local id,n=o,1
        if type(o)=='table' then id,n=o.id,o.level end
        if not db[id] or not db[id].offer then return nil,'unsupported choice' end
        if not math.tointeger(n) or n<1 or n+(owned[id] or 0)>255 then return nil,'invalid level' end
        local s,reason,g=score(p,id,n);scores[i]=s
        if s>best then second,best,index,why,delta=best,s,i,reason,g
        elseif s>second then second=s end
    end
    local gap=best-second
    if best<16 or gap<3 then return nil,'too close or weak' end
    return index,why,{margin=gap,scores=scores,confidence=gap>=10 and 'strong' or 'lean',model=delta}
end
return M
