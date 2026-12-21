-- V09, V12, V14, V18, V22–V24, V28, V34. Synthetic client, not in-game evidence.
local G = ...
local C = G.Client
local build, combat, restricted, bankOpen = "71427", false, false, false
local secret = setmetatable({}, {
    __tostring=function() error("secret string conversion") end,
    __add=function() error("secret arithmetic") end,
})
local inspected, bagReads, bankReads, requested = 0, 0, 0, 0
function issecretvalue(v) return rawequal(v, secret) end
function InCombatLockdown() return combat end
local version,interface="1.60.1",16001
function GetBuildInfo() return version, build, "", interface end
WOW_PROJECT_ID = 18
C_Secrets = {ShouldUnitStatsBeSecret=function() return restricted end}
function UnitClass() inspected=inspected+1 return "Paladin","PALADIN" end
function UnitRace() return "Human","Human" end
function UnitFactionGroup() return "Alliance" end
function UnitLevel() return 60 end
function UnitDefenseSkill() return 430, -2 end
function UnitArmor() return 322,414 end
function GetCritChance() return 0 end
function GetMeleeHaste() return 3 end
function GetRangedHaste() return 2,3 end
function GetSpellBonusDamage(i) return i*10 end
function GetSpellBonusHealing() return 70 end
function UnitSpellHaste(unit) assert(unit=="player") return 3.5 end
function GetExpertise() return 2,4,7 end
function GetManaRegen() return 6,4 end
function GetSpellPenetration() return 15 end
function UnitPowerMax(_,power) return power==1 and 100 or 500 end
function UnitPowerType() return 1, "RAGE" end
function UnitAttackSpeed() return 2.4,1.8 end
function UnitDamage() return 42.8,96.2,12.25,28.8 end
function UnitRangedDamage() return 3.2,61.2,101.4 end
function UnitResistance(_,i) return i,i+2,i+10 end
CR_HIT_MELEE, CR_HIT_RANGED, CR_HIT_SPELL = 5,6,7
function GetCombatRatingBonus(id) return id end
function GetHitModifier() return 3 end
function GetRangedHitModifier() return 6 end
function GetSpellHitModifier() return 4 end
function GetUnitSpeed() return 0, 12, 21, 14 end
C_SkillInfo = {
    GetSkillLineInfoByID=function(id)
        if id==54 then return {rank=300, name="Masses"} end
    end,
}
C_SpecializationInfo = {GetActiveSpecGroup=function() return 1 end}
C_ClassTalents = {GetActiveConfigID=function() return 11 end}
local treeSpend = {9,16,26}
C_Traits = {
    GetConfigInfo=function(config) if config==11 then return {treeIDs={88}} end end,
    GetTreeNodes=function(treeID) return treeID==88 and {123,124} end,
    GetNodeInfo=function(config, id) return {activeRank=id==123 and 3 or 0} end,
    GetGroupDisplayInfoByTreeID=function(tree)
        if tree==88 then return {{groupID=3},{groupID=4},{groupID=5}} end
    end,
    GetGroupCurrencyInfo=function()
        local result = {}
        for i,n in ipairs(treeSpend) do
            result[4-i]={traitNodeGroupID=i+2,currencyInfos={{spent=n}}}
        end
        return result
    end,
}
local equip = {[11]="|Hitem:1:0|h[Ring]|h"}
function GetInventoryItemLink(_,slot) return equip[slot] end
C_Item = {
    GetItemInfo=function(id)
        local link = tostring(id):find("item:") and id or "item:"..id
        if id == 42 then
            return "Chest","|H"..link.."|h[Chest]|h",4,62,60,"","",1,"INVTYPE_CHEST",41,1200,4,4
        end
        return "Ring","|H"..link.."|h[Ring]|h",4,62,60,"","",1,"INVTYPE_FINGER",41,500,4,0
    end,
    GetItemStats=function()
        return {ITEM_MOD_CRIT_RATING_SHORT=4, ITEM_STAT_STAMINA_SHORT=2, RESISTANCE0_NAME=30,
            ITEM_MOD_SPELL_POWER_SHORT=12, ITEM_MOD_SHADOW_DAMAGE_DONE_SHORT=42,
            ITEM_MOD_HEALTH_REGEN_SHORT=16,ITEM_MOD_HOLY_RESISTANCE_SHORT=4,RESISTANCE1_NAME=4,
            ITEM_MOD_SPELL_PENETRATION_SHORT=5}
    end,
    IsItemDataCachedByID=function(id) return id~=99 end,
    RequestLoadItemDataByID=function(id) if id==99 then requested=requested+1 end end,
}
C_PlayerInfo = {CanUseItem=function() return true end}
Enum = {BankType={Character=0}}
C_Bank = {
    CanViewBank=function() return bankOpen end,
    FetchPurchasedBankTabIDs=function() bankReads=bankReads+1 return {9} end,
}
function GetServerTime() return 1234 end
C_Container = {
    GetContainerNumSlots=function(index)
        bagReads=bagReads+1
        if index==9 then return 1 elseif index==0 then return 2 else return 0 end
    end,
    GetContainerItemInfo=function(bag,slot)
        if bag==9 then return {hyperlink="item:3:0"} end
        if slot==1 then return {hyperlink="item:1:8"} end
        return {hyperlink="item:1:9"}
    end,
}
local catalog = {items={},sourcesById={[1]={{kind="Dungeon",label="Dungeon → Boss"}}}}
local history = {}
local function snapshot(needBags, prior, dirty) return C.snapshot(catalog,prior,needBags,history,dirty) end
combat=true
assert(not snapshot(true) and inspected==0 and bagReads==0)
assert(not C.metadata({id=1}) and not C.request(99) and requested==0)
combat, restricted = false, true
assert(not snapshot(true) and inspected==0 and bagReads==0)
restricted=false
WOW_PROJECT_ID=1
assert(not snapshot(true) and inspected==0)
WOW_PROJECT_ID=18
local s=assert(snapshot(false))
local plate=assert(C.item(42))
assert(plate.armorType=="Plate" and not G.eligible({class="MAGE",level=60},plate))
assert(s.class=="PALADIN" and s.level==60 and s.spec=="Retribution")
assert(s.talents[123]==3 and s.talents[124]==nil and s.treePoints[5]==26)
assert(s.equipped[11].stats.armor==30 and s.equipped[11].stats.stamina==2)
assert(s.equipped[11].stats.shadowDamage==42 and s.equipped[11].stats.healing==12)
assert(s.proficiencies.Maces and s.proficiencies.Masses)
assert(s.stats.defense==428 and s.stats.armor==414 and s.stats.crit==0)
assert(s.stats.expertise==2 and s.stats.offHandExpertise==4 and s.stats.rangedExpertise==7)
assert(s.stats.spellDamage==20 and s.stats.shadowDamage==60)
assert(s.stats.healing==70 and s.stats.spellHaste==3.5)
assert(s.stats.haste==3 and s.stats.rangedHaste==5)
assert(s.stats.mp5==20 and s.stats.hit==8 and s.stats.spellHit==11 and s.stats.rangedHit==12)
for i,school in ipairs({"holy","fire","nature","frost","shadow","arcane"}) do
    assert(s.stats[school.."Resistance"]==10+i and s.baseResistance[school]==i)
