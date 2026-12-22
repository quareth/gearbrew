-- S3, U1–U6, R2, I1–I8, V01, V05, V13–V19, V29–V32, V37.
local G=...
local S=G.Situations
assert(loadfile("Gearbrew_Catalog/Data.lua"))()
local c=GearbrewCatalog
local function gear(id) return assert(c.items[c.byId[id]]) end
local s={class="PALADIN",faction="Alliance",level=60,compatible=true,stats={attackPower=400},
    proficiencies={Plate=true,Mail=true,["Two-Handed Axes"]=true,Maces=true,Swords=true},
    equipped={},owned={}}
local p=G.blank()
local function close(a,b) assert(math.abs(a-b)<1e-8,tostring(a).." vs "..tostring(b)) end

-- Compare the index to a full filter sweep, including tiny page budgets,
-- and independently verify that no conditional-only bonus became a baseline.
local function browse(query,try)
    local plan=G.blank()
    plan.query,plan.tryOn=query,try
    local found,cursor,loops={},nil,0
    repeat
        local rows,after,pending=G.page(s,plan,c,cursor,3,5)
        if not pending then
            for _,r in ipairs(rows) do
                assert(not found[r.item.id])
                found[r.item.id]=true
            end
        end
        cursor,loops=after,loops+1
        assert(loops<100)
    until not cursor
    return found
end
for name in pairs(c.index.situation) do
    assert(S.keys[name],name)
    local q={situation=name}
    local found=browse(q)
    for _,item in pairs(c.items) do
        local match=item.situations and item.situations[name] and G.eligible(s,item)~=false and G.source(item,q,c,s)
        assert((not not found[item.id])==(not not match),name.." "..item.key)
    end
end
local beasts=browse({situation="Beasts"})
assert(beasts[11907] and beasts[287043] and beasts[274609] and not beasts[13209])
assert(browse({situation="Forest / grassland"})[287043])
local ring=browse({situation="Beasts",slot=12,sort="level",terms=G.nameTerms("predac")},true)
assert(ring[287043] and not ring[11907])
assert(not browse({situation="Beasts",slot=12,terms=G.nameTerms("other")},true)[287043])
assert(not browse({situation="Beasts",stat="attackPower"})[287043])
assert(browse({situation="Undead",sources={Quest=true}})[13209])
assert(gear(11920).situations.Undead.note:find("49 to 98"))
assert(gear(19991).situations.Beasts.note:find("root"))
assert(gear(278217).situations.Undead.note and not gear(278217).situations.Undead.ap)
assert(gear(278217).situations.Elementals.ap==30)
assert(gear(273817).situations.Undead.ap==12 and gear(18537).situations.Mechanical.ap==30)
assert(gear(13209).situations.Undead.ap==78 and not gear(13209).stats.attackPower)
assert(not G.evaluate(s,p,c,{[13]=gear(13209).key,[14]=gear(19812).key}))

local st={s=s}
local function compare(metric,area,before,after)
    local rows={}
    for _,row in ipairs(S.compare(st,metric,area,before,after)) do rows[row.target]=row end
    return rows
