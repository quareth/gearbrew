-- Portable, opt-in build exchange. No sender observations are executable or
-- authoritative on another character. U3–U6, I5–I9, V15–19, V22–28, V37.
local G=...
local c={items={},byId={},sets={},index={all={},slot={},stat={},effect={}},count=3}
local function piece(id,slot,bonus)
    local key="item:"..id
    c.items[key]={id=id,key=key,slot=slot,stats={stamina=bonus}}
    c.byId[id]=key
    return c.items[key]
end
local head=piece(101,1,7)
local ring=piece(102,11,3)
ring.unique=true
local pole=piece(103,16,20)
pole.twoHand=true
c.items["enchant:1483"]={kind="enchant",key="enchant:1483",slot=1,stats={stamina=4}}
c.items["enchant:1483:7"]={kind="enchant",key="enchant:1483:7",slot=7,stats={stamina=4}}
local legs=piece(104,7,9)
local function player()
    return {class="DRUID",level=60,spec="Balance",stats={stamina=200},equipped={},owned={}}
end
local s=player()
local hat=G.copy(head)
hat.key,hat.owned,hat.enchant="owned:PrivateGUID/item:101:1483","equipped","enchant:1483"
s.equipped[1],s.owned[hat.key]=hat,hat
s.name="SenderXYZ"
s.stats.stamina=12345
local p=G.blank("Feral Cat")
p.preview[7]={key=legs.key,enchant="enchant:1483:7"}
p.preview[12],p.preview[16]=ring.key,pole.key
p.locks[1],p.locks[12]=true,true
for slot in pairs(p.locks) do p.lockKeys[slot]=G.lockIdentity(s,p,slot) end
p.activity,p.primary="Solo","speed"
p.goals.speed={mode="min",value=110.174}
p.goals.mp5={mode="max"}
p.goals.hit={mode="min",value=0}
p.required.absorb,p.required.sprint=true,true
p.query={allGoals=true,ownedOnly=true,slot=11,stat="hit",effect="absorb",sort="quality",sources={Quest=true,Craft=true}}
local function export(name)
    return G.exportBuild(s,p,c,assert(G.evaluate(s,p,c,{})),name)
