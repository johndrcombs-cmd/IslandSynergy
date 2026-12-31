-- Game thread only. Callers must not retain object handles between ticks.
local M={}
function M.valid(o) return o and o:IsValid() end
function M.get(o,k)
    if not o then return end
    local ok,v=pcall(function() return o[k] end)
    if ok then return v end
end
function M.id(o) if M.valid(o) then return o:GetFName():ToString() end end
function M.text(v)
    if type(v)=='string' then return v end
    if type(v)=='number' or type(v)=='boolean' then return tostring(v) end
    if v then local ok,s=pcall(function() return v:ToString() end);if ok then return s end end
    return ''
end
local function keep(out,item,level)
    local id=M.id(item)
    if id and id:match('^DA_') then out[id]=math.max(out[id] or 0,level or 1) end
end
function M.inventory(ps,pawn)
    local out={}
    for _,f in ipairs({'WeaponDA','AbilityDA','MeleeDA'}) do
        local gear=M.get(ps,f)
        if not M.valid(gear) then gear=M.get(pawn,f) end
        keep(out,gear,1)
    end
    for _,family in ipairs({'WeaponMod','AbilityMod','MeleeMod','Perk','Relic'}) do
        local entries=M.get(ps,family..'s')
        if entries then
            for i=1,#entries do
                local e=entries[i]
                local info=M.get(e,'InventoryInfo')
                keep(out,M.get(e,family..'DA'),M.get(info,'Level') or 1)
            end
        end
    end
    return out
end
function M.offer(o)
    if not M.valid(o) or o.bIsPickupDeactivated then return end
    local info=o.PickupInfo
    local item=info and info.PickupDA
    local id=M.id(item)
    if not id or not id:match('^DA_') then return end
    local label=M.text(item.Name)
    return {id=id,level=M.get(info.InventoryInfo,'Level') or 1,label=label~='' and label or id,actor=o}
end
local function unwrap(x)
    if not x then return end
    local ok,y=pcall(function() return x:get() end)
    if ok then return y end
    return x
end
function M.chest(chests,focus)
    if not M.valid(focus) then return end
    local addr=focus:GetAddress()
    for _,c in ipairs(chests) do
        local members=M.valid(c) and M.get(c,'SpawnedPickups')
        if members and #members>=2 and #members<=32 then
            local choices,seen,matched={},{},false
            for i=1,#members do
                local actor=unwrap(members[i]);local offer=M.offer(actor)
                if not offer or seen[actor:GetAddress()] then break end
                seen[actor:GetAddress()]=true
                if actor:GetAddress()==addr then matched=true end
                choices[#choices+1]=offer
            end
            if matched and #choices==#members then return choices end
        end
    end
end
return M
