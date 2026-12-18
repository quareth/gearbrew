-- U3/U6, I6/I9, V12/V15/V18/V22/V24/V37/V38. No actual client.
local G=...
local a=G.action
local db, active, needBags, role, worn = nil,nil,false,"Holy","owned:a/item:1"
local c={items={}, index={stat={crit={}},slot={},effect={},all={}}, sets={}}
local known, requested, reads, renders = {},{},0,0
local safe,extra = true,nil
local host={
    watch=function() end,
    catalog=function() return c end,
    after=function(delay,fn)
        assert(not active or active.cancelled, "more than one scheduled task")
        active={delay=delay,run=fn,Cancel=function(self) self.cancelled=true end}
        return active
    end,
}
local function fire()
    local old=active
    assert(old and not old.cancelled)
    active=nil
    old.run()
end
G.UI={
    show=function() end, hide=function() end, pending=function() end,
    render=function(st)
        renders=renders+1
        st.showingItems=st.tab=="Discover"
        G.continuePage()
    end
}
G.Client={
    safe=function() return safe,"Paused" end,
    snapshot=function(_,_,need)
        assert(safe)
        reads=reads+1
        needBags=need
        local s={class="PALADIN",spec=role,level=60,owned={},equipped={},stats={crit=10}}
        if worn then
            local piece={id=1,key=worn,slot=1,stats={crit=1},owned="equipped",link=worn:match("item:.*")}
            s.owned[worn],s.equipped[1]=piece,piece
        end
        if extra then s.equipped[2]=extra end
        if need then
            s.owned["owned:b"]={id=2,key="owned:b",slot=5,stats={crit=3},owned="bags"}
        end
        return s
    end,
    request=function(id) assert(safe) requested[id]=(requested[id] or 0)+1 end,
    metadata=function(item) if known[item.id] then return "Known",3,"link" end end
}
db=G.start(nil,host)
a("open")
a("tab","Discover")
local st=G.state
a("role","Retribution")
a("role",nil)
assert(st.p.role=="Holy" and not st.manualRole)
a("idea",2)
assert(st.p.role=="Protection" and st.p.query.stat=="defense")
a("role",nil)
a("blank")
a("filter","stat","crit")
a("lock",1)
a("lock",11)
a("goal","crit",{mode="min",value=11})
a("save","Locked")
assert(db.plans.Holy.Locked.lockKeys[1]==worn and db.plans.Holy.Locked.lockKeys[11]=="empty")
worn="owned:a/item:1:15"
G.event("PLAYER_EQUIPMENT_CHANGED")
fire()
assert(st.staleLocks[1] and not st.result and #st.rows==1 and #st.suggestions==0)
assert(st.summary:find("Head") and st.p.goals.crit.value==11)
a("lock",1)
assert(st.result and not next(st.staleLocks))
a("undo")
assert(st.staleLocks[1])
a("blank")
a("load","Locked")
assert(st.staleLocks[1])
a("lock",1)
a("bags")
a("preview",{[5]="owned:b"})
a("lock",5)
a("save","Bag")
a("blank")
a("bags")
assert(not needBags)
a("load","Bag")
assert(needBags and st.result.full and st.p.preview[5]=="owned:b")
assert(st.tab=="Equipment")
a("clear")
assert(st.p.preview[5]=="owned:b" and not st.staleLocks[5])
a("tab","Discover")
a("clear")
assert(st.p.preview[5]=="owned:b" and not st.staleLocks[5] and st.result.full)
a("lock",5)
a("clear")
assert(not st.p.preview[5] and st.result)
a("undo")
a("undo")
assert(st.result.full and st.result.totals.crit==13)
local invalid=G.copy(st.p)
invalid.lockKeys[1]=42
assert(not G.readPlan(invalid,"PALADIN"))
local legacy=G.copy(st.p)
legacy.lockKeys=nil
assert(G.readPlan(legacy,"PALADIN").lockKeys[5]=="unrecorded")

-- A personal outfit recalls the entire visible sheet, even after changing
-- actual equipment. The saved plan has identities, never frozen stat totals.
do
    a("blank")
    a("tab","Equipment")
    a("preview",{[5]="owned:b"})
    assert(not a("save","Outfit"))
    local saved=db.plans.Holy.Outfit
    assert(saved.worn[1]=="sheet:item:1:15" and saved.worn[2]==G.emptySlot)
    assert(not saved.worn[5] and saved.preview[5]=="owned:b" and not saved.stats)
    a("load","Outfit")
    assert(not st.p.preview[1] and not st.p.preview[2])
    a("blank")
    worn="owned:a/item:4"
    extra={id=6,key="item:6",slot=2,stats={crit=2}}
    a("refresh")
    G.Client.item=function(input)
        assert(input=="item:1:15")
        return {id=1,slot=1,stats={crit=1},link=input,enchant="enchant:15",includesEnchant=true}
    end
    a("load","Outfit")
    assert(st.result and st.result.equipment[1].link=="item:1:15")
    assert(not st.result.equipment[2] and st.result.equipment[5].id==2)
    assert(st.result.totals.crit==11 and not st.s.owned[saved.worn[1]])
    assert(not saved.preview[1] and not saved.preview[2])
    a("undo")
    assert(st.result.equipment[2]==extra and not next(st.p.preview))
    db.plans.Holy.Legacy=G.copy(saved)
    db.plans.Holy.Legacy.worn=nil
    a("load","Legacy")
    assert(st.result.equipment[2]==extra and st.result.equipment[5].id==2)
    saved.worn[2]=false
    assert(a("load","Outfit"):find("Cannot load") and st.selectedBuild=="Legacy")
    st.s.incompleteGear=true
    assert(a("save","Incomplete"):find("Refresh") and not db.plans.Holy.Incomplete)
    extra=nil
    a("blank")
end

-- A pasted link is easy to find even when a slot spans many pages.
G.Client.item=function(input)
    assert(input=="456")
    return {key="item:456",id=456,slot=3,stats={crit=1},sources={{kind="Quest",label="Quest 1"}}}
end
c.index.slot[3]={}
for id=101,126 do
    local key="item:"..id
    c.items[key]={key=key,id=id,slot=3,stats={crit=2}}
    table.insert(c.index.slot[3],key)
end
a("open","456")
assert(st.rows[1].item.id==456 and not st.rows[1].owned and st.rows[1].source=="Quest 1")
a("tab","Discover")
assert(st.fit.lookup=="item:456" and not st.p.query.lookup)
a("filter","slot",3)
a("filter","ownedOnly",true)
assert(#st.rows==0)
a("close")
a("open")

-- The page advances only while visible. A new query, a gear event, combat
-- or closing invalidates the cursor. Cache arrivals cause one repaint.
a("blank")
a("tab","Discover")
for i=1,600 do
    local key="item:"..(i+10)
    c.items[key]={key=key,id=i+10,slot=9,stats={crit=i}}
    c.index.stat.crit[i]=key
end
local spell={kind="enchant",slot=1,id=99001,spellID=99001,stats={crit=800},key="spell"}
c.items.spell=spell
table.insert(c.index.stat.crit,"spell")
a("filter","stat","crit")
assert(st.ranking and active.delay==0.03)
local obsolete=active
a("filter","stat","speed")
assert(obsolete.cancelled)
local n=renders
obsolete.run()
assert(renders==n)
a("filter","stat","crit")
local steps=0
while st.ranking do
    fire()
    steps=steps+1
    assert(steps<6)
end
assert(st.rows[3].item==spell and not requested[99001])
local id1,id2=st.rows[4].item.id,st.rows[5].item.id
assert(requested[id1]==1 and requested[id2]==1)
known[id1],known[id2]=true,true
local before=reads
n=renders
G.event("ITEM_DATA_LOAD_RESULT",id1,true)
G.event("ITEM_DATA_LOAD_RESULT",id2,true)
assert(active.delay==0.15 and renders==n)
fire()
assert(renders==n+1 and reads==before)
a("next")
assert(st.hasPrev and st.rows[1].item.id~=id1)
a("prev")
while st.ranking do fire() end
assert(st.rows[4].item.id==id1)
a("refresh")
obsolete=active
G.event("PLAYER_EQUIPMENT_CHANGED")
assert(obsolete.cancelled and st.pending)
obsolete.run()
fire()
assert(st.ranking)
obsolete=active
safe=false
G.event("PLAYER_REGEN_DISABLED")
assert(st.paused and obsolete.cancelled)
a("close")
safe=true
before=reads
obsolete.run()
assert(reads==before and not st.open)
