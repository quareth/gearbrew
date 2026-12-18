-- D1–D8, I8, V08–V09, V19, V31, V34, V39, V40.
-- Synthetic characters exercise actual catalog choices in the release snapshot.
local G = ...
if not GearbrewCatalog then dofile("Gearbrew_Catalog/Data.lua") end
local c = GearbrewCatalog
local function contains(keys, key)
    for _, k in ipairs(keys or {}) do if k == key then return true end end
end
local function character(class)
    return {level=60, class=class, faction="Alliance", race="Human",
        proficiencies={Swords=true, ["Two-Handed Swords"]=true, Daggers=true},
        dualWield=true, equipped={}, owned={}, stats={
            hit=5, spellHit=1, rangedHit=3, rangedCrit=8, crit=10, speed=100, attackPower=120, spellDamage=100, healing=90, defense=320
        }}
end

-- Check more than presence of a catalog file. Search postings must lead to
-- the right contributors for both active and inactive set thresholds.
local examples = {
    permanentSpeed="enchant:911", sprint="item:280074", mounted="item:282631", slowReduction="item:10776",
    absorb="enchant:8220", reflect="item:13391", lifeSteal="item:1168",
    reactive="item:1168", areaDamage="item:7717", manaRestore="item:11819",
    extraAttacks="item:17705", pet="item:19992", periodic="item:13408",
    poison="item:899", selfHeal="enchant:8721", conditionalCrit="enchant:8217",
}
for effect,key in pairs(examples) do
    assert(G.effects[effect] and contains(c.index.effect[effect],key), effect)
end
for id=13388,13392 do
    assert(contains(c.index.stat.speed,"item:"..id))
    assert(contains(c.index.effect.reflect,"item:"..id))
end

local s,p = character("PALADIN"),G.blank("Retribution")
local function check(changes)
    return assert(G.evaluate(s,p,c,changes))
end
p.goals.speed = {mode="min", value=108}
p.required.reflect = true
local r = check({[8]="item:13391"})
assert(r.gaps.speed==8 and r.missing.reflect and #r.gained==0)
r = check({[11]="item:13392",[12]="item:13392"})
assert(r.unresolved and #r.gained==0 and not r.full)
r = check({[8]="item:13391",[11]="item:13392"})
assert(#r.gained==1 and r.unknown.speed and r.missing.reflect and not r.full)
r = check({[8]="item:13391",[11]="item:13392",[5]="item:13388",[1]="item:13390"})
assert(#r.gained==3 and r.effects.reflect and not r.full and r.totals.speed==nil)
assert(r.totals.healing==90+9+13+18+15+23)
assert(r.totals.hit==5)
r = check({[8]="item:13391",[11]="item:13392",[5]="item:13388",[1]="item:13390",[7]="item:13389"})
assert(#r.gained==4 and r.totals.hit==6 and r.totals.spellHit==2)
assert(r.totals.rangedHit==4 and r.unknown.speed)

-- The triggered and mounted effects never contribute to run speed on foot.
p.required={mounted=true,sprint=true}
r=check({[8]="item:282631",[10]="item:287010",[13]="item:280074"})
assert(r.totals.speed==100 and r.gaps.speed==8 and r.effects.mounted and r.effects.sprint)
p.goals.speed=nil
p.required={lifeSteal=true,areaDamage=true,reactive=true}
r=check({[17]="item:1168"})
assert(r.full and r.effects.areaDamage and r.effects.lifeSteal and r.effects.reactive)
assert(G.eligible(character("MAGE"),c.items["item:1168"])==false)
assert(G.eligible(character("HUNTER"),c.items["item:19992"]))
assert(G.eligible(character("MAGE"),c.items["item:19992"])==false)
local mark=c.items["item:13965"]
local q={sources={Quest=true}}
assert(G.source(mark,q,c,s):find("5102"))
assert(G.source(mark,q,c,{faction="Horde"}):find("4974"))
r=check({[13]="item:13965"})
assert(r.totals.crit==11 and r.totals.rangedCrit==9 and r.effects.conditionalCrit)
assert(G.eligible(s,c.items["item:15062"])) -- Leatherworking is a source, not an equip requirement.
assert(G.source(c.items["item:15062"],{sources={Craft=true}},c):find("19097"))
assert(G.source(c.items["item:12939"],{sources={Dungeon=true}},c):find("Rend"))

-- Track gains and losses as whole thresholds while retaining basic item contributions.
s,p=character("ROGUE"),G.blank("Combat")
r=check({[16]="item:12940",[17]="item:12939"})
assert(#r.gained==1 and r.delta.attackPower==50 and r.delta.defense==7)
s.equipped=r.equipment
s.stats=r.totals
r=check({[16]="item:17705"})
assert(#r.lost==1 and r.delta.attackPower==-50)
s,p=character("PALADIN"),G.blank("Holy")
r=check({[3]="item:15067",[5]="item:15066"})
assert(#r.gained==1 and r.delta.healing==15+21+20)
r=check({[7]="item:15062",[10]="item:15063"})
assert(#r.gained==1 and r.delta.hit==2 and r.unknown.crit)
-- The same enchant effect ID appears on a wrist spell and a different neck spell.
assert(c.items["enchant:925"].slot==9 and c.items["enchant:925:2"].slot==2)
local wrist={key="wrist",slot=9,stats={}}
s.equipped[9],s.owned.wrist=wrist,wrist
r=check({[9]="enchant:925"})
assert(r.delta.defense==5 and not wrist.enchant)
assert(not G.evaluate(s,p,c,{[9]="enchant:925:2"}))
p.preview={[16]="item:17705"}
assert(not G.evaluate(s,p,c,{[16]="enchant:8212"})) -- Two-handed only.
p.preview={[16]="item:13505"}
r=check({[16]="enchant:8212"})
assert(r.delta.healing==100 and r.delta.spellDamage==34 and r.unknown.speed)
p.preview={[8]="item:13391"}
r=check({[8]="enchant:911"})
assert(c.items["enchant:911"].stats.speed==4 and r.unknown.speed)
for _,id in ipairs({20048,20049,20050,20051,20052,20053,20054,
                    20154,20159,20167,20181,20186,20199,20208}) do
    local boots=c.items["item:"..id]
    assert(boots.stats.speed==8 and boots.unknown.speed and boots.unresolved)
end

-- The same quest reward applies to head or legs. Keep separate slot choices.
s,p=character("PRIEST"),G.blank("Holy")
s.stats.health=1800
for _,slot in ipairs({1,7}) do
    local base={key="base"..slot, slot=slot, stats={}}
    s.equipped[slot],s.owned[base.key]=base,base
    local key=slot==1 and "enchant:1503" or "enchant:1503:7"
    assert(G.source(c.items[key],q,c,s):find("4481"))
    assert(contains(c.index.stat.health,key))
    assert(check({[slot]=key}).totals.health==1950)
end
assert(not G.evaluate(s,p,c,{[1]="enchant:1503:7"}))

s.stats.mana=2100
p.goals.mana={mode="min", value=2200}
p.query={stat="mana",sources={Quest=true}}
for slot,key in pairs({[1]="enchant:1483",[7]="enchant:1483:7"}) do
    assert(G.source(c.items[key],q,c,s):find("4463"))
    assert(contains(c.index.stat.mana,key) and G.matches(s,p,c,c.items[key]))
    r=check({[slot]=key})
    assert(r.unknown.mana and r.totals.mana==nil and not r.full)
end