end
assert(s.stats.resource==100 and s.stats.mana==500 and s.resource=="RAGE")
assert(s.baseMP5==30 and s.stats.spellPenetration==15)
assert(s.equipped[11].stats.holyResistance==4 and s.equipped[11].stats.spellPenetration==5)
function UnitPowerType() return 3,"ENERGY" end
function GetPowerRegen() return 10 end
assert(snapshot(false).energyRegen==10)
function UnitPowerType() return 1,"RAGE" end
assert(s.weapons.mainSpeed==2.4 and s.weapons.offSpeed==1.8 and s.weapons.rangedInterval==3.2)
assert(s.weapons.mainRange=="42–97" and s.weapons.offRange=="12–29" and s.weapons.rangedRange=="61–102")
function GetHealthRegen() return 4.5 end
assert(snapshot(false).stats.hp5==22.5)
GetHealthRegen=nil
assert(s.stats.speed==nil and s.unknown.speed and s.stats.dodge==nil)
assert(s.equipped[11].sources[1].kind=="Dungeon")
assert(s.equipped[11].stats.critRating==4 and not s.equipped[11].stats.crit)
assert(s.equipped[11].stats.hp5==16 and not s.stats.hp5)
assert(not s.conversions.critRating and bagReads==0 and bankReads==0)
local rated = {key="rated", slot=11, stats={critRating=14}}
local result = assert(G.evaluate(s, G.blank(), {items={rated=rated}}, {[11]="rated"}))
assert(result.unknown.crit and not result.totals.crit)
local base = {items={base={stats={hit=4},situations={Beasts={ap=18}}}},byId={[1]="base"}}
local enchanted = C.item("item:1:8",nil,base)
assert(enchanted.enchant=="enchant:8" and enchanted.unresolved and not enchanted.catalogKey and not enchanted.stats.hit)
local plain = C.item("item:1:0:::::::60",nil,base)
assert(plain.catalogKey=="base" and plain.stats.hit==4)
assert(plain.situations.Beasts.ap==18 and enchanted.situations.Beasts.ap==18)
assert(not C.item("item:1:0:123",nil,base).situations)
local item,reason=C.item(99)
assert(not item and reason=="Uncached item" and requested==0)
assert(C.request(99) and requested==1)
assert(not C.request(1) and requested==1)
local name,icon,link=C.metadata(s.equipped[11])
assert(name=="Ring" and icon==41 and link==equip[11])
C_Spell={GetSpellName=function() return "Recipe name" end}
assert(C.source({recipeID=1,label="Profession → #1"})=="Profession → Recipe name")
C_Traits.GetStagedChanges=function() return {1} end
assert(not snapshot(false).spec)
C_Traits.GetStagedChanges=nil
treeSpend={20,20,11}
s=assert(snapshot(true))
assert(not s.spec and bagReads==5 and bankReads==0)
local copies={}
for key, v in pairs(s.owned) do
    assert(v.key==key and not copies[v.copy])
    copies[v.copy]=true
