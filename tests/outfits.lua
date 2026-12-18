-- C1–C5, U6, I5–I8, V05, V12, V15–19, V37. Full release catalog,
-- synthetic trained characters. No player equipment is changed.
local G = ...
assert(loadfile("Gearbrew_Catalog/Data.lua"))()
local c = GearbrewCatalog
local skills = {
    DRUID="Maces,Two-Handed Maces,Polearms,Staves,Daggers,Fist Weapons",
    HUNTER="Axes,Two-Handed Axes,Swords,Two-Handed Swords,Polearms,Staves,Daggers,Fist Weapons,Bows,Crossbows,Guns",
    MAGE="Swords,Staves,Daggers,Wands",
    PALADIN="Axes,Two-Handed Axes,Maces,Two-Handed Maces,Swords,Two-Handed Swords,Polearms",
    PRIEST="Maces,Staves,Daggers,Wands",
    ROGUE="Axes,Maces,Swords,Daggers,Fist Weapons,Bows,Crossbows,Guns,Thrown",
    SHAMAN="Axes,Two-Handed Axes,Maces,Two-Handed Maces,Staves,Daggers,Fist Weapons",
    WARLOCK="Swords,Staves,Daggers,Wands",
    WARRIOR="Axes,Two-Handed Axes,Maces,Two-Handed Maces,Swords,Two-Handed Swords,Polearms,Staves,Daggers,Fist Weapons,Bows,Crossbows,Guns,Thrown",
}
local function player(class,role,faction)
    local s={class=class, level=60, faction=faction, spec=role, compatible=true, build="71427",
        stats={stamina=100,strength=80,agility=72,intellect=77,armor=200,healing=0},
        equipped={},owned={},proficiencies={Mail=true, Plate=true, Shields=true},
        dualWield=class=="ROGUE" or class=="WARRIOR" or class=="HUNTER"}
    for skill in skills[class]:gmatch("[^,]+") do s.proficiencies[skill]=true end
    return s
end

