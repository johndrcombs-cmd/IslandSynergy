-- Optional view of the same ranking inputs. A model estimate is never total DPS.
return function(rank)
local M={}
local counters={fire='IceRing',ice='FireRing',poison='LightningRing',lightning='PoisonRing'}
local names={IceRing='Ice Ring',FireRing='Fire Ring',LightningRing='Lightning Ring',PoisonRing='Poison Ring'}
local penalties={
    BlindFire='Extra spread can cost hits',RecoilShot='More recoil',HeavyHitter='Slower fire rate',
    HotShot='More incoming damage',AntiCrit='Reduced crit chance',CriticalThinking='Weaker non-crits',
    HighCaliber='Smaller magazine',Brawler='Weaker weapon damage',GlassCannon='Large max health loss',
    LimitedLoot='Fewer chest choices',IronClaws='Longer melee cooldown',IronExplosion='Longer ability cooldown',
    ImplodingExplosion='Smaller blast radius',Juggernaut='More enemies spawn',MegaGreed='More enemies from crystals',
    TriggerRing='Less damage per shot',RingOfPower='Much slower fire rate',BruteForce='More incoming damage',
    BigShot='Slower projectiles',AcceleratingShot='Projectiles start slow',EscalatingShot='Stops firing: ramp resets',
    DoubleTrouble='More enemy health',DamageSeeker='Taking hits costs max health',Weightlifter='Slower movement',
    SlipperySlope='Lose health on island start',Workaholic='Lower max health',Bribe='Hits cost crystals',
    UpTheAnte='More enemies spawn',RisingStar='More enemies spawn',HoarderBackpack='Cannot drop inventory',
    LeapOfFaith='Fall damage enabled',ZigZagShot='Zigzag trajectory',ChaoticShot='Random trajectory'}
local function warning(p,k,t)
    local h=p.have
    for element,ring in pairs(counters) do
        if t[element] and h[ring] then return names[ring]..' disables '..element,true end
        if k==ring then
            if p.tags[element] then return 'Disables your '..element..' effects',true end
            return 'Disables '..element,false
        end
    end
    if k=='AntiCrit' and p.tags.critical then return 'Cuts crit chance in a crit build',true end
    if k=='ElementalSpecialist' and (p.elements>1 or h.RandomShot or h.PrismaticClaws) then return 'Requires exactly one debuff',true end
    if k=='EagleEye' and (p.tags.near or 0)>(p.tags.far or 0) then return 'Needs long range; build favors close',true end
    if k=='DangerClose' and (p.tags.far or 0)>(p.tags.near or 0) then return 'Needs close range; build favors distance',true end
    if k=='BlindFire' and p.tags.far and not h.GripTape then return 'Extra spread hurts long range',true end
    if t.amp and not p.tags.knockback and k=='HeavyImpact' then return 'No known knockback source',true end
    if t.turret and t.amp and not p.tags.turret then return 'Needs a turret source',true end
    if k=='Brawler' and (p.family.WeaponMod or 0)>2 then return 'Weakens your weapon build',true end
    if k=='HotShot' and (h.BruteForce or h.GlassCannon) then return 'Adds incoming damage to a fragile build',true end
    if k=='CriticalThinking' and not p.tags.critical then return 'Non-crits lose damage',true end
    if k=='SteadyShot' and h.TrickShot or k=='TrickShot' and h.SteadyShot then return 'Aim and hipfire bonuses do not overlap',false end
    if k=='ReloadArc' and (h.EfficientShot or h.AmmoCache) then return 'Longer mags mean fewer reloads',false end
    return penalties[k],false
end
local reasons={
    ['rapid hits']='More rolls from rapid hits', ['shot output']='Boosts direct shots', ['existing stack']='Upgrades your stack',
    ['weapon fit']='Fits your weapon', ['long range']='Pairs with distance', ['close range']='Fits close combat',
    ['health scaling']='Builds on max health', ['knockback synergy']='Boosts your knockback build',
    ['fast flat damage']='Flat damage on fast shots', ['second hit chances']='Bounces can recover misses',
    ['trigger stacking']='Boosts chance effects', ['more hit rolls']='More hits for on-hit effects',
    ['multiple elements']='Rewards mixed debuffs', ['one element']='Single-element focus',
    ['restore choices']='Offsets Limited Loot', ['critical synergy']='Builds on crits',
    ['turret synergy']='Supports your turrets', ['melee build']='Fits your melee investment',
    ['ability build']='Fits your ability investment', ['longer bursts']='More time to ramp',
    ['inventory scaling']='Scales with your inventory', ['short travel']='Short travel at close range'}
local function reason(p,k,why)
    local h=p.have
    if k=='GripTape' and (h.BlindFire or h.RecoilShot) then return 'Counters recoil and spread' end
    if k=='BlindFire' and p.tags.near then return 'Close range offsets spread' end
    if k=='AcceleratingShot' and p.tags.near then return 'High damage at close range' end
    if k=='LiquidCore' then return 'Rocks heal or grow max HP' end
    if k=='RapidFire' or k=='Supercharged' then return 'More shots per second' end
    if k=='BigMag' then return 'Less time reloading' end
    if k=='RingOfReloading' then return 'Shorter reloads' end
    if k=='Juiced' then return 'Damage, fire rate and reload' end
    if k=='BouncingShot' and h.BlindFire then return 'Bounces can recover misses' end
    if k=='EfficientShot' and p.gun and p.gun.rate>=8 then return 'Fast hits can refund ammo' end
    return reasons[why] or why or 'Trade-off'
end
local supported={DamageShot=true,RapidFire=true,Supercharged=true,BigMag=true,RingOfReloading=true,Juiced=true}
local function estimate(x)
    local p,k=x.profile,x.row.key;local h=p.have
    if not supported[k] or not x.model or not p.gun then return end
    if h.TriggerRing or h.RingOfPower or h.EscalatingShot or h.WindUp or h.MagShot or h.Brawler or h.SharpShot then return end
    if k~='DamageShot' and (h.EfficientShot or h.AmmoRing or h.AllYouCanEat or h.TurboRing or h.AdrenalineAmulet or h.HighCaliber or p.gun.infinite) then return end
    if x.model<.005 or x.model>10 then return end
    return ('Est. shot DPS +%.0f%%'):format(100*x.model)
end
function M.inspect(owned,offer,ctx)
    local x=rank.inspect(owned,offer.id,offer.level,ctx)
    if not x then return {eligible=false} end
    local warningText,conflict=warning(x.profile,x.row.key,x.tags)
    if x.score and x.score<0 and not warningText then warningText=x.reason;conflict=true end
    local eligible=x.row.offer and x.score>=0 and not conflict
    local why=reason(x.profile,x.row.key,x.reason)
    if x.row.limited and (owned[offer.id] or 0)>=3 and not warningText then warningText='Stack limit not verified' end
    return {eligible=eligible,conflict=conflict,warning=warningText,why=why,score=x.score,
        estimate=eligible and estimate(x) or nil,category=x.row.family}
end
return M
end