end
s.equipped={[16]=gear(11907),[15]=gear(6314)}
st.result=assert(G.evaluate(s,p,c,{[11]=gear(287043).key,[13]=gear(13209).key,[18]=gear(249397).key}))
local raw=compare("Main-hand hit")
close(raw.Beasts.before,45*3.3/14)
close(raw.Beasts.delta,18*3.3/14)
close(raw.Undead.before,0)
close(raw.Undead.after,(100+78*3.3/14)*1.01-100)
assert(raw.Demons.after==0 and raw.Other.after==0)
assert(compare("Attack power").Beasts.after==63 and compare("Damage %").Undead.after==1)
do
    local key="Forest / grassland"
    local rows,worn,tried=S.compare(st,"Attack power",key)
    assert(not worn[key] and tried[key].label=="+2% move")
    assert(rows[1].after==63 and tried[key].lines[1]=="Ring 1 • +2% movement")
    local empty={s={equipped={}},result={equipment={[13]=gear(19120),[11]=gear(287043)}}}
    local targets,base,areas=S.compare(empty,"Attack power",key)
    assert(targets[1].after==46 and targets[2].after==28)
    assert(areas[key].label=="2 effects" and #areas[key].lines==2 and not base[key])
    empty.result=nil
    local _,original,unknown=S.compare(empty,"Attack power",key)
    assert(original and not unknown)
end
assert(not st.result.delta.attackPower or st.result.delta.attackPower==0)
assert(compare("Ranged hit").Beasts.after==nil)
local swing=compare("Raw swing estimate",nil,400,390)
close(swing.Beasts.before,140.5+445*3.3/14)
close(swing.Beasts.delta,8*3.3/14)
close(swing.Other.delta,-10*3.3/14)
close(swing.Undead.after,(140.5+468*3.3/14)*1.01)
assert(not compare("Raw swing estimate",nil,400,nil).Beasts.after)
st.result={equipment={[16]=gear(11920),[18]=gear(11628),[13]=gear(19120),[14]=gear(19812)}}
close(compare("Raw swing estimate",nil,400,400).Other.after,81.5+400*2.2/14)
assert(compare("Main-hand hit").Undead.after==0) -- life drain only
assert(compare("Spell damage").Undead.after==46)
local forest=compare("Ranged hit","Forest / grassland")
close(forest.Beasts.after,40*gear(11628).interval/14)
close(forest.Other.after,28*gear(11628).interval/14)
assert(compare("Attack power").Other.after==0)
st.result.equipment[16]=gear(278222)
assert(compare("Main-hand hit").Beasts.after and compare("Attack power").Beasts.after==36)
assert(not browse({situation="Winged"})[278461]) -- a Paladin cannot use this dagger
s.class,s.proficiencies.Daggers="ROGUE",true
assert(browse({situation="Winged"})[278461] and browse({situation="Dragonkin"})[278461])
s.class,s.proficiencies.Daggers="PALADIN",nil
assert(gear(278461).situations.Winged.note==gear(278461).situations.Dragonkin.note)
assert(gear(278611).situations.Snow.note=="Item crit doubles from 1% to 2%")
assert(gear(18469).situations.Caverns.spirit==16 and gear(18470).situations["Forest / grassland"].spirit==16)
assert(compare("Spell damage").Beasts.after==0 and compare("Main-hand hit").Undead.after==0)
-- The raid bonuses apply only against the named creature type.
st.result={equipment={[6]=gear(278659),[13]=gear(291869),[16]=gear(278668)}}
local spell=compare("Spell damage")
assert(spell.Beasts.after==28+53+19 and spell.Giants.after==0 and spell.Other.after==0)
st.result={equipment={[16]=gear(278614)}}
local power=compare("Attack power")
assert(power.Giants.after==42 and power.Beasts.after==0 and power.Other.after==0)
st.result=nil
assert(compare("Attack power").Undead.after==nil)
s.compatible=false
assert(not compare("Attack power").Beasts.before)
s.compatible=true
st.result={equipment={[5]=gear(10328),[6]=gear(10329)}}
assert(compare("Attack power").Undead.after==0)
st.result.equipment[9]=gear(10333)
assert(compare("Attack power").Undead.after==30)
st.result.equipment[8]=gear(10332)
assert(compare("Attack power").Undead.after==30)
st.result.equipment[9]=nil
st.result.equipment[8]=nil
assert(compare("Attack power").Undead.after==0)
st.result={equipment={[2]=gear(18205),[15]=gear(18204)}}
assert(compare("Attack power").Humanoids.after==27+15+30)
st.result.equipment[1]={unidentified=true}
assert(not compare("Attack power").Beasts.after)

-- Locked paired slots, an unrelated preview, class gates, and existing
-- unique pieces all pass through the normal outfit evaluator.
s.equipped={}
p.preview[11]=gear(287043).key
p.locks[11],p.lockKeys[11]=true,p.preview[11]
p.preview[1]=gear(12587).key
local kit=assert(S.prepare(s,p,c,S.presets[1]))
assert(kit.preview[11]==p.preview[11] and not kit.preview[12] and kit.preview[1]==p.preview[1])
assert(kit.preview[15] and not p.preview[15])
p.preview[11]=nil
p.lockKeys[11]="empty"
kit=assert(S.prepare(s,p,c,S.presets[1]))
assert(not kit.preview[11] and kit.preview[12]==gear(287043).key)
p.preview[13]=gear(19812).key
p.locks[13],p.lockKeys[13]=true,p.preview[13]
kit=assert(S.prepare(s,p,c,S.presets[2]))
assert(kit.preview[13]==p.preview[13] and not kit.preview[14] and kit.preview[18]==gear(249397).key)
for class in pairs(G.roles) do
    s.class=class
    for _,preset in ipairs(S.presets) do
        local plan,n=S.prepare(s,G.blank(),c,preset)
        assert(plan and n>0,class.." "..preset.name.." "..tostring(n))
        local result=assert(G.evaluate(s,plan,c,{}))
        for _,item in pairs(result.equipment) do
            assert(item.situations[preset.key] and G.eligible(s,item))
        end
        plan.query.situation=preset.key
        local code=assert(G.exportBuild(s,plan,c,result,preset.name))
        local restored=assert(G.importBuild(s,G.blank(),c,code))
        assert(restored.query.situation==preset.key)
    end
end
local invalid=G.blank()
invalid.query.situation="invented"
assert(not G.readPlan(invalid,"MAGE"))