local seen, total, roles = {},0,0
for class, names in pairs(G.roles) do
    local sets = assert(G.outfits[class])
    local byRole = {}
    for _,preset in ipairs(sets) do
        assert(#preset.items==17 and #G.outfitSlots==17)
        local signature=table.concat(preset.items,",")
        assert(not seen[signature])
        seen[signature]=true
        total=total+1
        local group=byRole[preset.role] or {}
        for _,previous in ipairs(group) do
            local changed=0
            for n,id in ipairs(preset.items) do
                if id~=previous.items[n] then changed=changed+1 end
            end
            assert(changed>=4 and preset.name~=previous.name)
        end
        group[#group+1]=preset
        byRole[preset.role]=group
        for _,side in ipairs({"Alliance","Horde"}) do
            local s = player(class,names[1],side)
            local p,err=G.prepareOutfit(s,G.blank(s.spec),c,preset)
            assert(p,class.." "..preset.role.." "..preset.name..": "..tostring(err))
            assert(p.role==preset.role and G.readPlan(p,class))
            local r=assert(G.evaluate(s,p,c,{},nil,true))
            assert(not r.missingStats and (r.estimate or r.totals).stamina>100)
            assert(not r.equipment[4] and not r.equipment[19])
            -- The same string must recreate each preset on another player.
            -- Different base stamina and a displaced item change the result.
            local code=assert(G.exportBuild(s,p,c,r,preset.name))
            local recipient=player(class,names[1],side)
            recipient.stats.stamina=210
            recipient.equipped[1]={key="own",slot=1,stats={stamina=11}}
            local imported,title=G.importBuild(recipient,G.blank(),c,code)
            assert(imported,title)
            assert(title==preset.name and imported.role==preset.role)
            local result=assert(G.evaluate(recipient,imported,c,{},nil,true))
            assert((result.estimate or result.totals).stamina==(r.estimate or r.totals).stamina+99)
            assert(G.exportBuild(recipient,imported,c,result,title)==code)
            assert(recipient.equipped[1].key=="own")
            local ids, quests = {},{}
            for slot=1,18 do
                if slot~=4 and not (slot==17 and r.equipment[16].twoHand) then
                    local v=assert(r.equipment[slot],class.." "..slot)
                    assert(v.key==p.preview[slot] and c.byId[v.id]==v.key and not ids[v.id])
                    assert(G.eligible(s,v) and #v.sources>0 and G.source(v,{},c,s))
                    ids[v.id]=true
                    if slot==18 then
                        assert(v.proficiency or v.relic and v.class==class)
                    end
                    for _,source in ipairs(v.sources) do
                        local id=source.questID
                        if id and (not source.faction or source.faction==side) then
                            assert(not quests[id] or quests[id]==v.id,"Conflicting quest choices "..id)
                            quests[id]=v.id
                        end
                    end
                else assert(not p.preview[slot] and not r.equipment[slot]) end
            end
        end
    end
    for _,role in ipairs(names) do
        roles=roles+1
        assert(#byRole[role]>=2 and #byRole[role]<=3)
        byRole[role]=nil
    end
    assert(not next(byRole))
end
assert(total==56 and roles==28)

local s=player("PALADIN","Retribution","Alliance")
local p=G.blank("Retribution")
local first=G.outfits.PALADIN[1]
local function rejected(reason)
    local plan,err=G.prepareOutfit(s,p,c,first)
    assert(not plan and err:find(reason,1,true),tostring(err))
    assert(not next(p.preview) and p.role=="Retribution")
end
s.proficiencies.Maces=nil
rejected("Maces")
s.proficiencies.Maces=true
s.proficiencies.Plate=false
rejected("Plate")
s.proficiencies.Plate=true
assert(not G.evaluate(s,p,c,{[13]="item:272438",[14]="item:272439"}))
assert(not G.evaluate(s,p,c,{[13]="item:272437",[14]="item:272440"}))
assert(not G.eligible(s,c.items["item:272430"]))
local a=G.action
local safe=true
G.Client={safe=function() return safe,"Paused" end,snapshot=function() return s end,
    metadata=function(item) return item.name or item.key,1,item.key end,request=function() end}
G.UI={show=function() end,hide=function() end,render=function() end}
local db=G.start(nil,{catalog=function() return c end,watch=function() end})
a("open")
local st=G.state
a("panel","builds")
a("filter","stat","crit")
a("activity","Solo")
a("goal","hit",{mode="min",value=6})
a("preview",{[1]="item:12640"})
a("save","Original")
a("panel","builds")
a("lock",1)
local original=st.p
a("preset",1)
assert(st.message:find("Unlock Head") and st.tab=="Equipment" and st.panel=="builds" and st.p==original)
a("lock",1)
local key=c.byId[272436]
c.byId[272436]=nil
a("preset",1)
assert(st.message:find("272436") and st.p==original and st.selectedBuild=="Original")
c.byId[272436]=key
a("preset",1)
assert(st.tab=="Equipment" and st.manualRole and not st.selectedBuild)
assert(st.p.activity=="Solo" and st.p.query.stat=="crit" and st.p.goals.hit.value==6)
assert(st.p.role=="Holy" and st.result.equipment[18].id==272436)
assert(st.result.equipment[16].id==275698 and st.result.equipment[17].id==19312)
assert(st.result.totals.healing>500 and not next(s.equipped))
a("undo")
assert(st.p.preview[1]=="item:12640" and not st.p.preview[2] and not st.manualRole)
assert(st.p.role=="Retribution" and st.selectedBuild=="Original")
a("preset",3)
assert(st.result.equipment[17].shield)
a("lock",17)
a("preset",5)
assert(st.message:find("Unlock") and st.p.role=="Protection" and st.result.equipment[17].shield)
a("preview",{[16]="item:19323"})
assert(st.message:find("locked") and st.result.equipment[17].shield)
a("lock",17)
a("preview",{[16]="item:19323"})
assert(st.result.equipment[16].twoHand and not st.p.preview[17])
a("undo")
assert(st.result.equipment[17].shield)
a("preset",5)
assert(st.p.role=="Retribution" and not st.p.preview[17] and st.result.equipment[16].twoHand)
a("preview",{[1]="item:250599"})
a("save","Edited")
assert(db.plans.Retribution.Edited.preview[1]=="item:250599")
a("preset",5)
assert(st.p.preview[1]=="item:12640" and st.presets[5].items[1]==12640)
a("load","Edited")
assert(st.result.equipment[1].id==250599 and st.result.equipment[18].id==272435)
assert(db.plans.Retribution.Original.preview[1]=="item:12640")
-- An implicit empty off hand belongs to the two-hander. Restoring the
-- main hand brings back the real shield in the same click.
assert(not db.plans.Retribution.Edited.worn[17])
s.equipped[17]=c.items[c.byId[G.outfits.PALADIN[3].items[16]]]
assert(s.equipped[17].shield)
a("refresh")
a("load","Edited")
assert(st.result.equipment[16].twoHand and not st.result.equipment[17])
a("remove",16)
assert(st.result.equipment[17]==s.equipped[17])
s.equipped[17]=nil
-- A locked preview shield cannot coexist with the player's actual two-hander.
s.equipped[16]=c.items["item:19323"]
a("refresh")
a("preset",3)
a("lock",17)
a("clear")
assert(st.result.equipment[17].shield and st.p.preview[16] and not st.p.preview[1])
a("remove",16)
assert(st.message:find("Unlock") and st.result.equipment[17].shield)
a("lock",17)
a("remove",16)
assert(st.result.equipment[16]==s.equipped[16] and not st.p.preview[17])
a("undo")
assert(st.result.equipment[17].shield)
local before=st.p
safe=false
a("preset",1)
assert(st.paused and st.p==before)
a("close")
