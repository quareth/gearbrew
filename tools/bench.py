"""Local Lua VM timings. These do not measure a Forever frame or client APIs."""
import math
from pathlib import Path
from statistics import median
from time import perf_counter_ns

from lupa.lua51 import LuaRuntime

ROOT = Path(__file__).resolve().parents[1]
lua = LuaRuntime(unpack_returned_tuples=True)
ns = lua.table()
collect = lua.eval("function() collectgarbage(); return collectgarbage('count') end")
sample = lua.eval("function() return collectgarbage('count') end")
initial = collect()
for module in (ROOT / 'Gearbrew/Gearbrew.toc').read_text().splitlines():
    if module.endswith(".lua") and module != "Bootstrap.lua":
        lua.execute((ROOT / 'Gearbrew' / module).read_text(), 'Gearbrew', ns)
core = collect()
lua.execute((ROOT / 'Gearbrew_Catalog/Data.lua').read_text())
loaded = collect()
print(f"Loaded Lua modules excluding Bootstrap {core-initial:.1f} KiB, catalog {loaded-core:.1f} KiB")
print("Lua 5.1 synthetic workloads • no native UI or client API costs")
cases = lua.execute("""
local G = ...
local c = GearbrewCatalog
local s = {level=60,class="PALADIN",spec="Retribution",equipped={},owned={},
           proficiencies={Swords=true,Maces=true,["Two-Handed Swords"]=true},
           stats={crit=10,stamina=200,hit=8,parry=6,strength=140}}
for slot=1,19 do
    local key="synthetic"..slot
    local item={slot=slot,key=key,stats={stamina=1},owned="equipped"}
    s.equipped[slot],s.owned[key]=item,item
end
local p=G.blank("Retribution")
p.query.stat="crit"
-- Identical crit posting and contributing records, with all unrelated
-- catalog entries removed. This checks the cost of the rest of the index.
local slim={items={},sets=c.sets,index={stat={crit=c.index.stat.crit}}}
for _,key in ipairs(c.index.stat.crit) do slim.items[key]=c.items[key] end
local slimRows,fullRows=G.page(s,p,slim),G.page(s,p,c)
assert(#slimRows==#fullRows)
for i,row in ipairs(slimRows) do assert(row.item==fullRows[i].item) end
local q=G.copy(p)
q.goals={stamina={mode="max"},crit={mode="min",value=10}}
q.primary="stamina"
q.query.allGoals=true
local large=G.copy(s)
for i=1,120 do
    local key="bag"..i
    large.owned[key]={slot=5,key=key,stats={crit=i%3,stamina=2},owned="bags"}
end
local mixed=G.copy(large)
for i=1,120 do mixed.owned["bag"..i].stats.stamina=i end
local fit=G.blank("Retribution")
fit.query={slot=10,sort="level"}
fit.tryOn=true
local visible=G.page(s,fit,c,nil,11)
assert(#visible==11)
local named=G.copy(fit)
named.query={slot=1,sort="level",terms=G.nameTerms("eye rend")}
local globalName=G.blank()
globalName.query.terms=G.nameTerms("eye rend")
local byGain=G.copy(fit)
byGain.query={slot=1,sort="gain",stat="crit"}
local function head(query)
    local rows,cursor,pending
    repeat
        rows,cursor,pending=G.page(s,query,c,cursor,11,128,cursor~=nil)
    until not pending
    return rows
end
local function tryGloves()
    fit.preview[10]="item:7348"
    local result=G.evaluate(s,fit,c,{},nil,true)
    local updated=G.recheckRows(s,fit,c,visible)
    fit.preview[10]=nil
    assert(result.totals.crit==11 and #updated==11)
end
local function outfit()
    local plan=assert(G.prepareOutfit(s,p,c,G.outfits.PALADIN[1]))
    local result=assert(G.evaluate(s,plan,c,{},nil,true))
    plan.tryOn=true
    plan.query={slot=1,sort="level"}
    assert(result.equipment[18].id==272436 and #G.page(s,plan,c,nil,11)>0)
end
local wide=G.copy(s)
local beast=G.blank()
beast.query.situation="Beasts"
local kit=assert(G.Situations.prepare(s,G.blank(),c,G.Situations.presets[1]))
local targets={s=s,c=c,result=assert(G.evaluate(s,kit,c,{}))}
wide.build="1.60.1.71427"
for _,key in ipairs(G.statKeys) do wide.stats[key]=wide.stats[key] or 0 end
local function settled(sheet)
    local rows, cursor, pending
    repeat
        rows,cursor,pending=G.page(sheet or s,q,c,cursor,12,128,cursor~=nil)
    until not pending
    assert(#rows>0)
end
return {
    {"Equipment, hands, first bounded pass", function() assert(#G.page(s,fit,c,nil,11)==11) end},
    {"Equipment, Hands, settled first page", function() assert(#head(fit)==11) end},
    {"Equipment, swap gloves and recheck visible rows", tryGloves},
    {"Equipment, search Head by name, all segments", function() assert(head(named)[1].item.id==12587) end},
    {"Discover, search all slots by name, all segments", function() assert(head(globalName)[1].item.id==12587) end},
    {"Equipment, Head by crit gain, all segments", function() assert(#head(byGain)==11) end},
    {"Holy preset, validate, compare and first Head pass", outfit},
    {"Beasts, first page", function() assert(#G.page(s,beast,c,nil,12,128)==12) end},
    {"Target bonuses, two outfits", function() assert(G.Situations.compare(targets,"Attack power")[1].after>0) end},
    {"Crit subset only", function() local rows=G.page(s,p,slim) assert(#rows>0) end},
    {"Crit page", function() local rows=G.page(s,p,c) assert(#rows>0) end},
    {"Full bags, first bounded pass", function() local rows=G.page(large,p,c) assert(#rows>0) end},
    {"Distinct bags, first bounded pass", function() local rows=G.page(mixed,p,c) assert(#rows>0) end},
    {"Two goals, settled first page, all segments", settled},
    {"Two goals, all sheet fields, all segments", function() settled(wide) end},
    {"Two goals, suggestions only", function() local results=G.suggest(s,q,c) assert(#results>0) end}
}
""", ns)
for i in range(1, len(cases)+1):
    label, work = cases[i][1], cases[i][2]
    times = []
    before = collect()
    peak = 0
    for _ in range(101):
        t = perf_counter_ns()
        work()
        times.append((perf_counter_ns()-t)/1e6)
        peak = max(peak, sample() - before)
    cold = times.pop(0)
    p95 = sorted(times)[math.ceil(.95*len(times))-1]
    print(f"{label}: first {cold:.3f} ms, 100 warm median {median(times):.3f} ms, "
          f"p95 {p95:.3f} ms, sampled peak +{peak:.1f} KiB, retained after GC {collect()-before:+.1f} KiB")
