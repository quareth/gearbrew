-- I1–I6, V01, V13–V16, V27–V32. Equipment uses transient slot searches.
local G=...
assert(loadfile("Gearbrew_Catalog/Data.lua"))()
local c=GearbrewCatalog
local s={class="PALADIN",level=60,faction="Alliance",race="Human",proficiencies={Plate=true,Mail=true},
    equipped={},owned={},locations={},stats={crit=12,stamina=85},
    conversions={critRating={stat="crit",perPoint=1/14}}}
local p=G.blank()
p.tryOn=true
local function pages(q,limit,budget)
    p.query=q
    local output,seen,cursor,loops={},{},nil,0
    repeat
        local rows,after,pending=G.page(s,p,c,cursor,limit or 11,budget or 56)
        if not pending then
            for _,row in ipairs(rows) do
                local key=row.item.key
                assert(not seen[key],key)
                seen[key]=true
                output[#output+1]=row
            end
        end
        cursor,loops=after,loops+1
        assert(loops<5000,"stalled search")
    until not cursor
    return output
end
local all=pages({slot=1,sort="level"})
assert(#all>200)
for n=2,#all do
    local a,b=all[n-1].item,all[n].item
    assert((a.itemLevel or 0)>(b.itemLevel or 0) or a.itemLevel==b.itemLevel and (a.quality or 0)>=(b.quality or 0))
end
for _,sort in ipairs({"level","quality","name","source","owned"}) do
    local q={slot=1,sort=sort}
    local paged,whole=pages(q,7,23),pages(q,500,5000)
    assert(#paged==#all and #whole==#all)
    for i,r in ipairs(paged) do
        assert(r.item==whole[i].item)
        if sort=="name" and i>1 then assert((paged[i-1].item.nameOrder or math.huge)<=(r.item.nameOrder or math.huge)) end
    end
end
for _,text in ipairs({"Eye of Rend","rENd ey","  Eye   Rend  ","12587","Rend!"}) do
    local matches=pages({slot=1,sort="gain",stat="crit",terms=G.nameTerms(text)})
    assert(#matches==1 and matches[1].item.id==12587 and matches[1].route.npcID==10429)
    assert(G.equipmentGain(s,matches[1].result,"crit")==1.5)
end
assert(not G.nameTerms("    "))
assert(#pages({slot=8,sort="level",terms=G.nameTerms("eye of rend")})==0)
s.class="MAGE"
assert(#pages({slot=1,sort="level",terms=G.nameTerms("eye of rend")})==0)
s.class="PALADIN"
s.locations={[12587]="bank",[12640]=1000}
local owned=pages({slot=1,sort="owned"})
assert(owned[1].item.id==12587 and not owned[1].item.owned)
assert(#pages({slot=1,ownedOnly=true,sort="owned"})==0)
p.localizedName=function(item) if item.id==12587 then return "Auge von Rend" end end
assert(#pages({slot=1,sort="level",terms=G.nameTerms("auge")})==1)
p.localizedName=nil

-- Discover searches the whole catalog. Compare the block index against
-- per-item eligibility, including false positives across block boundaries.
do
    p.tryOn=nil
    for _,text in ipairs({"eye rend","0012587","12","deathbone","helm","of the tiger","boar","king's"}) do
        local q={terms=G.nameTerms(text)}
        local found=pages(q,7,19)
        local expected={}
        for key,item in pairs(c.items) do
            if G.matches(s,p,c,item) then expected[key]=true end
        end
        for _,entry in ipairs(found) do
            assert(expected[entry.item.key],text)
            expected[entry.item.key]=nil
        end
        assert(not next(expected),"Skipped match for "..text)
        if text=="eye rend" or text=="0012587" then
            assert(#found==1 and found[1].item.id==12587 and found[1].route.npcID==10429)
        end
    end
    assert(#pages({terms=G.nameTerms("eye rend"),sources={Raid=true}})==0)
    assert(#pages({terms=G.nameTerms("eye rend"),stat="crit"})==1)
    assert(#pages({terms=G.nameTerms("eye rend"),ownedOnly=true})==0)
    s.class="MAGE"
    assert(#pages({terms=G.nameTerms("eye rend")})==0)
    s.class="PALADIN"
    local evaluate,calls=G.evaluate,0
    G.evaluate=function(...) calls=calls+1 return evaluate(...) end
    p.query={terms=G.nameTerms("helm")}
    local visible,after,ranking
    repeat
        visible,after,ranking=G.page(s,p,c,after,12,128,true)
    until not ranking
    G.evaluate=evaluate
    assert(#visible==12 and after and calls<=12,"Compared non-visible matches")
    for _,entry in ipairs(visible) do assert(entry.result or entry.reason) end
    p.tryOn=true
end

-- Compare the production index against an exhaustive pass for every slot.
-- Stream local copies first, cross the page boundary inside ties and verify
-- that an eligible item well below the first page can still be pinned.
assert(c.index.slotByLevel)
local function compare(q)
    c.index.slotByLevel=nil
    local reference=pages(q,6000,10000)
    c.index.slotByLevel=true
    local actual=pages(q,7,23)
    assert(#reference==#actual,"Missing matches for slot "..q.slot)
    for i,row in ipairs(reference) do
        assert(actual[i].item==row.item and actual[i].slot==row.slot,"Wrong order at "..i)
        assert(actual[i].source==row.source and actual[i].reason==row.reason)
    end
end
s.owned={bag={key="bag",slot=11,itemLevel=65,quality=3,owned="bags",stats={crit=1}},
    spare={key="spare",slot=11,itemLevel=65,quality=3,owned="bank",stats={crit=2}},
    helm={key="helm",slot=1,itemLevel=91,quality=4,owned="equipped",stats={}}}
for _,class in ipairs({"PALADIN","MAGE"}) do
    s.class=class
    for slot=1,19 do compare({slot=slot,sort="level"}) end
end
s.class="PALADIN"
compare({slot=1,sort="level",lookup=all[#all].item.key})
compare({slot=11,sort="level",stat="stamina"})
compare({slot=5,sort="level",sources={Raid=true}})
compare({slot=1,sort="level",terms=G.nameTerms("helm")})
do
    local lookups=0
    p.localizedName=function(item)
        if item.owned then lookups=lookups+1 end
    end
    local missing=pages({slot=1,sort="level",terms={"nonexistent"}},11,5)
    assert(#missing==0 and lookups==1,"Catalog continuations must not rescan bags")
    p.localizedName=nil
end
p.query={slot=10,sort="level"}
local first,_,pending=G.page(s,p,c,nil,11,128)
assert(#first==11 and not pending,"First Hands page should settle in one pass")
local cursor
repeat
    first,cursor,pending=G.page(s,p,c,cursor,11,3,true)
    if pending then assert(not first) end
until not pending
assert(#first==11 and first[1].result)

-- A full Discover ranking includes every sheet field. The smaller rank
-- bookmarks used on deep pages should yield exactly the same visible data.
do
    p.tryOn=nil
    p.goals={crit={mode="min",value=13},stamina={mode="max"}}
    p.primary="stamina"
    s.stats.mana=4200
    local query={slot=1,allGoals=true}
    local whole=pages(query,6000,10000)
    local sliced=pages(query,11,73)
    assert(#whole==#sliced and #whole>72)
    for i,row in ipairs(whole) do
        local other=sliced[i]
        assert(row.item==other.item and row.net==other.net and row.useful==other.useful and row.met==other.met)
        if row.result then
            assert(other.result.totals.mana==row.result.totals.mana)
            assert(other.result.gaps.crit==row.result.gaps.crit)
        end
    end
    p=G.blank()
    p.tryOn=true
end

-- Unresolved catalog gear gets no numeric credit. A client inspection or
-- the same piece already worn can give it a real gain or a verified zero.
do
    local query=G.blank()
    query.query.stat="crit"
    local sheet={class="PALADIN",level=60,equipped={},owned={},stats={crit=12}}
    local catalog={items={},sets={},index={stat={crit={}}}}
    for i,key in ipairs({"unresolved","worn","known","verified"}) do
        catalog.items[key]={key=key,id=i,slot=1,stats={crit=1},unresolved=key~="known"}
        catalog.index.stat.crit[i]=key
    end
    sheet.equipped[1]={key="actual",id=2,slot=1,stats={crit=2},variant=false}
    sheet.inspected={verified={key="verified",id=4,slot=1,stats={crit=5}}}
    local order={"verified","worn","known","unresolved"}
    local gains={3,0,-1,-math.huge}
    local after
    for i,key in ipairs(order) do
        local rows
        rows,after=G.page(sheet,query,catalog,after,1,128)
        assert(rows[1].item.key==key and rows[1].net==gains[i],key)
    end
    assert(not after)
end

-- A low-level piece can beat a rarer one. Losing an active set bonus
-- changes the gain. Compare exact gains before ownership, zero or unknown.
local old={slot=1,id=1,key="old",owned="equipped",set="duo",stats={crit=2}}
local belt={slot=6,id=2,key="belt",owned="equipped",set="duo",stats={}}
s.equipped={[1]=old,[6]=belt}
s.owned={old=old,belt=belt}
c={items={},sets={duo={{count=2,stats={crit=2}}}},index={slot={[1]={}},stat={crit={}}}}
local function add(k,level,stats,other)
    local i=other or {}
    i.key,i.slot,i.itemLevel,i.stats=k,1,level,stats
    c.items[k]=i
    table.insert(c.index.slot[1],k)
    table.insert(c.index.stat.crit,k)
end
add("keeps",49,{crit=3},{set="duo"})
add("loses",70,{crit=3.5})
add("ties",55,{critRating=56})
add("unknown",75,{},{statHints={critRating=true},unknown={critRating=true}})
local function order(sort)
    local rows=pages({slot=1,sort=sort,stat="crit"},2,2)
    local keys={}
    for i,r in ipairs(rows) do keys[i]=r.item.key end
    return table.concat(keys,","),rows
end
local keys,ranked=order("gain")
assert(ranked[1].item.key=="keeps" and ranked[#ranked].item.key=="unknown",keys)
assert(G.equipmentGain(s,ranked[1].result,"crit")==1)
assert(G.equipmentGain(s,ranked[2].result,"crit")==0)
assert(G.equipmentGain(s,ranked[4].result,"crit")==-.5)
assert(not G.equipmentGain(s,ranked[5].result,"crit"))
assert(order("level")=="unknown,loses,ties,keeps,old")
assert(order("stat")=="loses,keeps,old,ties,unknown")

-- Ranking can defer unrelated totals, including on pages populated from
-- bookmarks. The displayed preview must still include the full sheet.
for _,row in ipairs(ranked) do
    if row.result then assert(row.result.totals.stamina==85) end
end
