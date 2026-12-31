-- Long-run policy is opt-in at the scoring API. The runtime supplies context;
-- passing nil intentionally preserves Classic's weights and decision threshold.
local M={}
local function set(list)
    local t={};for k in list:gmatch('%S+') do t[k]=true end;return t
end
local earn=set('Paycheck BonusCrystals MoneyShot GoldCoating RingOfDividends CrystalCombo CrystalClaws')
local growth=set('RingOfVigor Fortitude LiquidCore')
local healing=set('HealthShot Scavenger GrimReaper Regenerator Endurance LiquidCore Vampire RingOfHealing')
local luck=set('Driller BountyHunter StreamerLoot DoubleVision QualityShipments FaultyChests BigChests LuckyLock')
local scale=set('Checklist Assassin Gemstone Collector')
local function clamp(n) return math.max(0,math.min(1,n)) end
-- Discount conditional sources until the build can actually trigger them.
local function reliability(p,k)
    local h=p.have
    if k=='GoldCoating' then return (h.HealthShot or h.GrimReaper or h.Regenerator or h.LiquidCore or h.Scavenger) and 1 or .25 end
    if k=='CrystalCombo' then return p.tags.armor and .9 or .4 end
    if k=='CrystalClaws' or k=='Vampire' then return (p.family.MeleeMod or 0)>=2 and .9 or .25 end
    if k=='MoneyShot' and (not p.gun or p.gun.rate<4) then return .6 end
    return 1
end
function M.plan(p,ctx)
    local income,hp,sustain,loot=0,0,0,0
    for k,n in pairs(p.have) do
        if earn[k] then income=income+math.min(2,n)*reliability(p,k) end
        if growth[k] or k=='Mango' or k=='Banana' then hp=hp+math.min(2,n) end
        if healing[k] then sustain=sustain+math.min(2,n)*reliability(p,k) end
        if luck[k] then loot=loot+math.min(2,n) end
    end
    local opening=clamp((16-p.diversity)/12)
    if ctx.island and ctx.island>0 then opening=math.min(opening,clamp((25-ctx.island)/20)) end
    local urgent=ctx.hp and clamp((.7-ctx.hp)/.45) or 0
    return {hpKnown=ctx.hp~=nil,income=income,health=hp,sustain=sustain,loot=loot,opening=opening,urgent=urgent,
        econ=opening/(1+income*1.7),life=opening/(1+hp*1.4),heal=opening/(1+sustain*1.4),
        luck=opening/(1+loot*1.2),late=1-opening}
end
function M.bonus(p,k,flags)
    local b=p.plan;local h=p.have;local bonus,why=0,nil
    local function offer(v,w) if v>bonus then bonus,why=v,w end end
    if earn[k] then
        offer(22*b.econ*reliability(p,k)+(k=='RingOfDividends' and 4*b.opening or 0),'Build income early')
        if h.MoneyIsPower then offer(8,'Crystals also add damage') end
    end
    if growth[k] then offer(19*b.life,'Grow max health early')
    elseif flags.health then offer(13*b.life,'Build a health buffer') end
    if healing[k] then offer((16*b.heal+24*b.urgent)*reliability(p,k),'Add recovery') end
    if flags.armor or flags.defense then offer(8*b.heal+15*b.urgent,b.urgent>0 and 'Protect low health' or 'Early defense') end
    if luck[k] then offer(14*b.luck,'More future loot') end
    if k=='Driller' and h.LiquidCore or k=='LiquidCore' and h.Driller then offer(12,'Rock and healing synergy') end
    if k=='CrystalFertilizer' and (h.Driller or h.LiquidCore) or (k=='Driller' or k=='LiquidCore') and h.CrystalFertilizer then
        offer(16,'More rocks to trigger perks')
    end
    if scale[k] then offer(7+6*b.late,'Stack global damage') end
    if k=='DamageAura' and h.Magnify or k=='Magnify' and h.DamageAura then offer(18,'Wider damage aura') end
    if k=='HealthIsPower' and b.health>=2 then offer(12,'Health into damage') end
    if k=='MoneyIsPower' and b.income>=2 then offer(12,'Income into damage') end
    if k=='HealthShot' and p.gun and p.gun.rate>=8 then bonus=bonus+3;why='Fast hits for healing' end
    if k=='CrystalCombo' and p.tags.armor then bonus=bonus+4;why='Combo economy with armor' end
    return bonus,why
end
return M
