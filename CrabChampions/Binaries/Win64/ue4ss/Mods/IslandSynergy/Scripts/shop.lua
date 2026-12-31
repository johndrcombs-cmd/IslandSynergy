-- One focused shop offer, never a pile of nearby drops. Read UI only:
-- the current displayed price may already include a discount or reroll.
return function(game)
local M={}
local function visible(o) return game.valid(o) and o:IsVisible() end
local function priceOf(s)
    s=s:match('^%s*(.-)%s*$')
    if not (s:match('^%d+$') or s:match('^%d%d?%d?,%d%d%d$') or s:match('^%d%d?%d?,%d%d%d,%d%d%d$')) then return end
    local v=tonumber((s:gsub(',','')))
    if v and v>0 and v<1000000000 then return v end
end
local function pedestal(actor)
    local ok,owner=pcall(function() return actor:GetOwner() end)
    if ok and game.valid(owner) and owner:IsA('/Script/CrabChampions.CrabShopPedestal') then return 'owner' end
    -- Some actors have no owner. Require a visible crystal price AND a local
    -- pedestal at the pickup, never distance alone. No chest membership inference.
    local objects=FindAllOf('CrabShopPedestal') or {}
    if #objects==0 then return end
    local valid,pos=pcall(function() return actor:K2_GetActorLocation() end)
    if not valid or not pos then return end
    for _,shop in ipairs(objects) do
        if game.valid(shop) then
            local v=shop:K2_GetActorLocation()
            if v and math.abs(pos.Z-v.Z)<=240 and (pos.X-v.X)^2+(pos.Y-v.Y)^2<=125^2 then return 'stand' end
        end
    end
end
function M.quote(actor,ps)
    if not game.valid(actor) or actor.bIsPickupDeactivated then return nil,'inactive' end
    local ui=game.get(actor,'InteractUI')
    if not game.valid(ui) then return nil,'no card' end
    if not visible(game.get(ui,'CostHorizontalBox')) then return nil,'no visible price' end
    if not visible(game.get(ui,'CrystalIconImage')) then return nil,'not crystals' end
    for _,field in ipairs({'KeyIconImage','HealthIconImage','MaxHealthIconImage'}) do
        if visible(game.get(ui,field)) then return nil,'mixed currency' end
    end
    local text=game.get(ui,'CostText')
    if not visible(text) then return nil,'hidden price' end
    local cost=priceOf(game.text(text:GetText()))
    if not cost then return nil,'ambiguous price' end
    local source=pedestal(actor)
    if not source then return nil,'no linked pedestal' end
    local wallet=game.get(ps,'Crystals')
    if type(wallet)~='number' or wallet<0 or wallet~=wallet then wallet=nil end
    return {cost=cost,wallet=wallet,source=source,affordable=wallet~=nil and cost<=wallet}
end
function M.evaluate(info,q)
    if not q or not q.wallet then return false,'Balance unknown' end
    if not q.affordable then return false,'Not enough crystals' end
    if not info.eligible or not info.score then return false,'No clear fit' end
    -- An optional purchase competes with saving. Demand a stronger fit when
    -- it would consume most of the current wallet. These are policy weights.
    local needed=30+math.floor(9*q.cost/q.wallet+.5)
    if info.score<needed then return false,'Save crystals' end
    return true,'Shop fit'
end
return M
end