end
local name="Kedi • Tılsım 🎁"
local code=assert(export(name))
assert(#code<400 and code:match("^GB1:DRUID:Feral_Cat:"))
assert(not code:find("PrivateGUID") and not code:find("12345") and not code:find(s.name))
assert(not export("bad|r"))
hat.variant=true
local blocked,why=export()
assert(not blocked and why:find("Head"))
hat.variant=nil
hat.unidentified=true
assert(not export())
hat.unidentified=nil
local receiver=player()
local shield={id=301,key="owned:local",slot=17,stats={stamina=8}}
receiver.equipped[17]=shield
receiver.equipped[2]={id=302,key="owned:local2",slot=2,stats={stamina=6}}
local plan,label=G.importBuild(receiver,G.blank(),c," "..code.."\n")
assert(plan,label)
assert(label==name and plan.role==p.role and plan.activity==p.activity and plan.primary=="speed")
assert(plan.query.allGoals and not plan.query.ownedOnly and plan.query.slot==11 and plan.query.sort=="quality")
assert(plan.query.sources.Quest and plan.query.sources.Craft and not plan.query.sources.Raid)
assert(plan.required.sprint and plan.required.absorb and plan.goals.mp5.mode=="max")
assert(plan.goals.hit.value==0 and plan.goals.speed.value==110.174)
assert(plan.lockKeys[1]=="item:101|enchant:1483" and plan.lockKeys[12]==ring.key)
assert(plan.preview[7].enchant=="enchant:1483:7" and plan.preview[2]==G.emptySlot)
local r=assert(G.evaluate(receiver,plan,c,{}))
assert(r.totals.stamina==200+11+13+3+20-8-6 and r.equipment[12]==ring)
assert(not r.equipment[2] and not r.equipment[17] and receiver.equipped[17]==shield)
assert(not G.evaluate(receiver,plan,c,{[12]=ring.key}))
assert(G.exportBuild(receiver,plan,c,r,label)==code)
-- Existing GB1 codes keep their old shape. An explicit Discover armor
-- selection survives both an outfit save and a round trip to a second player.
do
    assert(not plan.query.armorType)
    local filtered=G.copy(plan)
    filtered.query.slot,filtered.query.armorType,filtered.query.stat=1,"Leather","spellCrit"
    local saved=assert(G.readPlan(filtered,"DRUID"))
    assert(saved.query.armorType=="Leather")
    local share=assert(G.exportBuild(receiver,saved,c,r,label))
    local imported=assert(G.importBuild(receiver,G.blank(),c,share))
    assert(imported.query.armorType=="Leather" and imported.query.stat=="spellCrit")
    assert(imported.query.sources.Quest and imported.query.slot==1)
    filtered.query.armorType="Any"
    assert(not G.readPlan(filtered,"DRUID"))
end
assert(not next(receiver.owned))
assert(G.readPlan(plan,"DRUID").preview[2]==G.emptySlot)
local worn=G.copy(hat)
worn.variant=false
worn.stats.stamina=9
receiver.equipped[1]=worn
local same=assert(G.evaluate(receiver,plan,c,{}))
assert(same.equipment[1]==worn and same.totals.stamina==r.totals.stamina-11)
worn.enchant=nil
assert(G.evaluate(receiver,plan,c,{}).equipment[1]~=worn)
receiver.equipped[1]=nil
local function reject(value,reason)
    local original=G.blank("Balance")
    local bad,message=G.importBuild(receiver,original,c,value)
    assert(not bad and message and (not reason or message:find(reason,1,true)),tostring(message))
    assert(not next(original.preview) and original.role=="Balance")
end
for i=1,#code-1 do reject(code:sub(1,i)) end
reject(code.."x")
reject(string.rep("x",G.shareLimit+1))
reject("return {}")
reject("GB2:abc","GB1")
receiver.class="MAGE"
reject(code,"DRUID")
receiver.class="DRUID"
head.class="MAGE"
reject(code,"Class restriction")
head.class=nil
-- The checksum catches copy mistakes. The receiver still verifies every
-- field, even when the code is supplied with a valid checksum.
local function change(pattern,replacement)
    local body,n=code:sub(1,-10):gsub(pattern,replacement,1)
    assert(n==1)
    local a,b=1,0
    for i=1,#body do a=(a+body:byte(i))%65521 b=(b+a)%65521 end
    return body..string.format(":%04x%04x",b,a)
end
reject(change("Feral_Cat","Unknown"))
reject(change(":Solo:",":Fake:"))
reject(change(":[%da-f]+:Solo:",":7c72:Solo:"))
reject(change(":[%da-f]+:Solo:",":f0808080:Solo:"))
reject(change("L101%.1483","L101.9901"),"Unknown enchant")
reject(change("L101%.1483","L104.1483"),"Wrong slot")
reject(change("0,L102","102,L102"),"Unique")
reject(change("hit=0","hit=inf"))
reject(change("hit=0","hit=0,hit=0"))
reject(change("mp5=M","bogus=M"))
reject(change("Craft","Town"))
reject(change("absorb,sprint","absorb,nothing"))
reject(change("quality","unknown"))
reject(change("quality,1","quality,1,Silk"))
reject(change("quality,1","quality,1,Cloth,Plate"))
reject(change("L101%.1483","L0.1483"))
reject(change("L101%.1483","L0,0"))
-- The controller commits once, keeps saved plans intact, and restores the
-- previous role, filters, locks and goals with one Undo.
local messages,safe,cached,requests={},true,{},{}
G.UI={show=function() end,hide=function() end,render=function() end,pending=function() end,
    importStatus=function(message) messages[#messages+1]=message end}
G.Client={safe=function() return safe,"Paused" end,snapshot=function() return receiver end,
    request=function(id) requests[id]=(requests[id] or 0)+1 return true end,
    item=function(id)
        assert(safe)
        if not cached[id] then return nil,"Uncached item" end
        return {id=id,slot=id==777 and 1 or 2,stats={stamina=25}}
    end}
local db=G.start(nil,{catalog=function() return c end,watch=function() end})
local a=G.action
a("open")
a("panel","builds")
a("goal","crit",{mode="min",value=12})
a("filter","stat","crit")
a("save","Original")
a("lock",17)
local st=G.state
local old=st.p
a("import",code)
assert(messages[#messages]:find("Unlock Off hand") and st.p==old and st.tab=="Equipment" and st.panel=="builds")
a("lock",17)
a("import",code)
assert(st.tab=="Equipment" and st.draft==name and st.result.totals.stamina==r.totals.stamina)
assert(not st.selectedBuild and not st.panel and not (db.plans["Feral Cat"] or {})[name])
assert(a("export",name)==code)
a("remove",16)
assert(st.result.equipment[17]==shield)
a("undo")
assert(st.result.equipment[16]==pole and not st.result.equipment[17])
a("undo")
assert(st.p==old and st.selectedBuild=="Original" and st.p.goals.crit.value==12 and not st.draft)
assert(st.p.query.stat=="crit" and not st.p.locks[17] and st.result.equipment[17]==shield)
a("panel","builds")
local external=change("L101%.1483,0","777,778")
a("import",external)
assert(requests[777]==1 and requests[778]==1 and st.p==old)
G.cancelImport()
G.event("ITEM_DATA_LOAD_RESULT",777,true)
assert(st.p==old)
a("import",external)
G.event("ITEM_DATA_LOAD_RESULT",777,false)
G.event("ITEM_DATA_LOAD_RESULT",778,true)
assert(st.p==old and messages[#messages]:find("777"))
a("import",external)
safe=false
G.event("PLAYER_REGEN_DISABLED")
G.event("ITEM_DATA_LOAD_RESULT",777,true)
assert(st.paused and st.p==old)
safe=true
G.event("PLAYER_REGEN_ENABLED")
a("import",external)
cached[777]=true
G.event("ITEM_DATA_LOAD_RESULT",777,true)
assert(st.p==old)
cached[778]=true
G.event("ITEM_DATA_LOAD_RESULT",778,true)
assert(st.tab=="Equipment" and st.result.equipment[1].id==777 and st.result.equipment[2].id==778)
assert(not next(receiver.owned) and not st.result.equipment[1].owned and a("export",name)==external)
a("save","Copy")
receiver=player()
a("refresh")
a("blank")
a("load","Copy")
assert(st.result.equipment[1].id==777 and st.result.totals.stamina==200+50+13+3+20)
cached={}
a("import",external)
a("close")
G.event("ITEM_DATA_LOAD_RESULT",777,true)
assert(not st.open and not st.s)
