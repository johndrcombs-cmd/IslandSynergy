-- Developer export: only currently loaded data assets, never inventory saves.
local M={}
local kinds={'WeaponMod','MeleeMod','AbilityMod','Perk','Relic','Weapon','Ability','Melee','Consumable'}
local fields={FloatProperty=true,IntProperty=true,BoolProperty=true,ByteProperty=true,EnumProperty=true,DoubleProperty=true}
local function cell(s) return (tostring(s or ''):gsub('[\t\n\r]',' ')) end
local function properties(g,cls)
    local out={}
    for _=1,10 do
        if not g.valid(cls) then break end
        cls:ForEachProperty(function(p)
            local kind=p:GetClass():GetFName():ToString()
            if fields[kind] then out[p:GetFName():ToString()]=true end
        end)
        cls=cls:GetSuperStruct()
    end
    return out
end
function M.rows(g)
    local ids,keys={},{}
    for _,family in ipairs(kinds) do
        for _,a in ipairs(FindAllOf('Crab'..family..'DA') or {}) do
            local id=g.id(a)
            if id and id:match('^DA_'..family..'_') and not ids[id] then
                local stats={}
                local c=a:GetClass();local k=g.id(c) or family
                if not keys[k] then
                    local ok,props=pcall(properties,g,c)
                    keys[k]=ok and props or {}
                end
                for prop in pairs(keys[k]) do
                    local v=g.get(a,prop)
                    if type(v)=='boolean' or type(v)=='number' then stats[#stats+1]=prop..'='..tostring(v) end
                end
                table.sort(stats)
                ids[id]=table.concat({id,cell(g.text(g.get(a,'Name'))),cell(g.text(g.get(a,'Rarity'))),
                    cell(g.text(g.get(a,'Description'))),cell(table.concat(stats,';'))},'\t')
            end
        end
    end
    local result={}
    for _,row in pairs(ids) do result[#result+1]=row end
    table.sort(result);table.insert(result,1,'id\tname\trarity_code\tdescription\tscalars');return result
end
function M.export(g)
    local dir=assert(os.getenv('LOCALAPPDATA'),'LOCALAPPDATA missing')..'/CrabChampions/Saved/Logs/'
    local rows=M.rows(g)
    assert(#rows>1,'no loaded assets yet')
    local f=assert(io.open(dir..'IslandSynergy-items.tsv','wb'))
    local wrote,err=f:write(table.concat(rows,'\n'),'\n');local closed,err2=f:close()
    assert(wrote,err);assert(closed,err2);return #rows-1
end
return M
