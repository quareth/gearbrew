-- Per-character acquisition list. No game client or external service.
local G=...
local W=G.Wishlist
local db=G.database(nil)
local wishes=W.open(db)
assert(#wishes.order==0 and not wishes.readOnly)
local link={id=12587,key="owned:copy/item:12587:15",owned="bags",enchant="enchant:15"}
local key=W.key(link)
assert(key=="item:12587" and W.toggle(wishes,key))
assert(W.key({key="item:12587",id=12587})==key and not db.wishlist.marked)
assert(W.toggle(wishes,"enchant:1483:7"))
assert(W.toggle(wishes,"item:11622"))
local fresh=G.database(G.copy(db))
local reopened=W.open(fresh)
assert(#reopened.order==3 and reopened.marked[key] and reopened.order[3]=="item:11622")
assert(W.toggle(reopened,key) and not reopened.marked[key] and #fresh.wishlist==2)
assert(wishes.marked[key] and #db.wishlist==3)
assert(not W.open(G.database(nil)).marked[key])

-- Only valid references survive, and an incompatible database stays intact.
local malformed={wishlist={"item:0","item:03",{},false,"enchant:1483:27","item:33","item:33",
    "owned:abc/item:33:1","item:1:300","item:123456789","enchant:800:2"}}
local safe=W.open(malformed)
assert(#safe.order==2 and safe.order[1]=="item:33" and safe.order[2]=="enchant:800:2")
assert(not W.toggle(safe,"item:4|cffff0000") and not W.key({id=0}))
local broken={wishlist="other schema"}
assert(not W.toggle(W.open(broken),key) and broken.wishlist=="other schema")
assert(not W.toggle(W.open(G.database({version=99})),key))

-- Every release record resolves independently of its name, ownership and
-- location. A spell and the item with its numeric ID are distinct wishes.
assert(loadfile("Gearbrew_Catalog/Data.lua"))()
local c=GearbrewCatalog
local s={class="PALADIN",level=60,owned={},equipped={},stats={crit=10}}
for k,item in pairs(c.items) do
    assert(W.key(item)==k,k)
    assert(W.resolve(s,c,k)==item)
end
assert(W.key(c.items["enchant:1483:7"])~="item:11622")
local calls=0
G.Client.item=function(id)
    calls=calls+1
    assert(id==900001)
    if calls>1 then return {id=id,slot=1,stats={crit=2}} end
end
local unknown,why=W.resolve(s,c,"item:900001")
assert(unknown.id==900001 and why and not unknown.slot)
local missing,reason=W.resolve(s,c,"enchant:990000")
assert(reason and W.key(missing)=="enchant:990000" and calls==1)
local clientItem=W.resolve(s,c,"item:900001")
assert(clientItem.key=="item:900001" and not next(s.owned))
local p=G.blank("Holy")
local result=assert(G.evaluate(s,p,c,{[1]=clientItem.key}))
assert(result.totals.crit==12 and not s.equipped[1])
local baseline=assert(G.evaluate(s,p,c,{}))
local before=assert(G.exportBuild(s,p,c,baseline,"Same gear"))
local state={p=p,s=s,result=baseline}
assert(not G.editBuild(state,db,"save","Personal"))
assert(not db.plans.Holy.Personal.wishlist and W.toggle(wishes,key))
assert(G.exportBuild(s,p,c,baseline,"Same gear")==before)

-- Recognize stored identities with no catalog lookup from the client. An
-- unchanged worn slot counts, an empty slot and a displaced off hand don't.
state.c=c
G.Client.item=function() error("Reading a saved identity fetched an item") end
local raid=G.blank("Holy")
raid.worn={[1]="sheet:item:12587:0:::::-57",[7]="sheet:item:900010:1483",[17]=G.emptySlot}
raid.preview={[11]="owned:0/3/item:900011:15",[12]="owned:Item-GUID/item:900011:0",
    [9]="shared:900012~-77",[5]="shared:900013",[8]={key="item:900014:0",enchant="enchant:911"}}
local solo=G.blank("Protection")
solo.preview[1]="item:12587"
local brokenPlan=G.copy(raid)
brokenPlan.worn[11]="item:12587"
local other=G.blank("Fire")
other.preview[1]="item:12587"
local long=string.rep("ş",30)
local library=G.database({version=1,plans={
    Holy={Raid=raid,["|cffffffffBad"]=raid,Invalid=brokenPlan,Old=false},
    Protection={Raid=solo},Fire={Other=other},General={[long]=G.blank()}}})
library.plans.General[long].preview[10]="item:7348"
local index=G.savedItemIndex(state,library)
assert(index[key].count==2 and index[key].label=="Raid (Holy)")
assert(index["item:900011"].count==1 and index["enchant:15"] and not index["item:15"])
assert(index["item:900010"] and index["enchant:1483:7"] and not index["enchant:1483"])
assert(index["item:900012"] and index["item:900013"] and index["item:900014"])
assert(index["enchant:911"] and not index[G.emptySlot])
assert(index["item:7348"].label==string.rep("ş",24).."… (General)")
local lines={}
G.Widgets.itemHeading({AddLine=function(_,line) lines[#lines+1]=line end},
    {wishlist=wishes,savedItems=index},key)
assert(#lines==3 and lines[3]=="Saved build • Raid (Holy) +1 more")
assert(not G.targetItemIndex(state))
state.p.preview={[16]="item:900040"}
state.result={equipment={[1]=link,[16]={id=900040}}}
local target=G.targetItemIndex(state)
assert(target[key] and target["enchant:15"] and target["item:900040"] and not target["item:900011"])
state.result=nil
assert(not G.targetItemIndex(state))