end
local n=0
for _ in pairs(copies) do n=n+1 end
assert(n==3 and not history.seen)
bankOpen=true
s=assert(snapshot(true, s, {BANKFRAME_OPENED=true}))
assert(#history.seen==1 and bankReads==1)
local seenKey="owned:"..history.seen[1].copy
assert(s.owned[seenKey].owned=="bank")
snapshot(true,s,{COMBAT_RATING_UPDATE=true})
assert(bankReads==1)
bankOpen=false
s=assert(snapshot(true,s,{BANKFRAME_CLOSED=true}))
assert(s.owned[seenKey].owned=="lastSeen" and s.owned[seenKey].lastSeen==1234)
assert(bankReads==1)
history={}
assert(not snapshot(true).owned[seenKey])
-- I3, A1–A5, V13–V14, V22–V24. Opening the sheet may check IDs.
-- It never turns an ID hint or an old bank record into a usable copy.
do
    local badgeHistory={}
    local view={items={},byId={[3]="item:3",[4]="item:4"}}
    local ids,details=0,0
    local old=C_Container.GetContainerItemInfo
    local backpack,stored=3,3
    C_Container.GetContainerItemInfo=function() details=details+1 end
    C_Container.GetContainerItemID=function(bag,slot)
        ids=ids+1
        if bag==9 then return stored end
        if bag==0 and slot==1 then return backpack end
    end
    local function readBadges(prior,dirty)
        return C.snapshot(view,prior,false,badgeHistory,dirty,true)
    end
    local a=assert(readBadges())
    assert(a.locations[3]=="bags" and not a.bagsRead and ids==2 and details==0)
    assert(a.equipped[11].itemLevel==62 and a.equipped[11].level==60)
    assert(not G.source({id=3},{ownedOnly=true},view,a))
    bankOpen=true
    a=assert(readBadges(a,{BANKFRAME_OPENED=true}))
    assert(a.locations[3]=="both" and ids==5 and #badgeHistory.seen==1)
    assert(badgeHistory.seen[1].id==3 and not badgeHistory.seen[1].ref)
    a=assert(readBadges(a,{COMBAT_RATING_UPDATE=true}))
    assert(ids==5 and details==0 and a.locations[3]=="both")
    backpack=4
    a=assert(readBadges(a,{BAG_UPDATE_DELAYED=true}))
    assert(a.locations[3]=="bank" and a.locations[4]=="bags")
    bankOpen=false
    a=assert(readBadges(a,{BANKFRAME_CLOSED=true}))
    assert(a.locations[3]==1234 and a.locations[4]=="bags" and not a.owned["item:3"])
    bankOpen=true
    local lookup=C_Container.GetContainerItemID
    C_Container.GetContainerItemID=function(bag,slot)
        if bag==9 then error("Bank tab unavailable") end
        return lookup(bag,slot)
    end
    assert(C.locations(view,badgeHistory)[3]==1234 and #badgeHistory.seen==1)
    C_Container.GetContainerItemID=lookup
    bankOpen,stored=true,nil
    a=assert(readBadges(a,{BANKFRAME_OPENED=true}))
    assert(not a.locations[3] and #badgeHistory.seen==0)
    local before=ids
    combat=true
    assert(not readBadges() and ids==before)
    combat,bankOpen=false,false
    backpack=secret
    assert(not readBadges() and details==0)
    C_Container.GetContainerItemID=nil
    C_Container.GetContainerItemInfo=old
    a=assert(readBadges())
    assert(a.locations[1]=="bags")
    assert(C.localizedName({id=42})=="Chest")
    assert(not C.localizedName({id=99}) and requested==1)
end
-- Client compatibility and the provenance of the catalog are independent.
-- Another build in the same API family keeps the live sheet and catalog.
build=71542
local patch=assert(snapshot(false))
assert(patch.compatible and not patch.unreviewed and not patch.unknown.hit and patch.stats.hit==8)
assert(C.item(1,nil,catalog).sources[1].label=="Dungeon → Boss")
build="99999"
local future=assert(snapshot(false))
assert(future.compatible and future.unreviewed and not future.unknown.hit and future.stats.hit==8)
assert(C.item(1,nil,catalog).sources[1].label=="Dungeon → Boss")
assert(future.movement.observed and future.unknown.speed and not future.stats.speed)
version,interface="1.60.2",16002
assert(snapshot(false).unreviewed)
combat=true
assert(not snapshot(true))
combat,restricted=false,true
assert(not snapshot(true))
restricted=false
interface=11507
assert(not snapshot(false))
version,interface="2.0.0",16001
future=assert(snapshot(false))
assert(future.compatible==false and future.unknown.hit and future.warning:find("99999"))
local trial=G.evaluate(future,G.blank(),catalog,{},nil,true)
local current,preview,delta=G.displayStat(future,trial,"hit")
assert(current==8 and not preview and not delta and not trial.full and not trial.estimate)
assert(#C.item(1,nil,catalog).sources==0)
version,build="1.60.1","71427"
local old = UnitDefenseSkill
function UnitDefenseSkill() return 380, secret end
assert(not snapshot(true))
UnitDefenseSkill=old
equip[11]=secret
assert(not snapshot(true))
equip[11]="item:1:0"
C_Container.GetContainerItemInfo=function() return {itemID=secret} end
assert(not snapshot(true))
C_Item.GetItemStats=function() return {ITEM_STAT_CRIT_RATING_SHORT=secret} end
assert(not snapshot(false))
C_Item.GetItemStats=function() return nil end
assert(snapshot(false).equipped[11].unresolved)
function UnitLevel() return 59 end
assert(not snapshot(false))
function UnitLevel() return 60 end
function UnitClass() return "Druide","DRUID" end
treeSpend={0,50,1}
assert(snapshot(false).spec==nil)
treeSpend={0,1,50}
assert(snapshot(false).spec=="Restoration")
C_Item.GetItemUniquenessByID=function() return false, "Joint group", 1, 4 end
assert(C.item(1).unique=="group:4")
C_Item.GetItemUniquenessByID=function() return true end
assert(C.item(1).unique=="unique:1")
C_Secrets.ShouldUnitStatsBeSecret=function() error("restricted") end
assert(not snapshot(false))
C_Secrets.ShouldUnitStatsBeSecret=function() return false end
C_Secrets.ShouldUnitPowerMaxBeSecret=function() return secret end
assert(not snapshot(false))

-- A3–A5, R2–R4. Corroborate individual factors with native observations.
C_Secrets.ShouldUnitPowerMaxBeSecret = nil
equip={}
function UnitClass() return "Paladin","PALADIN" end
CR_CRIT_MELEE,CR_CRIT_RANGED,CR_CRIT_SPELL=9,10,11
CR_HASTE_MELEE,CR_HASTE_RANGED,CR_HASTE_SPELL=18,19,20
CR_PARRY,CR_BLOCK,CR_DODGE,CR_DEFENSE_SKILL,CR_EXPERTISE=4,8,3,2,24
local denominators = {[2]=1,[3]=12,[4]=15,[5]=10,[6]=10,[7]=10,[8]=5,[9]=14,[10]=14,
    [11]=14,[18]=10,[19]=10,[20]=10,[24]=10}
function GetCombatRating(id) return denominators[id]*2 end
function GetCombatRatingBonus(id) return 2 end
function GetSpellCritChance() return 21 end
function GetRangedCritChance() return 10 end
local instance="raid"
function GetInstanceInfo() return "Zone",instance end
local sheet=assert(snapshot(false))
assert(sheet.activity=="Raid" and sheet.conversions.critRating.perPoint==1/14)
assert(sheet.conversions.spellHasteRating.perPoint==0.1 and sheet.conversions.rangedHasteRating.perPoint==0.1)
assert(sheet.conversions.offHandHitRating.perPoint==0.1 and sheet.conversions.expertiseRating.perPoint==0.1)
assert(sheet.conversions.dodgeRating.perPoint==1/12 and sheet.conversions.defenseRating.perPoint==1)
assert(sheet.conversions.parryRating.perPoint==1/15 and sheet.conversions.blockRating.perPoint==1/5)
local delta=assert(G.evaluate(sheet,G.blank(),{items={rated=rated}}, {[11]="rated"}))
assert(delta.delta.crit==1 and delta.totals.crit==1 and delta.totals.spellCrit==22 and delta.totals.rangedCrit==11)
function GetCombatRatingBonus(id) return id==9 and 3 or 2 end
sheet=assert(snapshot(false))
assert(not sheet.conversions.critRating and sheet.conversions.hitRating)
function GetCombatRating(id) return 0 end
function GetCombatRatingBonus(id) return 0 end
assert(not next(snapshot(false).conversions))
function GetCombatRatingBonusForCombatRatingValue(id,value) return value/denominators[id] end
assert(snapshot(false).conversions.critRating.perPoint==1/14)
function GetCombatRatingBonusForCombatRatingValue(id,value) return value==14 and 1 or 0 end
assert(not snapshot(false).conversions.critRating)
function GetCombatRatingBonusForCombatRatingValue() return secret end
assert(not snapshot(false))
GetCombatRatingBonusForCombatRatingValue=nil
instance="pvp"
assert(snapshot(false).activity=="Battlegrounds")
instance="party"
assert(snapshot(false).activity=="Dungeon")

-- A4, V09/V33/V34/V39. Synthetic unit speed and effect data. Observed
-- speed does not establish a permanent bonus.
instance="none"
BASE_MOVEMENT_SPEED=7
local current, run=7,7
local mounted, form, aura=false,0,nil
function GetUnitSpeed() return current,run,21,10 end
function IsMounted() return mounted end
function UnitOnTaxi() return false end
function UnitInVehicle() return false end
function UnitIsDeadOrGhost() return false end
function IsSwimming() return false end
function IsFlying() return false end
function GetShapeshiftForm() return form end
local checks=0
C_Secrets.ShouldUnitAuraIndexBeSecret=function() return false end
C_UnitAuras={GetAuraDataByIndex=function(_, index) checks=checks+1; return aura end}
sheet=assert(snapshot(false))
assert(sheet.stats.speed==100 and sheet.movement.observed==100 and checks==2 and not sheet.sheetWarning)
current=0
sheet=assert(snapshot(false))
assert(sheet.unknown.speed and checks==4 and sheet.movement.observed==100 and sheet.movement.onFoot)
-- Stationary, walking slowly, boosted or slowed. The second return is
-- authoritative for the snapshot, including before PaperDollFrame loads.
BASE_MOVEMENT_SPEED=nil
for _,pct in ipairs({75,95.25,100,105,117.5}) do
    run=pct*7/100
    sheet=assert(snapshot(false))
    local start,preview,change=G.displayStat(sheet,G.evaluate(sheet,G.blank(),catalog,{}),"speed")
    assert(math.abs(start-pct)<1e-8 and preview==start and change==0 and sheet.unknown.speed)
end
current,run=2,8
BASE_MOVEMENT_SPEED=8
assert(snapshot(false).movement.observed==100)
BASE_MOVEMENT_SPEED=7
run=0
sheet=assert(snapshot(false))
assert(sheet.movement.observed==0 and not sheet.movement.onFoot and sheet.unknown.speed)
for _,invalid in ipairs({-1,math.huge,0/0}) do
    run=invalid
    assert(not snapshot(false).movement.observed)
end
current,run=10.5,10.5
sheet=assert(snapshot(false))
assert(sheet.unknown.speed and sheet.movement.observed==150 and not sheet.stats.speed)
current,run=7,7
mounted=true
sheet=assert(snapshot(false))
assert(sheet.unknown.speed and sheet.movement.offFoot and not sheet.movement.onFoot)
mounted,form=false,1
assert(snapshot(false).unknown.speed)
form,aura=0,{name="Sprint"}
sheet=assert(snapshot(false))
assert(sheet.unknown.speed and sheet.sheetWarning and sheet.stats.hit)
aura=nil
C_Secrets.ShouldUnitAuraIndexBeSecret=function() return true end
checks=0
sheet=assert(snapshot(false))
assert(sheet.unknown.speed and sheet.sheetWarning and checks==0)
C_Secrets.ShouldUnitAuraIndexBeSecret=function() return false end
current,run=7.56,7.56
assert(snapshot(false).unknown.speed)
function GetUnitSpeed() return current,secret end
assert(not snapshot(false))
function GetUnitSpeed() return current,run end

-- I3, I6, I8. Verify that the original link stays intact and that a
-- known enchant contributes once, independently from the base item.
local rawLink
local ids={
    [51]={"INVTYPE_FEET",4,1},
    [52]={"INVTYPE_WEAPONOFFHAND",2,7},
    [53]={"INVTYPE_2HWEAPON",2,1},
    [54]={"INVTYPE_NECK",4,0},
    [55]={"INVTYPE_CHEST",4,3,30},
}
C_Item.GetItemInfo=function(item)
    local ref = type(item)=="number" and "item:"..item or item
    local id = tonumber(ref:match("item:(%d+)"))
    local info=ids[id]
    return "Wearable","|H"..ref.."|h[Wearable]|h",2,50,48,"","",1,info[1],20,200,info[2],info[3],0,1,info[4]
end
C_Item.GetItemStats=function(link)
    rawLink=link
    return {ITEM_MOD_STRENGTH_SHORT=link:find("item:54:925") and 9 or 4}
end
C_Item.GetItemUniquenessByID=function() return false,"Shared group",2,30 end
C_Item.GetItemSetInfo=function(id) return "Set "..id end
catalog.sets={["set:30"]={{count=2,stats={strength=1}}}}
catalog.items["enchant:400"]={key="enchant:400",slot=8,kind="enchant",stats={speed=8},
    speedMeaning="permanentOnFoot"}
catalog.items["enchant:925:2"]={key="enchant:925:2",slot=2,kind="enchant",stats={strength=5}}
equip[8]="|Hitem:51:400|h[Wearable]|h"
sheet=assert(snapshot(false))
assert(sheet.equipped[8].enchant=="enchant:400" and not sheet.equipped[8].includesEnchant)
assert(sheet.equipped[8].link==equip[8] and sheet.stats.speed==108)
equip[5]="item:55:0"
assert(snapshot(false).stats.speed==108)
catalog.sets["set:30"][1].count=1
catalog.sets["set:30"][1].unknown={speed=true}
assert(snapshot(false).unknown.speed)
equip[5]=nil
function UnitOnTaxi() error("unavailable") end
assert(snapshot(false).unknown.speed)
function UnitOnTaxi() return false end
catalog.items["enchant:400"].unknown={speed=true}
assert(snapshot(false).unknown.speed)
-- The exact string can normalize an empty enchant field. No other variant
-- field may change. The old printed bonus is subtracted only once.
local fullInfo=C_Item.GetItemInfo
local wrongSuffix=false
C_Item.GetItemInfo=function(ref)
    if ref=="item:51:0:::::-12" then
        return fullInfo(wrongSuffix and "item:51::::::-15" or "item:51::::::-12")
    end
    return fullInfo(ref)
end
equip[8]="item:51:400:::::-12"
catalog.items["enchant:911"]={key="enchant:911",slot=8,kind="enchant",stats={speed=4},
    speedMeaning="permanentOnFoot",unknown={speed=true}}
catalog.items.plain={key="plain",slot=8,stats={}}
sheet=assert(snapshot(false))
assert(not sheet.equipped[8].includesEnchant)
do
    local sender=sheet.equipped[8]
    assert(sender.variant and sender.suffix=="-12")
    local target={class="PALADIN",level=60,stats={},equipped={},owned={}}
    local catalogCopy=G.copy(catalog)
    catalogCopy.byId={}
    local code=assert(G.exportBuild(target,G.blank("Holy"),catalogCopy,{equipment={[8]=sender}},"From boots"))
    assert(code:find("51~-12.400",1,true))
    local p=assert(G.importBuild(target,G.blank(),catalogCopy,code))
    local boots=assert(G.evaluate(target,p,catalogCopy,{})).equipment[8]
    assert(boots.suffix=="-12" and boots.enchant=="enchant:400" and not boots.owned)
    wrongSuffix=true
    assert(not G.importBuild(target,G.blank(),catalogCopy,code))
    wrongSuffix=false
end
local change=assert(G.evaluate(sheet,G.blank(),catalog,{[8]="enchant:911"}))
assert(change.groundDelta==-4 and not change.totals.speed)
wrongSuffix=true
sheet=assert(snapshot(false))
assert(sheet.equipped[8].includesEnchant)
assert(not G.evaluate(sheet,G.blank(),catalog,{[8]="enchant:911"}))
assert(G.evaluate(sheet,G.blank(),catalog,{[8]="plain"}).groundDelta==-8)
C_Item.GetItemInfo=fullInfo
equip[8]="|Hitem:51:400|h[Wearable]|h"
catalog.byId={[54]="neck"}
catalog.items.neck={stats={spirit=3},unknown={hit=true}}
local neck=assert(C.item("item:54:925",nil,catalog))
assert(neck.stats.spirit==3 and neck.unknown.hit and not neck.catalogKey)
assert(neck.enchant=="enchant:925:2" and not neck.unresolved)
assert(neck.link:find("item:54:925") and neck.stats.strength==4 and rawLink:find("item:54:0"))
local different=assert(C.item("item:54:925:1",nil,catalog))
assert(not different.stats.spirit and not different.unknown.hit)
local off=assert(C.item(52))
assert(off.requiresDualWield and off.proficiency=="Swords")
local axe=assert(C.item(53))
assert(axe.twoHand and axe.proficiency=="Two-Handed Axes")
local chest=assert(C.item(55,nil,catalog))
assert(chest.set=="set:30" and chest.setName=="Set 30" and not chest.unresolved)
assert(chest.unique=="group:30" and chest.uniqueLimit==2)
Enum.ItemEnchantType={Temporary=2,Imbue=3}
C_Item.GetWeaponEnchantInfo=function() return {{enchantType=2,hasEnchant=true,enchantID=48}} end
equip[16]="item:53:0"
sheet=assert(snapshot(false))
assert(sheet.equipped[16].conditionals[1].kind=="temporary" and sheet.equipped[16].unresolved)
C_Item.GetWeaponEnchantInfo=function() return {} end
assert(not snapshot(false,sheet,{WEAPON_ENCHANT_CHANGED=true}).equipped[16].unresolved)
C_Spell.GetSpellTexture=function(id) return 123 end
C_Spell.GetSpellLink=function(id) return "|Hspell:"..id.."|h[Recipe]|h" end
local spellName,spellIcon,spellLink=C.metadata({kind="enchant",spellID=42,id=42})
assert(spellName=="Recipe name" and spellIcon==123 and spellLink:find("spell:42"))

-- U4, I2, I3, P2, V28. Icon availability is independent of the full item
-- cache. Even a visible uncached icon cannot stand in for a verified link.
local calls, initialRequests = 0, requested
C_Item.GetItemInfo=function(id)
    calls=calls+1
    return "Gloves","item:7348",2,25,20,"","",1,"INVTYPE_HAND",0
end
C_Item.GetItemIconByID=function(id)
    calls=calls+1
    if id==99 then return 620 end
    return 134400
end
C_Item.GetItemInfoInstant=function(id)
    calls=calls+1
    return id,nil,nil,"INVTYPE_HAND",910
end
name,icon,link=C.metadata({id=99})
assert(not name and icon==620 and not link and calls==1)
name,icon,link=C.metadata({id=7348})
assert(name=="Gloves" and icon==910 and link=="item:7348" and calls==4)
local variant={id=7348,owned="bags",name="Gloves",icon=702,link="item:7348:5"}
name,icon,link=C.metadata(variant)
assert(name=="Gloves" and icon==702 and link==variant.link and calls==4)
C_Item.GetItemIconByID=nil
assert(select(2,C.metadata({id=99}))==910)
C_Item.GetItemInfoInstant=function() return 100,nil,nil,"INVTYPE_FINGER",910 end
assert(not select(2,C.metadata({id=99})))
C_Item.GetItemInfoInstant=function() return 99,nil,nil,"INVTYPE_FINGER",0 end
equip={[12]="item:99:0"}
function GetInventoryItemTexture(unit,slot)
    if unit=="player" and slot==12 then return 919 end
end
local worn=assert(snapshot(false)).equipped[12]
assert(worn.unresolved and worn.icon==919 and select(2,C.metadata(worn))==919)
assert(requested==initialRequests)
function GetInventoryItemTexture() return secret end
assert(not snapshot(false))
C_Item.GetItemInfoInstant=function() return 99,secret,nil,"INVTYPE_FINGER",111 end
name,icon,link=C.metadata({id=99})
assert(not name and not icon and not link)

-- A recipe's spell must never fall through to an unrelated item of the
-- same numeric ID, even when a spell API is missing.
local recipe={kind="enchant",spellID=42,id=42,link="item:42"}
C_Spell={GetSpellTexture=function() return 0,651 end}
name,icon,link=C.metadata(recipe)
assert(not name and icon==651 and not link)
C_Spell.GetSpellTexture=function() return "Interface/Icons/Spell" end
name,icon,link=C.metadata(recipe)
assert(not name and icon=="Interface/Icons/Spell" and not link)
recipe.link="spell:42"
C_Spell.GetSpellTexture=nil
C_Spell.GetSpellInfo=function() return {name="Enchant",iconID=888} end
name,icon,link=C.metadata(recipe)
assert(name=="Enchant" and icon==888 and link=="spell:42")
C_Spell.GetSpellInfo=function() return {name="Enchant",iconID=secret} end
name,icon,link=C.metadata(recipe)
assert(not name and not icon and not link)

-- U4, A1–A5, V23–V24. Exercise both Camelot slot APIs and the same
-- class-specific relic treatment as the client character sheet.
local portrait={}
assert(not C.slotTexture(1) and not C.portrait(portrait))
C_PaperDollInfo={GetInventorySlotInfoForInvSlot=function(slot)
    return slot,1000+slot,slot==18
end}
for slot=1,#G.slots do assert(C.slotTexture(slot)==1000+slot) end
assert(not C.slotTexture(0) and not C.slotTexture(20))
function UnitHasRelicSlot(unit) return unit=="player" end
assert(C.slotTexture(18):find("Slot-Relic",1,true))
C_PaperDollInfo.GetInventorySlotInfoForInvSlot=nil
C_PaperDollInfo.GetInventorySlotInfo=function(key)
    if key=="Finger1Slot" then return 12,88 end
    if key=="SecondaryHandSlot" then return 17,99 end
    return 12,200
end
assert(C.slotTexture(12)==88 and C.slotTexture(17)==99 and not C.slotTexture(11))
C_PaperDollInfo.GetInventorySlotInfo=function() return 12,secret end
assert(not C.slotTexture(12))
function SetPortraitTexture() error("blocked") end
assert(not C.portrait(portrait))
function SetPortraitTexture(target,unit) target.unit=unit end
assert(C.portrait(portrait)==true and portrait.unit=="player")
portrait.unit=nil
C_PaperDollInfo.GetInventorySlotInfo=function() calls=calls+1 return 8,982 end
C_Item.GetItemIconByID=function() calls=calls+1 return 122 end
C_Secrets.ShouldUnitStatsBeSecret=function() return restricted end
local before=calls
for i=1,2 do
    combat,restricted=i==1,i==2
    name,icon,link=C.metadata({id=99})
    assert(not name and not icon and not link)
    assert(not C.portrait(portrait) and not C.slotTexture(8))
end
assert(calls==before and not portrait.unit)

-- R1–R4, V09, V23–24. Show attribute projections once per selected outfit.
-- They never count toward goal completion, even when they cross a threshold.
combat,restricted=false,false
local sample={class="PALADIN",level=60,build=build,compatible=true,owned={},
    equipped={[17]={shield=true,slot=17,key="guard",stats={}}},
    stats={health=1000,mana=500,armor=200,stamina=19,intellect=21,agility=30,strength=39,
        crit=3,rangedCrit=4,spellCrit=6,attackPower=100,rangedPower=80,blockValue=14,dodge=2}}
local piece={key="hat",slot=1,stats={health=5,stamina=3,intellect=2,agility=5,strength=3,armor=12,attackPower=4}}
local plan=G.blank()
plan.goals.health={mode="min",value=1010}
local items={items={hat=piece}}
local normal=assert(G.evaluate(sample,plan,items,{[1]="hat"}))
assert(not normal.direct and not normal.full and not C.project(sample,normal))
local r=assert(G.evaluate(sample,plan,items,{[1]="hat"},nil,true))
STAMINA_BREAK,INTELLECT_BREAK,MANA_PER_INTELLECT=20,20,15
local projections=0
function UnitHPPerStamina(unit) assert(unit=="player") projections=projections+1 return 10 end
function GetAttackPowerForStat(index,value) return index==1 and value*2 or 0 end
function GetRangedAttackPowerForStat(index,value) assert(index==2) return value end
function GetCritChanceFromStat(index,value) assert(index==2) return value/2000 end
function GetSpellCritChanceFromStat(index,value) assert(index==4) return value/5000 end
local displayed=assert(C.project(sample,r))
assert(displayed.health==1026 and displayed.mana==530 and displayed.armor==222)
assert(displayed.attackPower==110 and displayed.rangedPower==85 and displayed.blockValue==15)
assert(displayed.crit==3.25 and displayed.rangedCrit==4.25 and math.abs(displayed.spellCrit-6.04)<1e-8)
assert(not displayed.dodge and not r.full and r.unknown.health and not r.totals.health and not r.delta.health)
assert(r.totals.stamina==22 and sample.stats.stamina==19)
restricted=true
assert(not C.project(sample,r) and projections==1)
restricted=false
function UnitHPPerStamina() return secret end
assert(not C.project(sample,r))
UnitHPPerStamina=nil
assert(not C.project(sample,r).health)
sample.compatible=false
assert(not C.project(sample,r))

-- An item can supply its stat table for an exact string while returning
-- nothing for its decorated hyperlink. Preserve enchant and variant fields.
local ref="item:7348:998:22:0:0:0:-65:321:60"
C_Item.GetItemInfo=function(input)
    assert(input==ref)
    return "Gloves","|H"..ref.."|h[Gloves]|h",2,25,20,"","",1,"INVTYPE_HAND",122
end
local seen={}
C_Item.GetItemStats=function(link)
    seen[#seen+1]=link
    if link==ref then return {ITEM_MOD_STAMINA_SHORT=7} end
end
local gloves=assert(C.item(ref))
assert(#seen==2 and seen[2]==ref and gloves.stats.stamina==7 and not gloves.waitingStats)
assert(gloves.includesEnchant and gloves.unresolved)
C_Item.GetItemStats=function() return {ITEM_MOD_STAMINA_SHORT=secret} end
assert(not C.item(ref))
