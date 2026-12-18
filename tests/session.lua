-- V05–V07, V15, V22–V26, V28, V33, V35–V39. Real session, mocked client and timers.
local G = ...
local safe, reads, paints, watching = true,0,0,false
local timers, requests = {}, {}
local host = {
    watch=function(on) watching=on end,
    after=function(delay,callback)
        assert(delay == 0.15)
        local handle = {fire=callback, Cancel=function(self) self.cancelled=true end}
        timers[#timers+1] = handle
        return handle
    end,
}
local c = {items={}, sets={}, index={stat={speed={"boots"},hit={"ring"},crit={"hat"}},
    slot={},effect={},all={"boots","ring","hat"}}}
c.items.boots = {key="boots",slot=8,id=1,stats={speed=6,hit=-1},sources={{kind="Dungeon",label="Boss"}}}
c.items.ring = {key="ring",slot=11,id=2,unique="single",stats={hit=1}}
c.items.hat = {key="hat",slot=1,id=3,stats={crit=1}}
host.catalog = function() assert(safe) return c end
local sheet = {speed=100,hit=8,crit=20}
local role = "Retribution"
local bags, bankOpen, guards = false, false, 0
G.Client = {
    safe=function() guards=guards+1 return safe, "Paused" end,
    snapshot=function(_,_,need,bank)
        assert(safe)
        reads=reads+1
        bags=need
        if bankOpen and need then bank.seen={{ref="item:3",time=1000,copy="bag"}} end
        return {level=60,spec=role,class="PALADIN",stats=G.copy(sheet),equipped={},owned={}}
    end,
    metadata=function() assert(safe) end,
    request=function(id) assert(safe) requests[id]=(requests[id] or 0)+1 end,
}
G.UI = {show=function() end,hide=function() end,
    render=function() paints=paints+1 end, pending=function(st) assert(st.pending) end}
local db = G.start(nil,host)
local action = G.action
assert(not watching and reads==0)
action("open")
action("tab","Discover")
local st=G.state
assert(reads==1 and watching and st.p.role==role)
action("filter","stat","crit")
assert(#st.rows==1 and requests[3]==1)
action("filter","stat","speed")
local n=paints
G.event("ITEM_DATA_LOAD_RESULT",3,true)
assert(paints==n and st.rows[1].item.id==1)
G.event("ITEM_DATA_LOAD_RESULT",1,false)
assert(requests[1]==1)
action("source","Raid")
assert(st.p.query.sources.Dungeon and not st.p.query.sources.Raid)
for _,activity in ipairs(G.activities) do
    action("activity",activity)
    assert(st.p.query.sources.Dungeon and not next(st.p.goals))
end
action("source","Raid")
assert(not st.p.query.sources)
action("goal","speed",{mode="min",value=110})
action("goal","hit",{mode="min",value=8})
action("lock",12)
action("preview",{[8]="boots"})
assert(G.gap(st,"speed")==4 and G.gap(st,"hit")==1 and #st.suggestions>0)
action("preview",{[11]="ring"})
assert(G.gap(st,"speed")==4 and G.gap(st,"hit")==0)
action("undo")
action("lock",11)
assert(#st.suggestions==0 and st.p.locks[11] and G.gap(st,"hit")==1)
action("preview",{[11]="ring"})
assert(not st.p.preview[11] and st.message:find("locked"))
action("save","Walker")
local plan = db.plans[role].Walker
assert(plan.goals.speed.value==110 and plan.locks[11] and plan.preview[8]=="boots")
assert(not plan.stats and not plan.owned and not plan.result)
action("rename","Walker","Runner")
action("blank")
assert(not st.p.locks[11])
sheet.speed=104
action("load","Runner")
assert(st.p.goals.speed.value==110 and G.gap(st,"speed")==0)
action("clear")
assert(G.gap(st,"speed")==6)
action("undo")
assert(G.gap(st,"speed")==0)
action("resetGoals")
assert(not next(st.p.goals) and plan.goals.speed.value==110)
action("role","Holy")
action("panel","builds")
assert(G.savedBuilds()[1].role==role and G.savedBuilds()[1].name=="Runner")
action("role",role)
assert(G.savedBuilds()[1].name=="Runner")
action("delete","Runner")
assert(#G.savedBuilds()==0)
action("tab","Discover")
action("idea",1)
local preset = st.ideas[1]
action("filter","stat","speed")
assert(preset.plan.query.stat=="healing" and not next(st.p.goals))
action("idea",2)
assert(st.p.query.stat=="defense")
assert(st.p.preview[8]=="boots" and st.p.locks[11],"Search ideas must preserve the outfit")
action("blank")
bankOpen=true
action("bags")
assert(bags and db.bank.seen)
action("clearBank")
assert(not db.bank.seen)
action("refresh")
assert(not db.bank.seen)
bankOpen=false
G.event("BANKFRAME_CLOSED")
timers[#timers].fire()
assert(not db.bank.seen)
timers={}
action("bags")
action("filter","ownedOnly",true)
assert(bags)
action("resetFilters")
assert(not bags)
n = reads
local before=guards
for _=1,1000 do G.event("PLAYER_EQUIPMENT_CHANGED") end
assert(guards-before==1)
assert(#timers==1 and reads==n and st.pending)
timers[1].fire()
assert(reads==n+1 and not st.pending)
for i=1,20 do action("slide","speed",100+i) end
assert(G.gap(st,"speed")==16 and st.pending)
local paintsBefore=paints
for i=2,20 do assert(timers[i].cancelled) timers[i].fire() end
assert(paints==paintsBefore)
action("settle")
assert(not st.pending and st.result.gaps.speed==16)
timers[21].fire()
assert(paints==paintsBefore+1)
action("settle")
assert(paints==paintsBefore+1)
G.event("PLAYER_EQUIPMENT_CHANGED")
local delayed=timers[#timers]
safe=false
G.event("PLAYER_REGEN_DISABLED")
assert(st.paused and delayed.cancelled and not st.s)
n=reads
delayed.fire()
assert(reads==n)
safe=true
G.event("PLAYER_REGEN_ENABLED")
assert(reads==n+1)
G.event("PLAYER_REGEN_ENABLED")
assert(reads==n+1)
G.event("PLAYER_EQUIPMENT_CHANGED")
safe=false
G.event("PLAYER_REGEN_DISABLED")
action("close")
safe=true
G.event("PLAYER_REGEN_ENABLED")
timers[#timers].fire()
assert(not st.open and not watching and reads==n+1)
sheet.speed=111
action("open")
assert(st.result.gaps.speed==9)
action("close")
-- Preserve incompatible storage and reject bad plans, including malformed slider inputs.
local future = {version=999,plans="secret"}
assert(G.database(future).readOnly and future.plans=="secret")
assert(not G.readPlan({},"PALADIN"))
assert(not G.buildName("|Hfake") and not G.buildName("  "))
local invalid = G.blank("Holy")
invalid.goals.speed={mode="min",value=0/0}
assert(not G.readPlan(invalid,"PALADIN"))

-- Metadata should repaint the current page even when some unrelated item
-- elsewhere in the inventory is uncached. Slot previews preserve the cursor.
local snapshot = G.Client.snapshot
G.Client.snapshot=function(...)
    local st=snapshot(...)
    st.warning,st.uncached="Missing equipment data",{[999]=true}
    return st
end
for i=1,15 do
    local key="choice"..i
    c.items[key]={key=key,id=100+i,slot=4,stats={crit=i}}
    table.insert(c.index.stat.crit,key)
end
action("open")
action("tab","Discover")
action("blank")
action("filter","stat","crit")
assert(st.hasNext and not st.ranking)
action("next")
local second = st.rows[1].item
assert(st.hasPrev and second)
n=reads
G.event("ITEM_DATA_LOAD_RESULT",second.id,true)
assert(reads==n and st.hasPrev and st.rows[1].item.key==second.key)
action("preview",{[second.slot]=second.key})
action("tab","Discover")
assert(st.hasPrev and st.rows[1].item.key==second.key)
action("prev")
assert(not st.hasPrev and st.rows[1].item.key~=second.key)
action("next")
assert(st.rows[1].item.key==second.key)
action("close")
