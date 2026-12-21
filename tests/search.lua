local G = ...
local s = {class="PALADIN", level=60, race="Human", faction="Alliance", stats={crit=12, speed=100, hit=8},
    equipped={}, owned={}}
local p = G.blank("Retribution")
local function catalog()
    return {items={}, index={stat={}, effect={}, slot={}, all={}}, sets={}}
end
local function add(c, item)
    local function post(group, key)
        group[key] = group[key] or {}
        table.insert(group[key], item.key)
    end
    table.insert(c.index.all, item.key)
    post(c.index.slot, item.slot)
    if item.slot == 11 or item.slot == 13 then post(c.index.slot, item.slot+1) end
    for k in pairs(item.stats or {}) do post(c.index.stat, k) end
    for k in pairs(item.effects or {}) do post(c.index.effect, k) end
    c.items[item.key] = item
end
local function pages(c, size, budget)
    local cursor, ids, map, rounds = nil, {}, {}, 0
    repeat
        local rows, nextCursor, pending = G.page(s, p, c, cursor, size, budget)
        if not pending then
            for _, row in ipairs(rows) do
                local key = row.item.key
                assert(not map[key], "duplicate: "..key)
                map[key] = row
                ids[#ids+1] = key
            end
        end
        rounds = rounds+1
        assert(rounds < 5000, "cursor did not advance")
        cursor = nextCursor
    until not cursor
    return table.concat(ids, ","), map
end

-- V01, V13, V14, V19, V21, V40. Eligibility and sources are independent.
local c = catalog()
add(c, {key="quest", id=4, stats={crit=1}, slot=1})
c.sourcesById = {[4]={{kind="Quest",label="Quest reward → Retrieve the Crown"}}}
add(c, {key="unknown", stats={crit=2}, slot=12})
add(c, {key="denied", class="WARRIOR", stats={crit=100}, slot=1})
add(c, {key="neutral", stats={crit=1}, slot=10, prerequisite="Requires standing"})
add(c, {key="crafted", stats={crit=1}, slot=1,
    sources={{kind="Craft",label="Profession → Recipe"},{kind="Dungeon",label="Vault → Keeper"}}})
s.owned = {
    ring={key="ring",stats={crit=1},slot=11,owned="bags",copy="A"},
    previous={key="previous",stats={crit=3},slot=11,owned="lastSeen",lastSeen=10},
    rating={key="rating",stats={critRating=1},unknown={crit=true},slot=6,owned="bank"},
}
p.query.stat = "crit"
local ids, rows = pages(c, 2, 2)
assert(ids=="ring,rating,previous,unknown,crafted,quest,neutral",ids)
assert(rows.neutral.reason and not rows.neutral.result)
assert(rows.unknown.source=="Source unknown")
assert(rows.quest.source=="Quest reward → Retrieve the Crown")
assert(rows.crafted.source=="Profession → Recipe")
assert(rows.previous.item.lastSeen==10 and rows.rating.result.unknown.crit)
p.query.sources={Dungeon=true}
ids, rows = pages(c, 4, 2)
assert(ids=="crafted" and rows.crafted.source=="Vault → Keeper")
p.query.ownedOnly=true
assert(pages(c)=="ring,rating")
p.query.ownedOnly=false
assert(pages(c)=="crafted")
s.owned = {}

-- V30–V32. Independently known ID sequences, including low-level cloth
-- and zero net changes. No repeated items on multi-goal streams or ties.
p.query={stat="speed",sort="default"}
c = catalog()
add(c, {key="boots",level=8,stats={speed=6},armorType="Cloth",slot=8})
add(c, {key="plate",stats={speed=8},armorType="Plate",slot=1})
add(c, {key="ties",stats={speed=8},armorType="Cloth",slot=1})
add(c, {key="hit",stats={hit=1},slot=11})
add(c, {key="both",stats={hit=1,speed=2},slot=11})
s.equipped[8]={key="old",stats={speed=6},slot=8}
ids,rows=pages(c,1,1)
assert(ids=="plate,ties,both,boots",ids)
assert(rows.boots.result.delta.speed==0)
assert(pages(c)==ids)
s.class="MAGE"
assert(pages(c,2,2)=="ties,both,boots")
s.class="PALADIN"
p.query.sort="stat"
assert(pages(c,2,3)=="plate,ties,boots,both")
p.query.sort="slot"
assert(pages(c,2,3)=="plate,ties,boots,both")
p.goals={speed={mode="min",value=110},hit={mode="min",value=9}}
p.query.allGoals=true
assert(pages(c,2,2)=="plate,ties,boots,both,hit")
p.query={slot=12}
ids,rows=pages(c)
assert(ids=="both,hit" and rows.hit.slot==12)
s.equipped = {}

-- V15, V16, V33–V36, V39. A hit-only partner is useful even when
-- the current hit floor is met. One finger is fixed throughout.
p.query={stat="speed"}
p.primary="speed"
p.locks={[12]=true}
p.goals.hit.value=8
c=catalog()
add(c,{key="boots", stats={speed=6,hit=-1},slot=8})
add(c,{key="ring", stats={hit=1},slot=11,unique="hit-ring"})
local combos, msg=G.suggest(s,p,c)
assert(#combos==2 and combos[1].changes[8]=="boots" and combos[1].changes[11]=="ring",msg)
assert(combos[1].result.gaps.speed==4 and combos[1].result.gaps.hit==0)
assert(not combos[1].result.full and msg:find("limited"))
p.locks[11]=true
combos,msg=G.suggest(s,p,c)
assert(#combos==1 and combos[1].result.gaps.hit==1 and msg:find("Locks"))
p.locks[8]=true
assert(#G.suggest(s,p,c)==0)
ids,rows=pages(c)
assert(ids=="boots" and rows.boots.reason)
p.locks={[12]=true}
p.preview={[8]="boots"}
combos=G.suggest(s,p,c)
assert(#combos==1 and combos[1].changes[11]=="ring" and not combos[1].changes[8])
assert(combos[1].result.gaps.hit==0 and combos[1].result.gaps.speed==4)
p.preview={}
p.goals.speed.mode="max"
c.items.boots.stats.crit=-3
combos=G.suggest(s,p,c)
assert(combos[1].result.full and combos[1].result.delta.crit==-3)
p.goals.hit=nil
combos=G.suggest(s,p,c)
assert(#combos==1 and combos[1].changes[11]==nil)

-- V08. Indirect contributors to a set bonus have no printed speed.
c=catalog()
for slot=1,2 do
    add(c,{key="set"..slot,stats={},slot=slot,set="Sprint"})
end
c.sets.Sprint={{count=2,stats={speed=6},effects={reflect=true}}}
c.index.stat.speed={"set1","set2"}
c.index.effect.reflect={"set1","set2"}
p.required.reflect=true
p.goals.speed={mode="min",value=106}
combos=G.suggest(s,p,c)
assert(#combos==1 and combos[1].result.full and combos[1].result.totals.speed==106)
p.query={effect="reflect"}
assert(pages(c)=="set1,set2")

-- V27, V30, V31. Per-action budgets with sparse filters, many ties,
-- and an exact pre-ranked cutoff for additive stats. The shortlist must
-- stay independent from exhaustive pagination.
p=G.blank()
p.query={stat="speed"}
c=catalog()
local expected={}
for i=1,220 do
    local key=string.format("piece%03d",i)
    expected[i]=key
    add(c,{key=key, stats={speed=221-i},slot=1})
end
c.index.ranked=true
c.index.statSimple={speed=true}
local page,cursor,pending=G.page(s,p,c,nil,12,12)
assert(not pending and #page==12 and page[12].item.key=="piece012")
assert(pages(c,12,32)==table.concat(expected,","))
p.goals.speed={mode="min",value=110}
p.primary="speed"
local original=G.evaluate
local calls=0
G.evaluate=function(...)
    calls=calls+1
    return original(...)
end
combos=G.suggest(s,p,c)
assert(calls<=65 and #combos==5)
calls=0
page,cursor,pending=G.page(s,p,c,nil,12,7)
assert(calls<=7 and pending and cursor and #page==7)
G.evaluate=original
assert(pages(c,12,45)==table.concat(expected,","))
p.query.sources={Quest=true}
c.items.piece220.sources={{kind="Quest", label="Quest reward → Last"}}
assert(pages(c,12,7)=="piece220")

-- A selection leaves an unchanged browsing position, but not a stale
-- comparison. An explicit source selection can start a new search.
p=G.blank()
c=catalog()
add(c,{key="cross",slot=4,stats={crit=2},sources={{kind="Quest",label="A"},{kind="Raid",label="B"}}})
add(c,{key="boss",slot=2,stats={crit=3},sources={{kind="Raid",label="B"}}})
c.index.source={Quest={"cross"},Raid={"boss","cross"}}
assert(pages(c)=="")
p.query.sources={Quest=true,Raid=true}
ids=pages(c,1,1)
assert(ids=="boss,cross")
p.query.stat="crit"
page=G.page(s,p,c)
p.locks[2]=true
local rechecked=G.recheckRows(s,p,c,page)
assert(page[1].result.delta.crit==3 and rechecked[1].item.key=="boss" and rechecked[1].reason)
s.owned={cross=c.items.cross} -- identical link
assert(pages(c,1,1)=="cross,boss")
s.owned={}

-- Explicitly previewed item can receive an enchant without being replaced.
c=catalog()
add(c,{key="shoes",slot=8,stats={hit=2}})
add(c,{key="enhancement",slot=8,kind="enchant",stats={speed=6}})
p=G.blank()
p.goals={speed={mode="min",value=106},hit={mode="min",value=10}}
p.primary="speed"
combos=G.suggest(s,p,c)
assert(combos[1].result.full and combos[1].changes[8].enchant=="enhancement")
p.preview[8]="shoes"
combos=G.suggest(s,p,c)
assert(combos[1].result.full and combos[1].result.equipment[8].key=="shoes")
p.locks[8]=true
assert(#G.suggest(s,p,c)==0)

-- V34. Named triggers remain searchable without adding temporary speed,
-- even if there is no verified effect amount.
p=G.blank()
p.query={effect="sprint"}
c=catalog()
add(c,{key="trigger",slot=1,conditionals={{kind="sprint",stat="speed",value=20}}})
add(c,{key="known",slot=2,effects={sprint=true},conditionals={{kind="sprint"}}})
c.index.condition={sprint={"trigger","known"}}
ids,rows=pages(c,1,1)
assert(ids=="known,trigger" and rows.trigger.result.delta.speed==0)

-- Acquisition restrictions apply to the route. Enchant spell IDs and item
-- IDs occupy different namespaces, even when their numbers coincide.
s.faction="Horde"
local route = {id=5,sources={{kind="Quest",faction="Alliance",label="A"},
    {kind="Quest",faction="Horde",label="H"}}}
assert(G.source(route,{sources={Quest=true}},c,s)=="H")
c.sourcesById={[5]=route.sources}
assert(not G.source({kind="enchant",id=5},{sources={Quest=true}},c,s))

-- V35. Crowded identical slots cannot consume all repair capacity.
-- A browse-only effect does not turn into a required effect.
p=G.blank()
p.query={stat="speed",effect="sprint"}
p.goals={speed={mode="min",value=110},hit={mode="min",value=8}}
p.primary="speed"
s.equipped[1]={key="worn",slot=1,stats={hit=3}}
c=catalog()
for i=1,65 do
    add(c,{key="boot"..i,slot=8,stats={speed=10,hit=-1},effects={sprint=true}})
    add(c,{key="cap"..i,slot=1,stats={hit=2}})
end
add(c,{key="repair",slot=11,stats={hit=1}})
table.sort(c.index.stat.hit,function(a,b) return c.items[a].stats.hit>c.items[b].stats.hit end)
combos,msg=G.suggest(s,p,c)
assert(combos[1].result.full and (combos[1].changes[11] or combos[1].changes[12])=="repair")
assert(msg:find("browse only"))
p.required.sprint=true
c.items.boot1.effects=nil
combos=G.suggest(s,p,c)
assert(combos[1].result.full and combos[1].changes[8]~="boot1")

-- V13, V18, V30. Ranking may share identical comparisons in a full bag,
-- never the copy used for a visible preview, its source or its quality.
s={class="PALADIN",level=60,faction="Horde",equipped={},owned={},stats={crit=10}}
p=G.blank()
p.query.stat="crit"
c=catalog()
for i=1,120 do
    local key="copy"..i
    s.owned[key]={key=key,copy=key,slot=5,stats={crit=i%3},owned="bags",
        quality=i%5, sources={{kind=i%2==0 and "Quest" or "Craft",label="Route "..key}}}
end
s.owned.copy4.sources[1].faction="Alliance"
s.owned.copy6.stats.crit=20
s.owned.copy6.unknown={crit=true}
s.owned.copy8.eligibilityUnknown=true
s.owned.copy10.armorType="Cloth"
s.owned.copy12.enchant="extra"
add(c,{key="extra",kind="enchant",slot=5,stats={crit=4}})
p.query.ownedOnly=true
p.query.slot=5
p.query.sources={Quest=true}
calls=0
G.evaluate=function(...)
    calls=calls+1
    return original(...)
end
page=G.page(s,p,c)
G.evaluate=original
assert(#page==12 and calls<40 and page[1].item.key=="copy12",calls)
for _,entry in ipairs(page) do
    assert(entry.source=="In your bags" and entry.result.equipment[5]==entry.item)
end
-- A large bag is processed in shorter installments, even at default
-- budget. Every owned copy must still appear exactly once.
page,cursor,pending=G.page(s,p,c)
assert(pending and cursor.offset==65)
local inventoryIDs,inventoryRows=pages(c)
for key in pairs(s.owned) do assert(inventoryRows[key],key) end
assert(inventoryIDs==pages(c,8,15))
p.query.armorType="Cloth"
assert(pages(c,8,15)=="copy10")
p.query.armorType="Mail"
assert(pages(c,8,15)=="")
p.query.armorType=nil
p.query.ownedOnly=false
for _,sort in ipairs({"default","quality","source","stat","slot"}) do
    p.query.sort=sort
    ids,rows=pages(c,8,15)
    -- A page larger than the inventory evaluates each copy independently.
    assert(ids==pages(c,150,200),sort)
    assert(not rows.copy4 and not rows.copy3 and rows.copy8.reason)
    assert(rows.copy6.result.unknown.crit and rows.copy12.result.delta.crit==4)
    for key,entry in pairs(rows) do
        assert(entry.source=="Route "..key)
        if entry.result then assert(entry.result.equipment[5]==entry.item) end
    end
end

-- I1, I3, P1–P2, V19, V29–V32. With empty bags, deferring evaluation
-- until a row is visible must preserve every entry and its order.
assert(loadfile("Gearbrew_Catalog/Data.lua"))()
for class in pairs(G.roles) do
    s={class=class,level=60,build="71427",compatible=true,faction="Alliance",
        stats={stamina=140,health=3000,crit=10},owned={},equipped={}}
    for slot=1,19 do
        p=G.blank()
        p.query={slot=slot,sort="quality"}
        p.tryOn=true
        local ordered,entries=pages(GearbrewCatalog,12,128)
        for _,entry in pairs(entries) do
            assert(entry.slot==slot and (entry.reason or entry.result))
        end
        p.tryOn=false
        assert(ordered==pages(GearbrewCatalog,12,128),class.." slot "..slot)
    end
end

-- On 71542, numeric corrections must match the order assumed by paging.
-- Check the complete postings, including ties and the unknown tail.
local patched=GearbrewCatalog
patched:apply71542()
for stat,keys in pairs(patched.index.stat) do
    local last=math.huge
    for _,key in ipairs(keys) do
        local values=patched.items[key].stats
        local amount=values and values[stat] or -math.huge
        assert(amount<=last,stat.." "..key)
        last=amount
    end
end
for slot,keys in pairs(patched.index.slot) do
    local last=math.huge
    for _,key in ipairs(keys) do
        local level=patched.items[key].itemLevel or 0
        assert(level<=last,slot.." "..key)
        last=level
    end
end
