-- Mock only the host and view. Load the actual adapter, catalog and slash commands.
local G = ...
local frame = { events={} }
function CreateFrame() return frame end
function frame:RegisterEvent(event) self.events[event]=true end
function frame:RegisterUnitEvent(event,unit) assert(unit=="player") self:RegisterEvent(event) end
function frame:UnregisterAllEvents() self.events={} end
function frame:SetScript(k,fn) self[k]=fn end
local loads, renders = 0,0
C_AddOns = {LoadAddOn=function(name)
    assert(name=="Gearbrew_Catalog")
    loads=loads+1
    assert(loadfile("Gearbrew_Catalog/Data.lua"))()
end}
SlashCmdList = {}
local pageTimer
C_Timer = {NewTimer=function(delay,fn)
    assert(delay==.03 and not pageTimer,"Unexpected automatic refresh")
    pageTimer=fn
    return {Cancel=function() pageTimer=nil end}
end}
local centered=false
G.UI = {center=function() centered=true end, show=function() end,hide=function() end,
    render=function(st)
        renders=renders+1
        st.showingItems=true
        G.continuePage()
    end,pending=function() end}
WOW_PROJECT_ID=18
function GetBuildInfo() return "1.60.1","71542","Dec 16 2026",16001 end
function UnitClass() return "Paladin","PALADIN" end
function UnitLevel() return 60 end
function InCombatLockdown() return false end
function GetCritChance() return 10 end
function GetParryChance() return 5 end
function GetInventoryItemLink() return nil end
function GetInventoryItemID() return nil end
C_Item={
    IsItemDataCachedByID=function() return true end,
    GetItemInfo=function(id) return "Item", "item:"..id, 2, 30, 20, "", "", 1, "INVTYPE_HAND", 99 end
}
local hook
Enum={TooltipDataType={Item=0}}
TooltipDataProcessor={AddTooltipPostCall=function(_,fn) hook=fn end}
local function tooltip()
    return {
        lines={},
        HookScript=function(self,event,fn)
            assert(event=="OnTooltipCleared" and not self.clear)
            self.clear=fn
        end,
        ClearLines=function(self)
            self.lines={}
            if self.clear then self:clear() end
        end,
        IsOwned=function(self,owner) return self.owner==owner end,
        AddLine=function(self,text,r,g,b)
            if text=="Gearbrew" then assert(r==1 and g==.82 and b==0) end
            self.lines[#self.lines+1]=text
        end,
    }
end
GameTooltip,ShoppingTooltip1,ShoppingTooltip2=tooltip(),tooltip(),tooltip()
ItemRefTooltip=tooltip()
ItemRefTooltip.shoppingTooltips={tooltip(),tooltip()}
function GameTooltip:GetItem() return "Test","item:7348" end
assert(loadfile("Gearbrew/Bootstrap.lua"))("Gearbrew",G)
assert(frame.events.ADDON_LOADED)
frame:OnEvent("ADDON_LOADED","Other")
assert(not SlashCmdList.GEARBREW)
frame:OnEvent("ADDON_LOADED","Gearbrew")
assert(not next(frame.events))
assert(loads==0 and renders==0 and not GearbrewCatalog)
assert(SLASH_GEARBREW1=="/gearbrew" and SLASH_GEARBREW2=="/gc")
SlashCmdList.GEARBREW("")
assert(loads==1 and renders==1 and frame.events.PLAYER_REGEN_DISABLED)
assert(G.state.s.compatible and G.state.s.build=="71542" and G.state.c.build=="1.60.1.71542")
assert(G.state.c.clientBuild=="71542" and G.state.c.dataBuild=="71542" and not G.state.c.apply71427)
local updated=G.state.c.items
assert(updated["item:266151"].stats.intellect==38 and updated["item:266153"].itemLevel==72)
assert(updated["item:278486"].stats.strength==26 and not updated["item:278486"].statHints)
assert(updated["item:278222"].situations.Beasts.ap==24)
assert(updated["item:278504"].situations.Undead.spell==30)
assert(G.state.tab=="Equipment" and G.state.fit.slot==1 and not next(G.state.p.goals))
G.action("tab","Discover")
G.action("filter","stat","crit")
local slices=0
while pageTimer do
    local nextPage=pageTimer
    pageTimer=nil
    nextPage()
    slices=slices+1
    assert(slices<10)
end
assert(not G.state.ranking)
local glove
for _,row in ipairs(G.state.rows) do
    if row.item.id==7348 then glove=row end
end
assert(glove and glove.source:find("9145") and glove.result.delta.crit==1)
-- Personal notes are independent of the optional numeric hint.
local tip=GameTooltip
tip:AddLine("Other addon")
tip.owner={}
G.Widgets.itemOwner=tip.owner
hook(tip,{id=7348})
assert(#tip.lines==1)
-- A comparison can be built while the main tip is still owned by our UI.
local compare=ShoppingTooltip1
compare:AddLine("GearQuest")
hook(compare,{id=7348})
hook(compare,{id=7348})
assert(table.concat(compare.lines,"/")=="GearQuest/ /Gearbrew/Not on wishlist")
tip.owner.lines,tip.owner.wishKey={"Details"},"item:7348"
G.Widgets.redrawItem=function(t,w)
    assert(t==tip and w==tip.owner)
    t:AddLine(w.lines[1])
end
hook(tip,{id=7348})
assert(#tip.lines==1)
tip:ClearLines()
hook(tip,{id=7348})
hook(tip,{id=7348})
assert(#tip.lines==1 and tip.lines[1]=="Details")
tip:ClearLines()
G.Widgets.itemOwner,G.Widgets.redrawItem=nil,nil
tip:AddLine("Other addon")
hook(tip,{id=7348})
assert(table.concat(tip.lines,"/")=="Other addon/ /Gearbrew/Not on wishlist")
G.action("wish","item:7348")
compare:ClearLines()
hook(compare,{hyperlink="|cffff0000|Hitem:7348:123|h[Test]|h|r"})
assert(compare.lines[3]=="On wishlist")
hook(ShoppingTooltip2,{id=12345})
assert(ShoppingTooltip2.lines[3]=="Not on wishlist")
local other=ItemRefTooltip.shoppingTooltips[2]
C_Item.GetItemLinkByGUID=function(guid) assert(guid=="item-guid") return "item:7348:0" end
hook(other,{guid="item-guid",hyperlink=""})
assert(other.lines[3]=="On wishlist")
local hidden=tooltip()
hook(hidden,{id=7348})
assert(#hidden.lines==0)
hook(ItemRefTooltip,{id=99999999})
assert(#ItemRefTooltip.lines==0)
G.Widgets.itemHeading(hidden,{wishlist={readOnly=true}},"item:7348")
assert(#hidden.lines==2 and hidden.lines[2]=="Wishlist unavailable")
-- Missing, conflicting and restricted data must never label the wrong item.
tip:ClearLines()
hook(tip,{id=7349})
assert(#tip.lines==0)
local secret={}
function issecretvalue(value) return value==secret end
hook(tip,secret)
hook(tip,{id=secret})
hook(tip,{id=7348,hyperlink=secret})
hook(tip,{id=7348,guid=secret})
assert(#tip.lines==0)
issecretvalue=nil
G.action("hints")
hook(tip,{id=7348})
assert(table.concat(tip.lines,"/")==" /Gearbrew/On wishlist/+1 pp Melee crit")
hook(ItemRefTooltip,{hyperlink="item:7348:123"})
assert(#ItemRefTooltip.lines==3 and ItemRefTooltip.lines[3]=="On wishlist")
G.action("preview",{[10]=glove.item.key})
assert(G.state.result.totals.crit==11 and G.state.result.totals.parry==4)
tip:ClearLines()
hook(tip,{id=7348})
assert(table.concat(tip.lines,"/")==" /Gearbrew/On wishlist/In target build")
assert(not G.action("save","Crit"))
compare:ClearLines()
hook(compare,{id=7348})
assert(compare.lines[4]=="In target build" and compare.lines[5]:find("Saved build • Crit",1,true))
G.action("undo")
compare:ClearLines()
hook(compare,{id=7348})
assert(#compare.lines==4 and compare.lines[4]:find("Saved build • Crit",1,true))
assert(not G.action("save","Crit"))
compare:ClearLines()
hook(compare,{id=7348})
assert(#compare.lines==3 and compare.lines[3]=="On wishlist")
tip:ClearLines()
compare:ClearLines()
frame:OnEvent("PLAYER_REGEN_DISABLED")
hook(tip,{id=7348})
hook(compare,{id=7348})
assert(#tip.lines==0 and #compare.lines==0)
SlashCmdList.GEARBREW("")
assert(not next(frame.events))
hook(tip,{id=7348})
hook(compare,{id=7348})
assert(#tip.lines==0 and #compare.lines==0)
SlashCmdList.GEARBREW("")
SlashCmdList.GEARBREW("reset")
assert(centered and loads==1 and G.state.open)
SlashCmdList.GEARBREW("")
assert(not next(frame.events))

-- Exercise the real load-on-demand catalog selection on both sides of the
-- correction. Unreviewed clients still get item links, saves and previews.
local function checkBuild(version,number,interface,revision,unreviewed)
    function GetBuildInfo() return version,number,"",interface end
    GearbrewCatalog=nil
    SlashCmdList.GEARBREW("")
    local st=G.state
    assert(st.s.compatible and st.s.unreviewed==unreviewed and st.c.dataBuild==revision)
    assert(st.c.items["item:266151"].stats.intellect==(revision=="71542" and 38 or 36))
    assert(st.c.items["item:12587"].slot==1 and st.c.items["item:278222"].situations.Beasts)
    assert(st.wishlist.marked["item:7348"] and GearbrewDB.plans.General.Crit)
    G.action("preview",{[10]="item:7348"})
    assert(st.result.totals.crit==11 and not not st.result.provisional==unreviewed)
    local code=assert(G.exportBuild(st.s,st.p,st.c,st.result,"Travel"))
    local imported=assert(G.importBuild(st.s,G.blank(),st.c,code))
    assert(imported.preview[10]=="item:7348")
    if unreviewed then
        assert(not st.result.full and not next(st.hintsById))
        tip:ClearLines()
        hook(tip,{id=7348})
        assert(table.concat(tip.lines,"/")==" /Gearbrew/On wishlist/In target build")
    end
    G.action("undo")
    SlashCmdList.GEARBREW("")
    assert(not next(frame.events) and not pageTimer)
end
checkBuild("1.60.1","71091",16001,"71427",true)
checkBuild("1.60.1","71427",16001,"71427",false)
checkBuild("1.60.1","71541",16001,"71427",true)
checkBuild("1.60.1","71601",16001,"71542",true)
checkBuild("1.60.2","71567",16002,"71542",true)
checkBuild("1.60.2","72000",16002,"71542",true)
