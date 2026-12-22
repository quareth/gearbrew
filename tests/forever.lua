-- D1–D8, V01, V19, V28–V32, V40. Real built catalog, synthetic client.
local G=...
assert(loadfile("Gearbrew_Catalog/Data.lua"))()
local c=GearbrewCatalog
local function gear(id) return assert(c.items[c.byId[id]],"Missing item "..id) end
assert(gear(266151).stats.intellect==38 and gear(266153).itemLevel==72)
assert(gear(278222).situations.Beasts.ap==24)
local eye=gear(12587)
assert(eye.armorType=="Leather" and eye.slot==1 and eye.level==58)
assert(eye.stats.critRating==21 and eye.stats.hitRating==5 and not eye.stats.crit)
local s={class="PALADIN",level=60,faction="Alliance",race="Human",compatible=true,
         proficiencies={Plate=true,Mail=true,Maces=true},equipped={},owned={},
         stats={strength=100,crit=10,hit=7,stamina=120,armor=700,natureResistance=6},
         conversions={critRating={stat="crit",perPoint=1/14},hitRating={stat="hit",perPoint=.1}}}
local function browse(class,query,tryOn)
    local p=G.blank()
    s.class=class
    p.query,p.tryOn=query,tryOn
    local found,cursor,loops={},nil,0
    repeat
        local rows,after,pending=G.page(s,p,c,cursor,9,47)
        if not pending then
            for _,r in ipairs(rows) do
                local id=r.item.id
                assert(not found[id],"Duplicate on later page: "..id)
                found[id]=r
            end
        end
        cursor,loops=after,loops+1
        assert(loops<2000,"Page cursor stalled")
    until not cursor
    return found
end
local heads=browse("PALADIN",{slot=1,sort="quality"},true)
assert(heads[12587].source=="Upper Blackrock Spire → Rend")
assert(heads[12587].result.totals.crit==11.5 and heads[12587].result.totals.hit==7.5)
for _,stat in ipairs({"crit","hit","spellCrit","rangedHit"}) do
    local found=browse("PALADIN",{slot=1,stat=stat,sources={Dungeon=true}})
    assert(found[12587] and found[12587].route.npcID==10429)
end
assert(not browse("MAGE",{slot=1,stat="crit"})[12587])
-- U1–U5, C2, I1, V01, V13–16. Compare every page with the actual catalog
-- independent of the posting list. A typed armor search excludes cloaks,
-- jewelry, enchants and items the class cannot equip.
do
    local function verify(class,kind,stat,slot)
        local query={armorType=kind,slot=slot,stat=stat}
        local rows=browse(class,query,slot~=nil)
        local count=0
        local p=G.blank()
        p.query=query
        for _,piece in pairs(c.items) do
            if piece.armorType==kind and G.matches(s,p,c,piece) then
                assert(rows[piece.id],kind.." missing "..piece.key)
                count=count+1
            end
        end
        for _,row in pairs(rows) do
            assert(row.item.armorType==kind and G.armorSlot(row.item.slot))
            if slot then assert(row.item.slot==slot) end
        end
        return count
    end
    for _,kind in ipairs(G.armorTypes) do
        assert(verify("PALADIN",kind)>0)
        assert(verify("PALADIN",kind,"spellDamage")>0)
        assert(verify("PALADIN",kind,"spellCrit",1)>0)
    end
    assert(verify("MAGE","Plate")==0)
    assert(verify("MAGE","Cloth","spellDamage",1)>0)
    local q={armorType="Leather",slot=1,stat="spellCrit",terms=G.nameTerms("eye rend"),sources={Dungeon=true}}
    assert(browse("PALADIN",q,true)[12587])
    q.slot=nil
    assert(browse("PALADIN",q)[12587])
    q.armorType="Mail"
    assert(not next(browse("PALADIN",q)))
    q.slot=1
    assert(not next(browse("PALADIN",q,true)))
end
-- D1–D8, V01, V13–16, V29–32. Check the actual live pages, not only
-- membership in the import. Keep boss reports apart from unplaced gear.
local umbrinoth=browse("PALADIN",{armorType="Plate",stat="expertise",sources={Raid=true}})
for _,id in ipairs({278613,278685}) do
    assert(umbrinoth[id].source=="Barrow Deeps → Umbrinoth (reported)")
    assert(not umbrinoth[id].route.npcID)
end
assert(browse("PALADIN",{terms=G.nameTerms("Pit Lord Pauldrons"),slot=3},true)[278613])
assert(browse("PALADIN",{terms=G.nameTerms("Armplates of Dominion"),slot=9},true)[278685])
assert(not browse("MAGE",{terms=G.nameTerms("Pit Lord Pauldrons")})[278613])
assert(not c.byId[278987]) -- invalid hotfix
assert(browse("PALADIN",{slot=9,stat="haste",terms=G.nameTerms("destructive bindings")},true)[278948])
assert(browse("PALADIN",{slot=6,stat="spellDamage",armorType="Plate"},true)[278989])
assert(browse("PALADIN",{slot=13,terms=G.nameTerms("ravenlocks war horn")},true)[286014])
for _,id in ipairs({278948,278989,286014}) do
    assert(not next(gear(id).sources))
