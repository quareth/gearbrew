-- Conditional facts are an independent view of an assembled outfit. They
-- never contribute to unconditional goals, scores or the live stat baseline.
local _,G = ...
local S = {}
G.Situations = S

S.targets = {"Beasts","Undead","Demons","Dragonkin","Elementals","Giants","Humanoids","Mechanical"}
S.areas = {"Forest / grassland","Mountains","Snow","Desert","Swamp","Wasteland","Haunted",
    "Caverns","Volcanic","Cities / strongholds","Day","Night","Water","Spring","Summer","Autumn","Winter"}
S.metrics = {"Main-hand hit","Ranged hit","Raw swing estimate","Attack power","Spell damage","Damage %"}
S.families = {"Naga","Satyrs","Aquatic","Earth elementals","Fire elementals","Mountain giants","Swine",
    "Plants","Trolls","Orcs","Ogres","Wolves","Worgen","Murlocs","Furbolgs","Dwarves","Dinosaurs","Serpentine","Elves","Winged"}
S.keys={}
for _,group in ipairs({S.targets,S.areas,S.families}) do
    for _,key in ipairs(group) do S.keys[key]=true end
end
local other = "Other"
local labels = {ap=" AP",spell=" spell damage",healing=" healing",mp5=" MP5",
    strength=" Strength",spirit=" Spirit",resist=" resist (5 schools)",blockRating=" block rating",critRating=" crit rating",spellPenetration=" spell penetration",pct="% damage"}
local fields = {"ap","spell","pct","healing","mp5","blockRating","critRating","spellPenetration","strength","spirit","resist"}

