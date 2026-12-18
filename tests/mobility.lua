-- V21, V31, V34, V39. Reviewed routes with synthetic class/gear state.
local G = ...
assert(loadfile("Gearbrew_Catalog/Data.lua"))()
local c = GearbrewCatalog
local s = {class="PALADIN",faction="Alliance",level=60,stats={speed=100},equipped={},owned={},
    proficiencies={Plate=true,Mail=true}}
local p=G.blank("Retribution")
p.query.stat="speed"
local function slots()
    local found,cursor={},nil
    repeat
        local rows,after,pending=G.page(s,p,c,cursor,2,3)
        if not pending then
            for _,row in ipairs(rows) do
                assert(not found[row.item.id])
                found[row.item.id]=row
            end
        end
        cursor=after
    until not cursor
    return found
end
local paladin=slots()
for id=20048,20054 do
    assert(paladin[id].reason and not paladin[id].result)
    assert(paladin[id].source:find("Arathi Basin"))
end
assert(not paladin[20159] and paladin[2820].result.delta.speed==0)
s.class="MAGE"
local mage=slots()
assert(mage[20054] and not mage[20048] and not mage[20052])
s.faction="Horde"
local horde=slots()
assert(horde[20159] and not horde[20054] and not horde[20181])
p.goals.speed={mode="min",value=108}
s.equipped[8]={key="shoes",slot=8,stats={}}
s.owned.shoes=s.equipped[8]
local enchant=c.items["enchant:8737"]
assert(enchant.stats.speed==8 and G.source(enchant,p.query,c):find("1328948"))
local proposed=G.evaluate(s,p,c,{[8]=enchant.key})
assert(proposed.unknown.speed and not proposed.full and not proposed.totals.speed)
local before,after,change,estimated=G.displayStat(s,proposed,"speed")
assert(before==100 and after==108 and change==8 and estimated)
p.query={effect="sprint"}
assert(slots()[2820].result.gaps.speed==8)
p.query={stat="crit"}
assert(not slots()[9413]) -- Mages cannot learn two-handed maces.
s.class="PALADIN"
s.proficiencies["Two-Handed Maces"]=true
s.proficiencies["Two-Handed Swords"]=true
local crit=slots()
assert(crit[9413].source:find("Archaedas"))
assert(crit[11926].source:find("Blackrock Depths"))
-- Windrunner's initial permanent search excludes temporary and mounted speed.
local _,presets=G.choices("PALADIN","Retribution")
for _,b in ipairs(presets) do if b.name=="Windrunner" then p=b.plan end end
assert(p.query.effect=="permanentSpeed")
local wind=slots()
assert(not wind[2820] and not wind[282631] and wind[13505] and wind[20159])
assert(wind[13505].item.stats.speed==8 and wind[13505].result.unknown.speed)
assert(wind[13391] and wind[289560])
-- V34/V35/V39. A real speed source with unknown stacking still gives
-- the player an inspectable swap, without certifying a numerical gain.
s.unknown={speed=true}
s.stats.hit=8
s.equipped[8].stats.hit=1
s.equipped[16]={key="worn",slot=16,stats={hit=1}}
s.owned={worn=s.equipped[16],shoes=s.equipped[8]}
s.owned.ring={key="ring",slot=11,owned="bags",stats={hit=1}}
p.goals={speed={mode="min",value=110},hit={mode="min",value=8}}
p.primary="speed"
p.locks={[12]=true}
local options,why=G.suggest(s,p,c)
local pair=false
for _,entry in ipairs(options) do
    assert(not entry.result.full and not entry.result.totals.speed)
    if entry.changes[16]=="item:13505" and entry.changes[11]=="ring" then
        assert(entry.result.totals.hit==8)
        pair=true
    end
end
assert(pair and why:find("No verified full match"))
p.locks[11]=true
for _,entry in ipairs(G.suggest(s,p,c)) do assert(not entry.changes[11]) end

-- R1/R2/R4/R7, V32–V34/V39. Read the current ground rate independently
-- from the permanent comparison. The preview is relative to that reading.
local runner={class="PALADIN",level=60,build="71427",compatible=true,stats={hit=8},
    movement={observed=105,onFoot=true},unknown={speed=true},owned={},equipped={},
    proficiencies={["Two-Handed Swords"]=true}}
local cap=G.blank("Retribution")
cap.goals.speed={value=115,mode="min"}
local function display(changes,expected,delta)
    local result=assert(G.evaluate(runner,cap,c,changes))
    local current,proposed,change,estimated=G.displayStat(runner,result,"speed")
    assert(current==runner.movement.observed and proposed==expected and change==delta,
        tostring(current).." -> "..tostring(proposed).." delta "..tostring(change))
    if delta and delta~=0 then assert(estimated) end
    assert(result.unknown.speed and not result.full and not result.gaps.speed
        and not result.totals.speed and not result.delta.speed)
    return result
end
local shoe={key="shoe",slot=8,stats={}}
runner.owned.shoe,runner.equipped[8]=shoe,shoe
display({},105,0)
display({[8]="enchant:911"},109,4)
display({[8]="enchant:8737"},113,8)
display({[8]="enchant:911",[16]="item:13505"},113,8)
display({[8]="item:13391"},105,0)
display({[8]="item:13391",[11]="item:13392"},113,8)
display({[11]="item:13392",[12]="item:13392"},nil,nil)
display({[8]="item:282631",[10]="item:287010",[13]="item:280074"},105,0)
runner.movement.observed=93.75
display({[8]="enchant:8737"},101.75,8)
shoe.enchant="enchant:911"
display({[8]="enchant:8737"},97.75,4)
display({[8]="item:13391"},89.75,-4)
display({[16]="item:13505"},97.75,4)
shoe.enchant="enchant:8737"
display({[8]="item:13391",[11]="item:13392"},93.75,0)
display({[8]="enchant:911"},89.75,-4)
runner.equipped[16]=c.items["item:13505"]
display({[8]="enchant:911"},93.75,0)
runner.equipped[16],shoe.enchant=nil,nil
runner.movement.observed=200
runner.movement.offFoot=true
display({[8]="enchant:8737"},nil,nil)
runner.movement.offFoot=nil
runner.movement.observed=0
display({[8]="enchant:8737"},nil,nil)
runner.movement.observed=nil
display({[8]="enchant:8737"},nil,nil)
runner.movement.observed=105
runner.compatible=false
assert(not G.displayStat(runner,G.evaluate(runner,cap,c,{}),"speed"))

-- V34, V39. An unchanged piece with a listed bonus and no verified
-- stacking group still competes with a weaker new bonus in the estimate.
do
    local boots={slot=8,key="boots",stats={},listedSpeed=8,owned="equipped"}
    local weak={slot=6,key="weak",stats={speed=4},speedMeaning="permanentOnFoot",unknown={speed=true}}
    local snapshot={level=60,class="PALADIN",stats={},movement={observed=108},
        unknown={speed=true},equipped={[8]=boots},owned={boots=boots}}
    local plan=G.blank()
    plan.goals.speed={mode="min",value=109}
    local gear={items={weak=weak}}
    for _,batch in ipairs({false,G.batch(snapshot)}) do
        local result=assert(G.evaluate(snapshot,plan,gear,{[6]="weak"},batch,true))
        assert(result.groundDelta==0 and result.unknown.speed and not result.full)
        assert(not result.totals.speed and not result.gaps.speed)
    end
end
