-- All arithmetic samples are synthetic. No claimed Forever item properties.
local G = ...
local c = {items={}, sets={}}
local function item(key, slot, stats, extra)
    local row = extra or {}
    row.key, row.slot, row.stats = key, slot, stats
    c.items[key] = row
    return row
end
local function character(stats, equipped)
    return {level=60,class="PALADIN",race="Human",faction="Alliance",
        equipped=equipped or {},stats=stats,owned={}}
end
local function plan(values)
    local p = {goals={}, locks={}, preview={}, required={},activity="Battlegrounds"}
    for key,v in pairs(values or {}) do p.goals[key] = {mode="min",value=v} end
    return p
end
local function check(s,p,changes)
    return assert(G.evaluate(s,p,c,changes))
end
local function rejected(s,p,changes,why)
    local r,reason = G.evaluate(s,p,c,changes)
    assert(not r and reason and reason:find(why),tostring(reason))
end

-- V02, V03: target tests depend on the actual baseline; undo doesn't mutate it.
local old = item("old",1,{hit=1, holyDamage=15})
item("helmet",1,{defense=12})
item("ring",11,{hit=1})
local s = character({defense=428,hit=8,holyDamage=245},{[1]=old})
local p = plan({defense=440, hit=8})
assert(check(s,p).gaps.defense == 12)
p.preview[1] = "helmet"
local r = check(s,p)
assert(r.gaps.hit == 1 and r.gaps.defense == 0 and not r.full)
r = check(s,p,{[11]="ring"})
assert(r.full and r.totals.holyDamage == 230 and r.delta.holyDamage == -15)
assert(r.totals.defense == 440 and r.totals.hit == 8)
assert(s.equipped[1] == old and not s.equipped[11] and p.preview[11] == nil)
p.preview = {}
assert(check(s,p).totals.defense == 428)
s.stats.defense = 442
assert(check(s,p).full and check(s,p).gaps.defense == 0)

-- V04, V10: additive attribution, real zero, and comparison before rounding.
s = character({hit=8,strength=200,mp5=0})
p = plan({hit=8,mp5=0})
item("A",1,{hit=2,strength=-5})
item("B",2,{hit=-2,strength=30})
r = check(s,p,{[1]="A",[2]="B"})
assert(r.totals.hit == 8 and r.totals.strength == 225 and r.full)
s.stats.hit = 7.999999
assert(not check(s,p).full and check(s,p).gaps.hit > 0)
s.stats.hit = 8.000001
assert(check(s,p).full)

-- V08: simultaneous set gains/losses; threshold must count just once.
c.sets.Storm = {{count=2,name="Storm Guard",stats={dodge=3}}}
c.sets.Frost = {{count=2,name="Frost Ward",stats={mp5=5},effects={absorb=true}}}
s = character({dodge=5,mp5=0},{
    [1]=item("storm1",1,{},{set="Storm"}),
    [2]=item("storm2",2,{},{set="Storm"}),
    [5]=item("frost5",5,{},{set="Frost"})})
item("frost1",1,{},{set="Frost"})
p = plan({mp5=5})
p.required.absorb = true
assert(check(s,p).missing.absorb)
r = check(s,p,{[1]="frost1"})
assert(r.lost[1] == "Storm Guard" and r.gained[1] == "Frost Ward")
assert(r.totals.dodge == 2 and r.totals.mp5 == 5 and r.effects.absorb and r.full)