end
local grips=browse("PALADIN",{slot=10,terms=G.nameTerms("grips fading life")},true)[278239]
assert(grips.result.totals.stamina==100 and grips.result.delta.stamina==-20)
assert(gear(269027).unknown.stamina and gear(269027).statHints.stamina and not gear(269027).stats.stamina)
local raids=browse("PALADIN",{sources={Raid=true}})
assert(raids[278556] and raids[278678] and raids[278944])
assert(raids[278961].result.totals.natureResistance==16)
assert(not raids[278948] and not raids[278989] and not raids[286014])
-- Restore the older client and test its original behavior, including the
-- on-demand resolution of a stat which is now known on the live build.
c:apply71427()
assert(not c.byId[278613] and not c.byId[278685])
assert(gear(266151).stats.intellect==36 and gear(266153).itemLevel==65)
assert(gear(278222).situations.Beasts.unknownAP and not gear(278222).situations.Beasts.ap)
raids=browse("PALADIN",{sources={Raid=true}})
assert(not raids[12587] and raids[278555].source:find("Chillhowl") and raids[17067].source:find("Onyxia"))
assert(raids[278203].source:find("Bandalar") and raids[280925].item.unverifiedSet==2106)
assert(raids[278446].source=="Hyjal Summit → Council of Thorns (reported)")
assert(raids[278495].source=="Hyjal Summit → Wild King (reported)")
assert(raids[278913].source=="Barrow Deeps → Umbrinoth (reported)")
assert(not raids[278556] and not raids[278969])
local heart=browse("PALADIN",{slot=2,terms=G.nameTerms("Umbrinoth's Heart")},true)[278913]
assert(heart and heart.item.itemLevel==72 and heart.result.totals.stamina==132)
local sandals=browse("PALADIN",{slot=8,terms=G.nameTerms("sayaadstep")},true)[278556]
assert(sandals and sandals.source=="Source unknown" and sandals.result.totals.stamina==132)
assert(not c.byId[278678] and not c.byId[278944]) -- invalid and uncorroborated
local mage=browse("MAGE",{sources={Raid=true}})
assert(not mage[280925] and not mage[278961] and mage[278203])
local boots=browse("PALADIN",{stat="natureResistance",sources={Raid=true},slot=8})[278961]
assert(boots.item.statHints.natureResistance and not boots.item.stats.natureResistance)
assert(boots.result.unknown.natureResistance and not boots.result.totals.natureResistance)
assert(not browse("PALADIN",{stat="fireResistance",sources={Raid=true},slot=8})[278961])
assert(not c.byId[17076] and not c.byId[279519]) -- invalid ID and non-equipment
assert(gear(12590).unresolved and not next(gear(12590).stats)) -- proc, no flat stats

-- Only a selected piece triggers a stat read. Uncached data arrives through
-- the ordinary event queue. Inspections end when the preview is removed.
WOW_PROJECT_ID=18
function GetBuildInfo() return "1.60.1","71427","",16001 end
local blocked,cached,reads,requests=false,false,0,0
function InCombatLockdown() return blocked end
C_Item={
    IsItemDataCachedByID=function(id) return id~=278961 or cached end,
    GetItemInfo=function(id)
        if id==278961 then return "Boots","item:278961",4,65,60,"","",1,"INVTYPE_FEET",99,nil,4,4 end
        if id==12587 then return "Eye of Rend","item:12587",3,63,58,"","",1,"INVTYPE_HEAD",99,nil,4,2 end
    end,
    RequestLoadItemDataByID=function(id) assert(id==278961) requests=requests+1 end,
    GetItemStats=function(link)
        assert(not blocked)
        if link=="item:12587" then return {ITEM_MOD_CRIT_RATING_SHORT=21} end
        assert(link=="item:278961")
        reads=reads+1
        return {RESISTANCE3_NAME=12,ITEM_MOD_EXPERTISE_RATING_SHORT=13}
    end,
}
G.Client.metadata=function(i) return "Test",100,"item:"..i.id end
G.Client.snapshot=function() return G.copy(s) end
G.UI={show=function() end,hide=function() end,render=function() end,pending=function() end}
local fire
G.start(nil,{catalog=function() return c end,watch=function() end,after=function(_,f)
    fire=f
    return {Cancel=function() fire=nil end}
end})
G.action("open","12587")
local state=G.state
assert(state.fit.slot==1 and state.rows[1].item.id==12587 and reads==0)
G.action("slot",8)
assert(requests==0 and reads==0)
G.action("preview",{[8]="item:278961"})
assert(requests==1 and reads==0 and state.result.unknown.natureResistance)
cached=true
G.event("ITEM_DATA_LOAD_RESULT",278961,true)
assert(fire)
fire()
assert(reads==1 and state.result.totals.natureResistance==18)
assert(state.result.unknown.fireResistance and not state.result.totals.fireResistance)
assert(gear(278961).unknown.natureResistance and not gear(278961).stats.natureResistance)
assert(not state.s.owned["item:278961"])
G.action("slot",1)
assert(reads==1)
G.action("remove",8)
assert(not state.s.inspected)
local page,continued=G.page,false
G.page=function(snapshot,...)
    assert(snapshot.inspected[boots.item.key].stats.natureResistance==12)
    continued=true
    return page(snapshot,...)
end
G.action("next")
G.page=page
assert(continued and not state.s.inspected)
G.action("close")
G.event("ITEM_DATA_LOAD_RESULT",278961,true)
assert(reads==1)
C_Item.IsItemDataCachedByID=function(id) return id~=12587 end
C_Item.RequestLoadItemDataByID=function(id) assert(id==12587) requests=requests+1 end
G.action("open","12587")
assert(state.fit.slot==1 and state.fit.lookup==eye.key and requests==2)
assert(state.rows[1].item.id==12587 and state.rows[1].route.npcID==10429)
G.action("close")