function S.describe(row,compact,individual)
    local parts={}
    if row.unknownAP then parts[#parts+1]="AP ?" end
    if row.unknownSpell then parts[#parts+1]="Spell ?" end
    for _,field in ipairs(fields) do
        if row[field] then
            local suffix=labels[field]
            if compact and field=="spell" then suffix=" spell" end
            if compact and field=="pct" then suffix="%" end
            parts[#parts+1]="+"..row[field]..suffix
        end
    end
    if row.setAP and not individual then parts[#parts+1]=row.need.." pieces • +"..row.setAP.." AP" end
    if row.note and not (row.setAP and individual) then
        local text=row.note
        if compact then text=text:gsub(" movement$"," move"):gsub(" mount speed$"," mount") end
        parts[#parts+1]=text
    end
    if compact and (#parts~=1 or #parts[1]>11) then return "Details" end
    return table.concat(parts," • ")
end

-- Keep area-specific effects distinct from the passive damage calculation.
-- Long conditions and mixed bonuses have their full text on hover.
local function areaLabel(row)
    if row.spell and row.healing then
        if row.spell==row.healing then return "+"..row.spell.." SP/heal" end
        return "Spell + heal"
    end
    if row.critRating then return "+"..row.critRating.." crit" end
    if row.blockRating then return "+"..row.blockRating.." block" end
    local label=S.describe(row,true)
    return label=="Details" and "Effect" or label
end
local areas={}
for _,key in ipairs(S.areas) do areas[key]=true end

-- One pass over at most 19 slots per outfit serves both tables.
local function summarize(gear)
    if not gear then return end
    local totals,sets={},{}
    for slot=1,19 do
        local item=gear[slot]
        if item and item.unidentified then return end
        if item and item.situations and not item.variant then
            for key,row in pairs(item.situations) do
                local t=totals[key] or {ap=0,spell=0,pct=0,lines={}}
                totals[key]=t
                t.ap=t.ap+(row.ap or 0)
                t.spell=t.spell+(row.spell or 0)
                t.pct=t.pct+(row.pct or 0)
                t.unknownAP=t.unknownAP or row.unknownAP
                t.unknownSpell=t.unknownSpell or row.unknownSpell
                if row.group then
                    local pieces=sets[row.group] or {n=0}
                    sets[row.group]=pieces
                    if not pieces[item.id] then
                        pieces[item.id]=true
                        pieces.n=pieces.n+1
                        if pieces.n==row.need then
                            t.ap=t.ap+row.setAP
                            t.lines[#t.lines+1]=row.need.." pieces • +"..row.setAP.." AP"
                        end
                    end
                end
                local detail=S.describe(row,false,true)
                if detail~="" then t.lines[#t.lines+1]=G.slots[slot].." • "..detail end
                if areas[key] then
                    t.label=#t.lines>1 and #t.lines.." effects" or areaLabel(row)
                end
            end
        end
    end
    return totals
end

local zero={ap=0,spell=0,pct=0}
local function value(gear,totals,key,area,metric,power)
    if not totals then return end
    local target,zone=totals[key] or zero,totals[area] or zero
    local pct=target.pct+zone.pct
    if metric=="Damage %" then return pct end
    if metric=="Spell damage" then
        if target.unknownSpell or zone.unknownSpell then return end
        return target.spell+zone.spell
    end
    if target.unknownAP or zone.unknownAP then return end
    local ap=target.ap+zone.ap
    if metric=="Attack power" then return ap end
    local weapon=gear[metric=="Ranged hit" and 18 or 16]
    local speed=weapon and not weapon.variant and not weapon.unidentified and weapon.interval
    if metric=="Raw swing estimate" then
        if not speed or not weapon.weaponMean or not power then return end
        return (weapon.weaponMean+(power+ap)*speed/14)*(1+pct/100),speed
    end
    if ap~=0 and not speed then return end
    -- Start with the same hypothetical raw hit for each outfit. Percent
    -- modifies the hit including its extra AP. Ordinary gear stats cancel
    -- against the same outfit outside the selected conditions.
    local bonus=ap*(speed or 0)/14
    return bonus+(100+bonus)*pct/100, speed
end

function S.compare(st,metric,area,oldPower,newPower)
    local equipped=st.s.equipped
    local preview=st.result and st.result.equipment
    local before,after
    if st.s.compatible~=false and not st.s.incompleteGear and (not st.c or st.c.index.situation) then
        before,after=summarize(equipped),summarize(preview)
    end
    local rows={}
    for i=1,#S.targets+1 do
        local target=S.targets[i] or other
        local a,from=value(equipped,before,target,area,metric,oldPower)
        local b,to=value(preview,after,target,area,metric,newPower)
        rows[i]={target=target,before=a,after=b,delta=a and b and b-a,from=from,to=to,
            worn=before and before[target],tried=after and after[target],
            wornArea=before and before[area],triedArea=after and after[area]}
    end
    return rows,before,after
end

-- Small overlays keep the player's weapons, existing preview and locks.
-- Each group offers alternatives for one slot, in order of preference.
S.presets = {
    {name="Beastslayer",key="Beasts",groups={{287043},{6314},{7756},{278410},{11628,11629}}},
    {name="Undead Slayer",key="Undead",groups={{13209},{7731},{13957},{14537,287000},{279888},
        {249397,278260},{10328},{10329},{10333}}},
    {name="Undead • spell damage",key="Undead",metric="Spell damage",groups={{19812},{6695},{18346},{278254,13954},{249397}}},
    {name="Forest scout",key="Forest / grassland",area=true,groups={{19120,270275},{287043},{279891},{278211}}},
}

function S.prepare(s,p,c,preset)
    local plan=G.copy(p)
    local result,why=G.evaluate(s,plan,c,{})
    if not result or s.compatible==false then return nil,why or "Check the client build." end
    local count,first=0,nil
    local function add(id)
        local key=c.byId and c.byId[id]
        local item=key and c.items[key]
        if not (item and item.situations and item.situations[preset.key] and G.eligible(s,item)) then return end
        local slots=G.positions(s,item)
        for _,slot in ipairs(slots) do
            if result.equipment[slot] and result.equipment[slot].id==id then return true end
        end
        for _,slot in ipairs(slots) do
            if not plan.locks[slot] then
                local trial=G.evaluate(s,plan,c,{[slot]=key})
                if trial then
                    result=trial
                    plan.preview[slot]=key
                    first=first or slot
                    count=count+1
                    return true
                end
            end
        end
    end
    for _,choices in ipairs(preset.groups) do
        for _,id in ipairs(choices) do if add(id) then break end end
    end
    if count==0 then return nil,"No changes. Check locks, requirements or items already in the preview." end
    return plan,count,first
end