-- V09, V34: permanent, conditional, highest-only and sheet contributions.
local boots = item("fast",8,{speed=6},{stackGroups={speed="stride"}})
item("belt",6,{speed=4},{stackGroups={speed="stride"},conditionals={
    {kind="sprint",stat="speed",value=30}, {kind="mounted",stat="speed",value=100},
    {kind="activity",activity="Battlegrounds",stat="speed",value=5,verified=true},
    {kind="proc",stat="hit",value=2}, {kind="buff",stat="hit",value=99}
}})
local cloak = item("cloak",15,{},{conditionals={
    {kind="race",race="Human",stat="hit",value=1,verified=true},
    {kind="talent",talent="sample",stat="hit",value=2,verified=true}
}})
s = character({speed=106,hit=8},{[8]=boots,[15]=cloak})
s.talents = {sample=1}
p = plan({speed=110,hit=8})
r = check(s,p,{[6]="belt"})
assert(r.totals.speed == 106 and r.totals.hit == 8 and r.gaps.speed == 4)
assert(#r.conditions == 7 and #r.reasons == 1)
item("plain",15,{})
assert(check(s,p,{[15]="plain"}).totals.hit == 5)

-- V11: independent player minima; explicit required effect is enforced.
p = plan({healing=100,mp5=4})
s = character({healing=80,mp5=2})
item("healer",10,{healing=20,mp5=1},{effects={manaRestore=true}})
p.required.manaRestore = true
r = check(s,p,{[10]="healer"})
assert(r.effects.manaRestore and r.gaps.healing == 0 and r.gaps.mp5 == 1 and not r.full)

-- V16–V18: physical copies, unique groups, linked slots and enchant identity.
s,p = character({strength=50,defense=400}), plan()
local unique = item("unique",11,{},{unique="signet"})
item("different",11,{},{unique="signet"})
item("trinket",13,{},{copy="001"})
assert(G.positions(s,unique)[2] == 12 and G.positions(s,c.items.trinket)[2] == 14)
rejected(s,p,{[11]="unique",[12]="different"},"Unique")
rejected(s,p,{[13]="trinket",[14]="trinket"},"copy")
rejected(s,p,{[15]="trinket"},"Wrong slot")
item("enchant",16,{strength=4},{kind="enchant"})
item("upgrade",16,{strength=7},{kind="enchant"})
item("long",16,{strength=12},{twoHand=true})
item("short",16,{strength=6},{eitherHand=true})
s.equipped[16] = item("sword",16,{strength=6},{enchant="enchant"})
s.equipped[17] = item("shield",17,{defense=8},{shield=true})
s.equipped[1] = item("hat",1,{defense=1},{requiresShield=true})
r = check(s,p,{[16]="long"})
assert(r.totals.strength == 52 and r.delta.defense == -9 and r.equipment[17] == nil)
p.locks[17] = true
rejected(s,p,{[16]="long"},"locked")
p.locks[17],p.locks[16] = nil,true
rejected(s,p,{[16]="long"},"locked")
p.locks[16] = nil
assert(check(s,p,{[16]="upgrade"}).delta.strength == 3)
assert(check(s,p,{[16]="short"}).delta.strength == -4)
p.preview = G.mergePreview(c,s,{[16]="short"},{[16]="upgrade"})
r = check(s,p)
assert(r.delta.strength == 3 and c.items.short.enchant == nil)
assert(s.equipped[16].enchant == "enchant")
p.preview = {}
rejected(s,p,{[17]="short"},"Wrong slot")
s.dualWield = true
assert(check(s,p,{[17]="short"}).equipment[17].key=="short")

-- V19, V31: distinguish impossibility from attainable prerequisites.
local plate = item("plate",5,{},{armorType="Plate"})
local cloth = item("cloth",5,{},{armorType="Cloth"})
assert(G.eligible(s,plate) and G.eligible(s,cloth))
assert(G.eligible(s,{unreleased=true}) == false)
assert(G.eligible(s,{faction="Horde"}) == false)
assert(G.eligible(s,{class="MAGE"}) == false)
assert(G.eligible(s,{prerequisite="Requires honored"}) == nil)
assert(G.eligible(s,{eligibilityUnknown=true}) == nil)
assert(G.eligible(s,{profession="Alchemy"}) == nil)
s.class = "MAGE"
assert(G.eligible(s,plate) == false and G.eligible(s,cloth))

-- V32–V36, V39: fixed totals, explicit floor, unknown data vs known gap.
s = character({speed=100,hit=8,crit=19})
p = plan({speed=110,hit=8})
local move = item("move",8,{speed=4})
assert(check(s,p,{[8]="move"}).gaps.speed == 6)
assert(check(s,p).gaps.speed == 10 and p.goals.speed.value == 110)
item("clothboots",8,{speed=6,hit=-1,crit=-1},{armorType="Cloth"})
p.preview[8] = "clothboots"
r = check(s,p,{[11]="ring"})
assert(r.gaps.speed == 4 and r.gaps.hit == 0 and r.delta.crit == -1)
p.goals.speed = {mode="max"}
assert(check(s,p,{[11]="ring"}).full)
p.locks[11] = true
rejected(s,p,{[11]="ring"},"locked")
p.preview = {}
s.equipped[8] = move
item("same",8,{speed=4})
assert(check(s,p,{[8]="same"}).delta.speed == 0)
item("maybe",8,{speed=5},{unknown={speed=true}})
r = check(s,p,{[8]="maybe"})
assert(r.unknown.speed and not r.full and not r.gaps.speed and not r.totals.speed)
s.unknown = {speed=true}
assert(check(s,p).delta.speed == nil)
s.equipped[1] = item("unresolved",1,{},{unresolved=true})
r = check(s,p,{[1]="helmet"})
assert(not r.full and r.unknown.hit and not r.totals.hit)

-- V06, V09, V11, V34: triggered effect searches can still meet an explicit
-- effect requirement. Keep their magnitudes out of permanent stats.
s,p = character({healing=10,speed=100}), plan({healing=20,speed=110})
p.required.sprint = true
item("proc",2,{},{conditionals={
    {kind="activity",activity="Raid",stat="healing",value=10,verified=true},
    {kind="use",effect="sprint",stat="speed",value=25,cooldown=30,verified=true}
}})
p.preview[2] = "proc"
r = check(s,p)
assert(r.effects.sprint and r.gaps.speed == 10 and r.gaps.healing == 10)
assert(r.conditions[2]:find("30s cooldown"))
p.activity = "Raid"
r = check(s,p)
assert(r.gaps.healing == 0 and r.gaps.speed == 10)

-- Client-like snapshot: do not silently assume zero change to derived
-- totals just because the item only exposes primary attributes.
s,p = character({stamina=150,health=3000}), plan({health=2950})
s.build = "mock"
item("stamina",1,{stamina=-5})
r = check(s,p,{[1]="stamina"})
assert(r.delta.stamina == -5 and r.unknown.health and not r.full)
assert(not r.totals.health and not r.gaps.health)

-- V19, V39: an unresolved proficiency or effect cannot establish a match.
assert(G.eligible(s,plate) == nil)
s.proficiencies = {Plate=true}
assert(G.eligible(s,plate))
item("uncertain",1,{},{effects={reflect=true},unknown={reflect=true}})
p = plan()
p.required.reflect = true
r = check(s,p,{[1]="uncertain"})
assert(not r.full and r.missing.reflect)
rejected(s,p,{[16]="enchant"},"Choose an item")

-- C1–C2, V19: missing training and forbidden proficiencies are distinct.
s = character({})
assert(G.eligible(s,{classes={PALADIN=true, WARRIOR=true},races={Human=true}}))
assert(G.eligible(s,{classes={PRIEST=true, MAGE=true}}) == false)
assert(G.eligible(s,{races={Dwarf=true}}) == false)
assert(G.eligible(s,{proficiency="Two-Handed Maces"}) == nil)
assert(G.eligible(s,{proficiency="Staves"}) == false)
s.proficiencies = {Staves=true}
assert(G.eligible(s,{proficiency="Staves"})) -- explicit live skill overrides reference list
s.professions = {Engineering=100}
assert(G.eligible(s,{profession="Engineering",professionRank=150}) == nil)
assert(G.eligible(s,{profession="Engineering",professionRank=100}))
assert(G.eligible(s,{boundElsewhere=true}) == false)
assert(G.eligible(s,{prerequisite="Quest",owned="bags"}))
assert(G.eligible(s,{prerequisite="Quest",owned="lastSeen"}) == nil)
s.class = "MAGE"
assert(G.eligible(s,{proficiency="Wands"}) == nil)
assert(G.eligible(s,{proficiency="Two-Handed Maces"}) == false)
assert(G.eligible(s,{kind="enchant",requiresShield=true}) == false)

-- I5–I8, V16–V18: apply limits to the combined set and enchants to their
-- actual targets. An off-hand dagger can receive a weapon enchant, a shield cannot.
s,p = character({armor=100,hit=8}), plan()
s.class, s.dualWield = "WARRIOR", true
item("amber1",11,{},{unique="Amber",uniqueLimit=2})
item("amber2",11,{},{unique="Amber",uniqueLimit=2})
item("amber3",13,{},{unique="Amber",uniqueLimit=2})
assert(check(s,p,{[11]="amber1",[12]="amber2"}).full)
rejected(s,p,{[11]="amber1",[12]="amber2",[13]="amber3"},"Unique")
local edge = item("edge",16,{hit=1},{kind="enchant",requiresWeapon=true,requiresOneHand=true})
item("guard",17,{armor=4},{kind="enchant",requiresShield=true})
item("wand",17,{},{requiresDualWield=true})
assert(G.positions(s,edge)[2] == 17)
r = check(s,p,{[17]={key="wand",enchant="edge"}})
assert(r.totals.hit == 9 and r.equipment[17].enchant=="edge")
rejected(s,p,{[17]={key="shield",enchant="edge"}},"off%-hand weapon")
rejected(s,p,{[17]={key="wand",enchant="guard"}},"shield")
rejected(s,p,{[16]={key="long",enchant="edge"}},"one%-handed")
s.dualWield = false
assert(G.eligible(s,c.items.wand) == nil)
r = check(s,p,{[17]={key="shield",enchant="guard"}})
assert(r.totals.armor == 104)

-- A3, A4, R4, V10, V39. Conversions below are synthetic. Unknown factors
-- withhold net point claims only, and equal raw amounts cancel safely.
s = character({crit=10,rangedCrit=5,spellCrit=6,critRating=15,hit=7,hitRating=5})
p = plan({crit=11})
item("rating",1,{critRating=10})
r = check(s,p,{[1]="rating"})
assert(not r.full and r.totals.critRating==25 and r.unknown.crit and not r.totals.crit)
assert(r.unknown.rangedCrit and r.unknown.spellCrit and r.totals.hit==7)
s.conversions = {
    critRating={stat="crit",perPoint=0.1},
    rangedCritRating={stat="rangedCrit",perPoint=0.2},
    spellCritRating={stat="spellCrit",perPoint=0.3}
}
r = check(s,p,{[1]="rating"})
assert(r.totals.crit==11 and r.totals.rangedCrit==7 and r.totals.spellCrit==9 and r.full)
item("aliased",1,{critRating=10,crit=1})
assert(check(s,p,{[1]="aliased"}).totals.crit==11)
item("melee",1,{critRating=10},{attackTypeSpecific=true})
r = check(s,p,{[1]="melee"})
assert(r.totals.crit==11 and r.totals.rangedCrit==5 and r.totals.spellCrit==6)
s.conversions = nil
s.equipped[1] = c.items.rating
r = check(s,p,{[1]="rating"})
assert(not r.unknown.crit and r.totals.crit == 10)
item("ratingCopy",1,{critRating=10})
r = check(s,p,{[1]="ratingCopy"})
assert(not r.unknown.crit and r.totals.crit==10 and r.delta.critRating==0)
item("plainHead",1,{})
r = check(s,p,{[1]="plainHead"})
assert(r.delta.critRating==-10 and r.unknown.crit and r.totals.critRating==5)
s.conversions = {critRating={stat="crit",perPoint=0.1}}
assert(check(s,p,{[1]="plainHead"}).totals.crit==9)

-- R7, V11: adding general spell damage affects every school exactly once.
-- Raising just the lowest school may also change the displayed minimum.
s = character({spellDamage=20,arcaneDamage=40,fireDamage=20,frostDamage=32,
    natureDamage=45,shadowDamage=40,holyDamage=52})
p = plan({spellDamage=35,fireDamage=37})
item("power",1,{spellDamage=3})
item("flame",2,{fireDamage=14})
r = check(s,p,{[1]="power",[2]="flame"})
assert(r.full and r.totals.spellDamage==35 and r.totals.fireDamage==37 and r.totals.arcaneDamage==43)
s.stats.frostDamage=nil
assert(check(s,p,{[2]="flame"}).unknown.spellDamage)
assert(check(s,p,{[1]="power"}).totals.spellDamage==23)

-- R2, V06, V09, V34. Compare currently active and planned activity
-- independently. A tooltip label with an explicit context can't apply globally.
local contextual = item("contextual",1,{},{effects={manaRestore=true},conditionals={
    {kind="activity",activity="Raid",effect="manaRestore",stat="mp5",value=3,verified=true}
}})
s = character({mp5=13},{[1]=contextual})
s.activity = "Raid"
p = plan({mp5=13})
p.required.manaRestore = true
r = check(s,p)
assert(not r.full and r.gaps.mp5 == 3 and r.missing.manaRestore)
p.activity = "Raid"
r = check(s,p)
assert(r.full and r.totals.mp5 == 13)
s.build, s.activity = "mock", nil
assert(check(s,p).unknown.mp5)

-- R2, I8, V08. Missing set evidence suppresses the full-match claim.
s,p = character({crit=10}),plan({crit=10})
item("missingSet",1,{},{set="No records"})
assert(not check(s,p,{[1]="missingSet"}).full)
r = check(s,p,{[1]="storm1"})
assert(r.conditions[1]:find("1/2") and not r.gained[1])

-- A nonunique ring may appear twice even when set membership is unverified.
-- Another distinct member can establish the threshold independently.
item("silver",11,{},{id=500,set="Storm"})
s.equipped[11] = c.items.silver
r = check(s,p,{[12]="silver"})
assert(r.unresolved and not r.full and not r.gained[1] and r.reasons[1]:find("Duplicate"))
r = check(s,p,{[12]="silver",[1]="storm1"})
assert(r.gained[1]=="Storm Guard" and not r.unresolved)
s.equipped[12] = c.items.silver
r = check(s,p,{[1]="storm1"})
assert(r.unresolved and not r.gained[1])

-- A3–A4, R4, V09: one generic rating contributes to each supported channel.
-- Absence of a spell conversion must not suppress a corroborated melee value.
s = character({hit=7,rangedHit=3,spellHit=2,offHandHit=4})
s.conversions = {hitRating={stat="hit",perPoint=0.1},
    rangedHitRating={stat="rangedHit",perPoint=0.2},
    offHandHitRating={stat="offHandHit",perPoint=0.1}}
p = plan({hit=8})
item("genericHit",8,{hitRating=10})
r = check(s,p,{[8]="genericHit"})
assert(r.full and r.totals.hit==8 and r.totals.rangedHit==5 and r.totals.offHandHit==5)
assert(r.unknown.spellHit and not r.totals.spellHit)
s.compatible = false
assert(not check(s,p,{[8]="genericHit"}).full)

-- V08, V34: activation can depend on a different slot entirely.
c.sets.Shield = {{count=2,requiresShield=true,name="Shield mastery",stats={defense=5}}}
s = character({defense=428},{[1]=item("iron",1,{},{set="Shield"}),
    [5]=item("steel",5,{},{set="Shield"}),[17]=c.items.shield})
p = plan({defense=420})
r = check(s,p,{[16]="long"})
assert(r.lost[1]=="Shield mastery" and r.delta.defense==-13 and not r.full)

-- V17, V39: a real sheet's block chance is not an additive shield stat.
s.build = "mock"
s.stats.block = 25
s.stats.blockValue = 100
p = plan({block=5})
r = check(s,p,{[16]="long"})
assert(not r.full and r.unknown.block and r.unknown.blockValue)
item("disputed",8,{},{unknown={critRating=true}})
s.stats.crit = 10
p = plan({crit=10})
r = check(s,p,{[8]="disputed"})
assert(not r.full and r.unknown.crit and r.unknown.rangedCrit and r.unknown.spellCrit)

-- P2, V13–V18, V27: the per-pass shortcut must agree with the independent
-- preview, including interactions and attempts to wear a single copy twice.
do
    local function same(a,b)
        if a==b then return true end
        if type(a)~="table" or type(b)~="table" then return false end
        for k,v in pairs(a) do if not same(v,b[k]) then return false end end
        for k in pairs(b) do if a[k]==nil then return false end end
        return true
    end
    s.equipped[11]=item("left",11,{hit=1},{copy="L"})
    s.equipped[12]=item("right",11,{hit=2},{copy="R"})
    s.equipped[16]=c.items.sword
    s.equipped[13]=item("trinket1",13,{},{unique="group"})
    item("trinket2",13,{},{unique="group"})
    local batch=assert(G.batch(s))
    local function compare(changes,valid)
        local normal,why=G.evaluate(s,p,c,changes)
        local fast,reason=G.evaluate(s,p,c,changes,batch)
        assert((normal~=nil)==valid and same(normal,fast) and reason==why,why)
    end
    compare({},true)
    compare({[11]="right"},false)
    compare({[12]="left"},false)
    compare({[11]="right",[12]="left"},true)
    compare({[14]="trinket2"},false)
    compare({[16]="long"},true)
    compare({[16]="upgrade",[17]="guard"},true)
    p.locks[17]=true
    compare({[16]="long"},false)
    p.locks[17]=nil
    p.preview[16]="long"
    compare({[16]="upgrade"},true)
    s.equipped[12]=s.equipped[11]
    assert(not G.batch(s))
end

-- R1/R6–R8, A5. A readable partial sheet belongs exclusively to the current
-- outfit. Unknown effects, bad baselines, disputed stats and goal checks
-- still cannot produce verified totals.
local oldCap=item("oldCap",1,{agility=4,armor=21,stamina=9,crit=1},
    {unresolved=true,issue="enchant unverified."})
local player=character({agility=40,stamina=90,armor=500,crit=12,hit=7,speed=100,
    fireResistance=8,health=2000},{[1]=oldCap})
player.compatible,player.build=true,"71427"
player.unknown={hit=true}
item("newCap",1,{agility=7,armor=35,stamina=12,crit=2},{unknown={crit=true}})
item("newBoots",8,{stamina=5,fireResistance=2})
local goal=plan({stamina=95})
local swaps={[1]="newCap",[8]="newBoots"}
local preview=assert(G.evaluate(player,goal,c,swaps,nil,true))
assert(preview.estimate.stamina==98 and preview.estimate.agility==43 and preview.estimate.fireResistance==10)
assert(not preview.estimate.hit and not preview.estimate.crit and not preview.estimate.speed)
assert(not preview.estimate.armor and preview.direct.armor==14 and not preview.estimate.health)
assert(not preview.full and not preview.gaps.stamina and not preview.totals.stamina and not preview.delta.stamina)
local verified=check(player,goal,swaps)
assert(not verified.estimate and not verified.full and verified.unknown.stamina)
player.compatible=false
assert(not G.evaluate(player,goal,c,swaps,nil,true).estimate)
player.compatible=true
player.equipped[8]=item("uncachedBoots",8,{},{unresolved=true})
preview=G.evaluate(player,goal,c,swaps,nil,true)
assert(preview.missingStats and not preview.estimate and preview.issue:find("Feet"))
assert(player.stats.stamina==90 and not next(goal.preview))
