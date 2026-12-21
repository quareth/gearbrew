-- Mocked native widget interactions. Exercise the real controller and UI together.
local G = ...
local originalClient = G.copy(G.Client)
local widgets, links, tips, class = {},0,{}, "PALADIN"
local methods = {}
local mt={__index=methods}
function CreateFrame(kind,name,parent,template)
    local w = setmetatable({kind=kind,template=template,scripts={},parent=parent,shown=true,enabled=true},mt)
    widgets[#widgets+1] = w
    if name then _G[name]=w end
    assert(template~="UIPanelButtonNoTooltipTemplate" and template~="UIPanelCloseButton" and
        template~="InputBoxTemplate","Unexpected dark control")
    return w
end
for _,k in ipairs({"SetBackdrop","SetBackdropColor","SetAutoFocus","SetMaxLetters","SetFontObject",
    "SetFrameStrata","SetClampedToScreen","RegisterForClicks","SetMovable","RegisterForDrag","EnableMouseWheel","EnableMouse","SetHighlightTexture",
    "SetOrientation","SetThumbTexture","SetObeyStepOnDrag","SetAllPoints","SetFrameLevel","SetColorTexture",
    "SetTexture","SetWordWrap","SetJustifyH","SetTextColor","SetScale","SetMinMaxValues","SetValueStep",
    "SetShadowOffset","ClearAllPoints","SetTexCoord","StartMoving","StopMovingOrSizing"}) do methods[k]=function() end end
function methods:SetFocus() self.focused=true end
function methods:HighlightText() self.highlighted=self.txt end
function methods:CreateMaskTexture() return setmetatable({},mt) end
function methods:AddMaskTexture(mask) self.mask=mask end
function methods:CreateTexture() return CreateFrame("Texture",nil,self) end
function methods:CreateFontString(_,_,font) return CreateFrame("FontString",nil,self,font) end
function methods:SetFontObject(font) self.template=font end
function methods:SetTextInsets(left,right) self.pad=left+right end
function methods:SetTextColor(r,g,b) self.color={r,g,b} end
function methods:SetTexCoord(...) self.uv={...} end
function methods:SetColorTexture(...) self.fill={...} end
function methods:IsMouseOver() return true end
function methods:SetPoint(_,x,y) self.x,self.y=x,y end
function methods:SetSize(w,h) self.w,self.h=w,h end
function methods:GetHeight() return self.h end
function methods:GetWidth() return self.w end
function methods:SetWidth(n) self.w=n end
function methods:IsTruncated() return self.txt and #self.txt*7 > self.w end
function methods:GetFontString()
    if not self.font then self.font=setmetatable({kind="FontString"},mt) end
    self.font.txt=self.txt
    return self.font
end
function methods:SetTexture(v) self.texture=v end
function methods:SetVertexColor(r,g,b) self.tint={r,g,b} end
function methods:SetDesaturated(on) self.desaturated=on end
function methods:SetDrawLayer() end
function methods:SetAlpha(v) self.alpha=v end
function methods:SetAtlas(v) self.atlas=v end
function methods:SetScale(f) self.scale=f end
function methods:GetFrameLevel() return 1 end
function methods:SetScript(k,fn) self.scripts[k]=fn end
function methods:fire(k,...) if self.scripts[k] then self.scripts[k](self,...) end end
function methods:SetText(v) self.txt=v self:fire("OnTextChanged") end
function methods:GetText() return self.txt or "" end
function methods:HasFocus() return self.focused end
function methods:ClearFocus() self.focused=false end
function methods:Enable() self.enabled=true end
function methods:Disable() self.enabled=false end
function methods:SetValue(v) self.value=v self:fire("OnValueChanged",v) end
function methods:Hide() if self.shown then self.shown=false self:fire("OnHide") end end
function methods:Show() self.shown=true end
function methods:SetShown(v) self.shown=v end
function methods:IsShown() return self.shown end
function methods:visible() return self.shown and (not self.parent or self.parent:visible()) end
function methods:press(button)
    assert(self.enabled and self:visible(),self.txt or "Unavailable widget")
    self:fire("OnClick",button or "LeftButton")
end
UIParent=CreateFrame("Frame")
GameFontHighlight,Fancy14Font,Fancy16Font="GameFontHighlight","Fancy14Font","Fancy16Font"
GameFontHighlightSmall="GameFontHighlightSmall"
UIParent:SetSize(1024,768)
CLASS_ICON_TCOORDS={PALADIN={0,1,0,1}}
RAID_CLASS_COLORS={PALADIN={r=.96,g=.55,b=.73}}
UISpecialFrames={}
GameTooltip = {
    SetOwner=function(self,w) self.owner=w self.wish=nil tips={} end,
    IsOwned=function(self,w) return self.owner==w end,
    SetHyperlink=function(self,value) self.link=value links=links+1 end,
    AddLine=function(self,v,r,g,b)
        if v=="Gearbrew" then assert(r==1 and g==.82 and b==0 and not self.wish) end
        if v=="On wishlist" or v=="Not on wishlist" then
            assert(tips[#tips]=="Gearbrew")
            assert(v=="On wishlist" and g>r or v~="On wishlist" and r==g and r==b)
            self.wish=v
        end
        tips[#tips+1]=v
    end,
    Hide=function(self) self.owner=nil end, Show=function() end,
}
local modified = false
function HandleModifiedItemClick() return modified end
function IsModifiedClick() return false end
local function find(kind,value,exact)
    for _,w in ipairs(widgets) do
        local title = w.txt or w.title and w.title.txt
        if w.kind==kind and w:visible() and (not value or title==value or not exact and title and title:find(value,1,true)) then
            return w
        end
    end
end
local function press(value)
    local w=assert(find("Button",value),"Missing button "..value)
    w:press()
end
local function has(value)
    return assert(find("FontString",value),"Missing label "..value)
end
local item={key="boots",slot=8,quality=3,name="Boots",stats={speed=6,crit=2,hit=-1},sources={{kind="Dungeon",label="Dungeon clue"},{kind="Raid",label="Excluded raid"}},
    link="item:1",id=1,armorType="Cloth",conditionals={{kind="sprint",stat="speed",value=30}}}
local ring={key="ring",slot=11,name="Signet",stats={hit=1},id=2,link="item:2"}
local catalog={items={boots=item,ring=ring},count=2,index={all={"boots","ring"},stat={speed={"boots"},crit={"boots"},hit={"boots","ring"}},effect={},slot={[8]={"boots"},[11]={"ring"},[12]={"ring"}}}}
local s={class=class,className="Paladin",race="Human",spec="Retribution",level=60,stats={crit=10,hit=7,speed=100},owned={},equipped={}}
function DressUpTexturePath(race) return "Art-"..race end
local safe = true
G.Client.safe=function() return safe,"Blocked" end
G.Client.snapshot=function() return s end
local metadataReads,slotReads,portraitReads=0,0,0
local function statRow(key)
    for _,w in ipairs(widgets) do
        if w:visible() and w.before and w.key==key then return w end
    end
    error("Missing stat "..key)
end
local function gearSlot(slot)
    for _,w in ipairs(widgets) do
        if w.kind=="Button" and w.slot==slot and w:visible() then return w end
    end
end
ITEM_QUALITY_COLORS={[3]={r=0,g=.44,b=.87}}
G.Client.metadata=function(v)
    assert(safe)
    metadataReads=metadataReads+1
    return v.name,1000+v.id,v.link
end
G.Client.portrait=function(w)
    assert(safe)
    portraitReads=portraitReads+1
    w:SetTexture("player")
    return true
end
G.Client.slotTexture=function(slot)
    assert(safe)
    slotReads=slotReads+1
    return 2000+slot
end
G.Client.source=function(route) return route.label end
local timers={}
local watches={}
local savedData=G.start(nil,{
    catalog=function() return catalog end,
    watch=function(active) watches[#watches+1]=active end,
    after=function(_,fn)
        local handle={run=fn,Cancel=function(self) self.cancelled=true end}
        timers[#timers+1]=handle
        return handle
    end,
})
G.action("open")
assert(GearbrewWindow:IsShown() and #UISpecialFrames==1)
assert(G.state.tab=="Equipment" and gearSlot(1).focus:visible() and portraitReads==1 and slotReads==19)
has("Resistances")
-- U4–U5, V28. Native trim stays separate from the item and portrait art.
assert(GearbrewWindow.w==1140 and GearbrewWindow.h==642)
assert(GearbrewWindow.badge.mask.texture:find("TempPortraitAlphaMask"))
assert(GearbrewWindow.badge.ring.texture:find("RingBorder"))
local function checkSheetArt()
    local sockets,portrait,parchment,covered=0,false,0,0
    for _,w in ipairs(widgets) do
        if w:visible() then
            if w.texture=="Interface\\CharacterFrame\\Char-Paperdoll-Parts" then sockets=sockets+1 end
            if w.texture=="player" then portrait=w.mask and w.ring and w.ring:visible() and w.ring.texture:find("Folio") end
            if type(w.texture)=="string" and w.texture:find("UI-QuestGreeting-",1,true) then
                parchment=parchment+1
                assert(w.parent==GearbrewWindow and w.alpha<1)
                covered=covered+w.w*w.h
            end
        end
    end
    assert(sockets==19 and portrait and parchment==6)
    assert(covered==(GearbrewWindow.w-12)*(GearbrewWindow.h-12))
    assert(GearbrewWindow.close.seal.texture:find("Folio"))
    assert(has("Gearbrew").template=="Fancy20Font")
    assert(gearSlot(8).icon.desaturated)
    for _,school in ipairs({"arcane","fire","frost","nature","shadow","holy"}) do
        local w=statRow(school.."Resistance")
        assert(w.icon.texture:lower():find("spell_"..school,1,true))
        assert(w.icon.x+w.icon.w<w.label.x and w.label.x+w.label.w<=w.before.x)
        assert(w.label.txt~="" and not w.accent:visible())
    end
    local tab=find("Button","Equipment")
    assert(tab.trim[2].texture:find("Folio") and tab.trimY==46 and tab.title.color[1]==1)
    assert(tab.title.template=="Fancy16Font")
    local undo=find("Button","Undo")
    assert(not undo.enabled and not find("Button","Reset gear").enabled)
    assert(undo.trimY==0 and undo.title.template=="Fancy14Font")
    assert(find("Button","Save build").title.color[1]>undo.title.color[1])
    assert(not find("Button","Plan") and find("Button","Goals…"))
    undo:fire("OnEnter")
    undo:fire("OnMouseDown")
    assert(undo.trim[1].tint[1]<1)
    undo:fire("OnMouseUp")
    undo:fire("OnLeave")
    assert(undo.trim[1].tint[1]==1)
end
checkSheetArt()
press("Discover")
has("Find gear by stat or slot")
assert(not find("FontString","No verified matches") and not gearSlot(1))
local active=find("Button","Discover")
assert(not active.enabled and active.trimY==46)
assert(find("Button","Equipment").trimY==0 and find("Button","Equipment").title.color[1]<.3)
press("Options")
do
    local panel=has("Enable tooltip hints").parent.parent
    assert(panel.h<250 and not panel.parent.find:visible() and not panel.parent.back:visible())
    panel.parent:fire("OnMouseDown")
    assert(not panel:visible())
    local count=#widgets
    press("Find more stats")
    local chooser=panel.parent
    assert(panel.h==467 and chooser.more:visible() and chooser.more.enabled)
    chooser.more:press()
    assert(chooser.back.enabled)
    chooser.back:press()
    press("Cancel")
    press("Options")
    assert(panel.h<250 and #widgets==count)
end
press("Enable tooltip hints")
assert(G.state.hints)
press("Options")
press("Disable tooltip hints")
assert(not G.state.hints)
press("Melee crit")
press("Sources • All")
press("On • Raid")
assert(G.state.p.query.sources and not G.state.p.query.sources.Raid)
assert(#G.state.rows==1)
local row=has("Dungeon clue").parent
assert(row.icon.texture==1001 and row.link=="item:1")
assert(row.rim.tint[3]==.87 and not row.icon.tint)
assert(row.title.color[3]>row.title.color[1] and row.title.color[3]<.5 and row.sub.color[1]<.4)
assert(row.icon.mask.texture:find("common-iconmask",1,true))
row:fire("OnEnter")
assert(links==1 and #tips>=3 and GameTooltip.owner==row)
assert(tips[1]==" " and tips[2]=="Gearbrew" and GameTooltip.wish=="Not on wishlist")
assert(tips[4]=="Dungeon clue" and not table.concat(tips," "):find("Listed "))
assert(not table.concat(tips,","):find("Excluded raid",1,true))
local original=table.concat(tips,"/")
tips,GameTooltip.wish={},nil
G.Widgets.redrawItem(GameTooltip,row)
assert(links==1 and table.concat(tips,"/")==original)
row:fire("OnLeave")
assert(not GameTooltip.owner and not G.Widgets.redrawItem)
-- The compare modifier still exposes the full explanation and calls WoW once.
do
    local compared=0
    function IsModifiedClick(key) return key=="COMPAREITEMS" end
    function GameTooltip_ShowCompareItem(tip) assert(tip==GameTooltip) compared=compared+1 end
    row:fire("OnEnter")
    assert(compared==1 and tips[2]=="Gearbrew" and table.concat(tips," "):find("Listed "))
    row:fire("OnLeave")
    function IsModifiedClick() return false end
    GameTooltip_ShowCompareItem=nil
end
-- Stars have their own click targets and leave gear, queries and ranks alone.
do
    catalog.byId={[1]="boots",[2]="ring"}
    local oldRows=G.state.rows
    assert(row.star:visible() and not row.star.marked and row.star.glyph.desaturated)
    assert(row.sub.x+row.sub.w<=row.star.x and not row.extra:visible())
    row.star:fire("OnEnter")
    assert(GameTooltip.owner==row.star and tips[1]:find("Add to wishlist"))
    row.star:press()
    assert(row.star.marked and not row.star.glyph.desaturated)
    assert(G.state.rows==oldRows and not next(G.state.p.preview) and savedData.wishlist[1]=="item:1")
    press("Wishlist")
    assert(row.star:visible() and row.star.marked and row.sub.txt=="Dungeon clue")
    row:fire("OnEnter")
    assert(GameTooltip.wish=="On wishlist" and tips[4]=="Dungeon clue")
    row:press()
    assert(G.state.p.preview[8]=="boots" and G.state.tab=="Discover" and row.highlight:visible())
    row.star:press()
    has("Your wishlist is empty")
    assert(not row.star:visible() and #savedData.wishlist==0 and G.state.p.preview[8]=="boots")
    press("Undo")
    press("Items")
    assert(not row.star.marked and not G.state.p.query.sources.Raid and not next(G.state.p.preview))
end
modified=true
row:press()
assert(not next(G.state.p.preview))
modified=false
row:press()
assert(G.state.p.preview[8]=="boots" and G.state.tab=="Discover")
assert(row.highlight:visible() and row.lines[2]:find("Trying") and not row.extra:visible() and not gearSlot(8))
press("Equipment")
assert(G.state.tab=="Equipment")
-- U4/V28. Native slots are distinct, including both rings and trinkets.
local left,right={1,2,3,15,5,4,19,9},{10,6,7,8,11,12,13,14}
for i=1,8 do
    local a,b=gearSlot(left[i]),gearSlot(right[i])
    assert(a.x<b.x and a.y==b.y)
    if i>1 then assert(a.y<gearSlot(left[i-1]).y) end
end
assert(gearSlot(16).x<gearSlot(17).x and gearSlot(17).x<gearSlot(18).x)
assert(gearSlot(18).y<gearSlot(9).y and gearSlot(18).icon.texture==2018)
assert(gearSlot(8).icon.texture==1001 and gearSlot(8).mark.txt=="+")
assert(not gearSlot(8).icon.desaturated and gearSlot(8).icon.tint[3]==1)
assert(portraitReads==2 and slotReads==19)
has("Level 60 Paladin")
local tiles=0
for _,w in ipairs(widgets) do
    if w:visible() and type(w.texture)=="string" and w.texture:match("^Art%-Human[1-4]$") then tiles=tiles+1 end
end
assert(tiles==4)
local reads=metadataReads
gearSlot(8):fire("OnEnter")
assert(GameTooltip.link=="item:1" and metadataReads==reads and tips[5]:find("Feet"))
assert(tips[4]=="In target build")
assert(tips[2]=="Gearbrew" and GameTooltip.wish=="Not on wishlist")
gearSlot(8):fire("OnLeave")
gearSlot(8):press("RightButton")
press("Lock Feet")
assert(gearSlot(8).mark.txt=="L" and G.state.p.locks[8])
press("Undo")
assert(gearSlot(8).mark.txt=="+" and not G.state.p.locks[8])
modified=true
gearSlot(8):press()
modified=false
assert(G.state.tab=="Equipment")
press("Undo")
assert(gearSlot(8).icon.texture==2008 and slotReads==19)
gearSlot(12):press()
assert(G.state.tab=="Equipment" and G.state.fit.slot==12 and gearSlot(12).focus:visible())
assert(G.state.p.query.stat=="crit" and not G.state.p.query.slot)
press("Goals…")
assert(not next(G.state.p.preview))
press("Discover")
press("Reset filters")
press("Run speed")
press("Set a goal")
local number=assert(find("EditBox"))
number:SetText("+10")
number:fire("OnEnterPressed")
assert(G.state.p.goals.speed.value==110)
local slider=assert(find("Slider"))
slider:SetValue(105)
slider:SetValue(110)
has("Updating comparisons")
assert(gearSlot(8) and not find("Button","Save build").enabled)
assert(not find("FontString","Boots"),"Pending rows are stale")
assert(timers[#timers-1].cancelled)
assert(G.state.pending)
has("10 pp needed")
slider:fire("OnMouseUp")
assert(not G.state.pending and G.state.p.goals.speed.value==110 and timers[#timers].cancelled)
-- V35. A complementary ring has no speed. Inspect its contribution on hover.
G.action("goal","hit",{mode="min",value=7})
press("Combinations")
has("Boots")
has("Signet")
local pair=find("FontString","Signet",true).parent
local first=find("FontString","Boots",true).parent
assert(first.sub.txt=="Dungeon clue" and pair.sub.txt=="Source unknown")
assert(first~=pair and first.link=="item:1" and pair.link=="item:2")
assert(first.icon.texture==1001 and pair.icon.texture==1002)
assert(first.x==pair.x and first.y-first.h>=pair.y and statRow("speed").parent.x<first.x)
first:fire("OnEnter")
assert(GameTooltip.link=="item:1")
pair:fire("OnEnter")
assert(GameTooltip.link=="item:2")
local info=table.concat(tips," ")
assert(info:find("Run speed   100%% to 106%%") and info:find("Melee hit   7%% to 7%%"))
assert(info:find("4 pp needed",1,true))
assert(info:find("Listed Melee hit 1%",1,true))
pair:press()
assert(G.state.p.preview[8]=="boots" and (G.state.p.preview[11] or G.state.p.preview[12]))
assert(G.state.panel=="combinations" and statRow("speed").after.txt=="106%" and gearSlot(8).link=="item:1")
has("+4 pp needed")
assert(not G.state.summary:find("1 options",1,true))
press("Undo")
press("Discover")
has("+1 pp Melee hit")
press("Combinations")
first=find("FontString","Boots",true).parent
pair=find("FontString","Signet",true).parent
assert(first.y==pair.y and first.x+first.w<=pair.x)
pair:press()
assert(G.state.tab=="Discover" and G.state.p.preview[8]=="boots")
press("Undo")
press("Items")
has("Dungeon clue").parent:press()
assert(G.state.tab=="Discover")
has("Save build to keep this outfit")
press("Preview")
local stat=has("100% to 106%").parent
assert(stat.minimum.txt=="110%" and stat.feedback.txt=="+4 pp needed")
assert(stat.delta.txt=="+6 pp" and gearSlot(8).link=="item:1")
press("Set a goal")
has("4 pp needed")
press("Options…")
press("Locked slots")
press("Ring 1")
assert(G.state.p.locks[11])
press("Discover")
press("Melee hit")
has("Signet").parent:press()
press("Ring 2")
assert(G.state.p.preview[12]=="ring")
press("Builds")
assert(G.state.tab=="Equipment" and G.state.panel=="builds" and gearSlot(12))
assert(not find("Button","Preview") and not find("Button","Combinations") and not find("Button","Notes"))
assert(statRow("speed").after.txt=="106%" and not find("Button","Signet",true))
has("No saved builds yet")
press("Save build")
local naming=has("Name the outfit").parent.parent
naming.input:SetText("Walker")
naming.submit:press()
assert(G.savedBuilds()[1].name=="Walker" and G.state.panel=="builds")
press("Start blank")
assert(not next(G.state.p.goals))
press("Undo")
assert(G.state.p.goals.speed.value==110 and G.state.p.preview[12]=="ring")
press("Builds")
press("Start blank")
press("Builds")
press("Walker")
assert(G.state.p.goals.speed.value==110 and G.state.tab=="Equipment")
press("Builds")
assert(find("Button","Walker",true).note.txt=="Editing")
G.state.staleLocks={[11]=true}
G.UI.render(G.state)
has("Ring 1 • Saved piece changed")
G.state.staleLocks=nil
press("Discover")
press("Browse all goals")
assert(G.state.p.query.allGoals)
press("Browsing all goals")
press("More…")
local filter = assert(find("EditBox"))
filter:SetText("spell crit")
press("Spell crit")
assert(G.state.p.query.stat=="spellCrit")
press("Melee hit")
-- U2/I6/V15/V16. The same choices are reachable from native item rows.
has("Signet").parent:press("RightButton")
press("Ring 2")
press("Lock Ring 2")
assert(G.state.p.locks[12])
has("Signet").parent:press()
press("Ring 2")
press("Unlock Ring 2")
assert(not G.state.p.locks[12] and G.state.p.preview[12]=="ring")
press("Owned only")
assert(G.state.p.query.ownedOnly and not find("Button","Bags on").enabled)
press("Show all")
assert(not G.state.p.query.ownedOnly)
press("Set a goal")
assert(find("Button","Maximize").enabled)
press("Discover")
local total=#widgets
for i=1,25 do press("Refresh") end
assert(total==#widgets,"Frames leaked on refresh")
safe=false
G.event("PLAYER_REGEN_DISABLED")
has("Paused")
assert(not find("FontString","Signet") and not gearSlot(8))
GearbrewWindow:Hide()
assert(not G.state.open and watches[#watches]==false)
safe=true
G.action("open")
assert(#widgets==total and G.state.open)
GearbrewWindow.close:press()
assert(not GearbrewWindow:IsShown() and not G.state.open)

-- V01/V28/V40. One click, the real local catalog and mocked client names.
-- A long localized name remains complete in the tooltip. No in-game timing claim.
assert(loadfile("Gearbrew_Catalog/Data.lua"))()
catalog = GearbrewCatalog
s = {class=class,spec="Retribution",faction="Alliance",level=60,stats={crit=12,parry=5},
    owned={},equipped={},unknown={speed=true},movement={observed=108,onFoot=true,reason="Temporary effects may apply."}}
local longName = string.rep("Mains à longue désignation ",5)
local readCount = 0
G.Client.metadata=function(item)
    readCount=readCount+1
    if item.spellID then return item.name,120,"spell:"..item.spellID end
    return item.id==7348 and longName or item.name,120,"item:"..item.id
end
UIParent:SetSize(700,500)
G.action("open")
G.action("blank")
press("Discover")
assert(GearbrewWindow.scale<1 and GearbrewWindow.scale*GearbrewWindow.w<UIParent:GetWidth())
do
    local search=has("Find by name or item ID").parent
    G.action("filter","slot",8)
    search:SetFocus()
    search:SetText("rend")
    local old=timers[#timers]
    search:SetText("eye rend")
    assert(old.cancelled and G.state.pending and search:HasFocus())
    old.run()
    assert(G.state.pending and not find("Button","Save build").enabled)
    search:fire("OnEnterPressed")
    while G.state.ranking do timers[#timers].run() end
    assert(not search:HasFocus() and not G.state.pending)
    has("No matches with these filters")
    readCount=0
    press("Clear filters, keep search")
    while G.state.ranking do timers[#timers].run() end
    assert(search:GetText()=="eye rend" and #G.state.rows==1 and not G.state.p.query.slot)
    assert(G.state.rows[1].item.id==12587 and G.state.rows[1].route.npcID==10429)
    assert(readCount<=2,"Queried client metadata for non-visible matches")
    assert(not G.readPlan(G.state.p,class).query.name and not G.readPlan(G.state.p,class).query.terms)
    search:SetText("12587")
    press("Equipment")
    assert(not search:visible() and not search:HasFocus())
    press("Discover")
    while G.state.ranking do timers[#timers].run() end
    assert(search:GetText()=="12587" and #G.state.rows==1 and G.state.rows[1].item.id==12587)
    search:SetText("deathbone cuirass")
    press("Equipment")
    press("Discover")
    while G.state.ranking do timers[#timers].run() end
    -- The catalog calls the chest piece Deathbone Chestplate. Retry a
    -- partial memory of the name without treating it as an exact match.
    assert(#G.state.rows==0 and search:GetText()=="deathbone cuirass")
    press("Search for “deathbone”")
    while G.state.pending or G.state.ranking do timers[#timers].run() end
    assert(#G.state.rows==5 and search:GetText()=="deathbone")
    local chest
    for _,entry in ipairs(G.state.rows) do if entry.item.id==14624 then chest=entry end end
    assert(chest and chest.slot==5)
    assert(has("Chest").parent.note.txt=="iLvl 61")
    search:fire("OnEscapePressed")
    assert(not G.state.p.query.terms and not search:HasFocus())
    has("Find gear by stat or slot")
end
readCount=0
press("Melee crit")
assert(#G.state.rows>0 and readCount==#G.state.rows,"Read each visible item once per paint")
local glove=has(longName).parent
assert(glove.title.template=="GameFontHighlightSmall")
assert(glove.icon.texture==120)
assert(glove.sub.txt=="Leatherworking" and not glove.extra:visible() and glove.star:visible())
assert(glove.note.txt:find("+1 pp",1,true))
assert(glove.note.txt:find("-1 pp",1,true))
assert(not G.state.p.primary and not next(G.state.p.goals))
local reads=readCount
glove:fire("OnEnter")
assert(GameTooltip.link=="item:7348" and tips[2]=="Gearbrew" and readCount==reads)
for _,line in ipairs(tips) do assert(line~=longName,"Native title repeated") end
assert(table.concat(tips," "):find("9145"))
glove:press()
assert(G.state.tab=="Discover" and G.state.p.preview[10])
press("Equipment")
local crit=has("Melee crit").parent
assert(crit.before.txt=="12%" and crit.after.txt=="13%" and crit.diff.txt=="+1")
press("Undo")
do
    press("Discover")
    local star=has(longName).parent.star
    assert(star.glyph.texture:find("UI-RaidTargetingIcons",1,true) and star.glyph.uv[2]==.25)
    star:press()
    assert(savedData.wishlist[1]=="item:7348")
    G.action("close")
    assert(not star.key and not star:visible())
    G.action("open")
    press("Wishlist • 1")
    local wish=has(longName).parent
    assert(wish.star.marked and wish.sub.txt=="Leatherworking")
    assert(wish.title.x+wish.title.w<wish.note.x and wish.note.x+wish.note.w<=wish.star.x)
    gearSlot(10):press("RightButton")
    press("Lock Hands")
    wish:press()
    assert(not next(G.state.p.preview) and G.state.p.locks[10])
    press("Cancel")
    press("Undo")
    wish:press()
    assert(G.state.p.preview[10]=="item:7348" and statRow("crit").after.txt=="13%")
    wish.star:press()
    has("Your wishlist is empty")
    assert(G.state.p.preview[10]=="item:7348")
    press("Undo")
    press("Items")
end
press("Discover")

-- V22/V34/V39. Ground speed is labeled separately, and a spell link must
-- never enter the native weapon/armor comparison path.
s.equipped[8]={key="boots",id=10,slot=8,name="Plain boots",stats={}}
s.owned.boots=s.equipped[8]
press("Run speed")
has("Ground 108% now")
has("Permanent speed unverified")
local spellRow
for _,w in ipairs(widgets) do
    if w:visible() and w.link=="spell:1328948" then spellRow=w end
end
assert(spellRow and spellRow.icon.texture==120,"Boot enchant missing")
function IsModifiedClick() return true end
function GameTooltip_ShowCompareItem() error("Spell links must not request item comparisons") end
spellRow:fire("OnEnter")
function IsModifiedClick() return false end
GameTooltip_ShowCompareItem=nil
assert(table.concat(tips," "):find("8%%"))
spellRow:press()
assert(G.state.tab=="Discover")
press("Equipment")
local speedRow=statRow("speed")
assert(speedRow.before.txt=="108%" and speedRow.after.txt=="~116%" and speedRow.diff.txt=="+8")
speedRow:fire("OnEnter")
assert(table.concat(tips," "):find("strongest listed"))
press("Goals…")
has("Now 108%   Preview ~116%")
has("Ground 108% now")
local goal=assert(find("EditBox"))
goal:SetText("+10")
goal:fire("OnEnterPressed")
assert(G.state.p.goals.speed.value==118)
has("~+2 pp needed")
assert(not G.state.result.full and not G.state.result.gaps.speed)
goal:SetText("110")
goal:fire("OnEnterPressed")
assert(G.state.p.goals.speed.value==110)
has("Estimate reaches target")
assert(not G.state.result.full and not G.state.result.totals.speed)

-- V05/V37. Reopen a saved selection, confirm edits, and preserve the original preset.
press("Builds")
local title=string.rep("a",75)
press("Save build")
naming.input:SetText(title)
naming.input:fire("OnEnterPressed")
local longButton=assert(find("Button",title,true))
longButton:fire("OnEnter")
assert(tips[1]==title,"Long labels need a readable fallback")
longButton:press()
assert(G.state.tab=="Equipment" and not G.state.panel)
press("Builds")
find("Button",title,true):press("RightButton")
press("Rename…")
assert(naming.input:GetText()==title)
naming.input:SetText("New name")
naming.submit:press()
assert(G.state.selectedBuild=="New name")
find("Button","New name",true):press("RightButton")
press("Delete…")
press("Delete New name")
assert(not G.state.selectedBuild)
assert(gearSlot(8).link=="item:10" and gearSlot(8).mark.txt=="+")
assert(gearSlot(8).lines[3]:find("Enchant"))
press("Discover")
press("Search ideas")
press("Windrunner")
assert(G.state.p.preview[8] and G.state.p.goals.speed.value==110)
assert(G.state.tab=="Discover" and G.state.p.query.stat=="speed")
assert(G.state.p.activity=="Battlegrounds")
press("Reset filters")
for _,preset in ipairs(G.state.ideas) do
    if preset.name=="Windrunner" then assert(preset.plan.query.stat=="speed") end
end
-- V05/V12/V37. Builds keeps the Equipment preset button and sheet in place.
s.proficiencies={Maces=true,Swords=true,["Two-Handed Maces"]=true}
s.stats.stamina,s.stats.healing=90,50
G.action("blank")
press("Builds")
assert(not find("Button","Choose a preset"))
press("Presets…")
do
    local panel=has("Preview gear").parent
    local chooser=panel.parent
    assert(panel.h==411 and chooser.find.trimY==92 and chooser.find:visible())
    assert(chooser.divider:visible() and not chooser.back:visible() and not chooser.more:visible())
    chooser.find:SetText("holy")
    assert(has("1–2 of 2").color[1]<.3 and not chooser.divider:visible())
    chooser.find:SetText("nothing")
    has("No matching options")
    chooser.find:SetText("")
    assert(panel.h==411 and chooser.divider:visible())
end
assert(find("Button","Holy   •") and find("Button","Protection   •") and find("Button","Retribution   •"))
assert(not find("Button","Fire   •") and not find("Button","Arms   •"))
press("Healing power")
assert(G.state.tab=="Equipment" and G.state.p.role=="Holy")
assert(gearSlot(1).link=="item:12633" and gearSlot(18).link=="item:272436")
assert(statRow("healing").after.txt=="687" and statRow("stamina").diff.txt=="+80")
do
    press("Builds")
    press("Export…")
    local input=assert(find("EditBox","GB1:"))
    local shareAs=has("Share as").parent.parent.name
    assert(input:HasFocus() and input.highlighted==input:GetText() and shareAs:GetText()=="Holy")
    shareAs:SetText("My healing kit")
    assert(input:GetText()=="")
    shareAs:fire("OnEnterPressed")
    local code=input:GetText()
    assert(input.trimY==92 and input.color[1]<.3 and input.pad==16)
    assert(input:HasFocus() and input.highlighted==code)
    press("Done")
    assert(not input:HasFocus() and input:GetText()=="")
    press("Start blank")
    assert(not G.state.panel)
    press("Builds")
    press("Import…")
    assert(find("Button","Preview outfit").trimY==0)
    assert(input:HasFocus() and input:GetText()=="")
    input:SetText(code:sub(1,-2))
    press("Preview outfit")
    has("Invalid build code")
    assert(G.state.tab=="Equipment" and G.state.panel=="builds" and not next(G.state.p.preview))
    s.stats.stamina=190
    input:SetText(code)
    input:fire("OnEnterPressed")
    assert(G.state.tab=="Equipment" and not input:visible() and input:GetText()=="")
    assert(gearSlot(18).link=="item:272436" and statRow("stamina").after.txt=="270")
    press("Builds")
    assert(has("My healing kit") and not G.state.selectedBuild)
    press("Save build")
    assert(naming.input:GetText()=="My healing kit")
    has("Name the outfit").parent.parent.submit:press()
    assert(G.state.selectedBuild=="My healing kit")
    press("Import…")
    input:fire("OnEscapePressed")
    assert(not input:visible() and G.state.selectedBuild=="My healing kit")
    press("Import…")
    G.event("PLAYER_REGEN_DISABLED")
    assert(not input:visible() and not input:HasFocus())
    G.event("PLAYER_REGEN_ENABLED")
    s.stats.stamina=90
    G.action("role","Retribution")
    G.action("blank")
    G.action("role")
    G.action("preset",1)
end
press("Presets…")
press("Block & defense")
assert(gearSlot(17).link=="item:12602" and gearSlot(17).mark.txt=="+")
press("Presets…")
press("Two-hand crit")
assert(G.state.tab=="Equipment" and not gearSlot(17).link and gearSlot(16).link=="item:19323")
press("Undo")
assert(gearSlot(17).link=="item:12602" and G.state.p.role=="Protection")
press("Undo")
press("Undo")
assert(not next(G.state.p.preview) and G.state.p.role=="Retribution")
-- Creature and area filters use the original gear preview. Switching a
-- comparison metric never replaces gear or alters ordinary stat goals.
do
    press("Discover")
    press("Reset filters")
    press("Creatures & areas")
    press("Vs. Beasts")
    assert(G.state.p.query.situation=="Beasts" and #G.state.rows>0)
    for _,entry in ipairs(G.state.rows) do assert(entry.item.situations.Beasts) end
    press("Equipment")
    gearSlot(11):press()
    press("All stats")
    press("Creatures & areas")
    press("Vs. Beasts")
    assert(G.state.fit.situation=="Beasts" and #G.state.rows==1)
    local entry=has("+18 AP").parent
    entry:fire("OnEnter")
    local hint=table.concat(tips," ")
    assert(hint:find("Forest / grassland",1,true) and hint:find("+2% movement",1,true))
    entry:press()
    assert(not find("Button","Target bonuses") and statRow("stamina"):visible())
    local function targetRow(name)
        for _,w in ipairs(widgets) do if w:visible() and w.target==name then return w end end
        error("Missing comparison for "..name)
    end
    local beast=targetRow("Beasts")
    assert(beast.target=="Beasts" and beast.after.txt=="?")
    local forest=targetRow("Forest / grassland")
    assert(forest.before.txt=="—" and forest.after.txt=="+2% move")
    local compare=G.Situations.compare
    G.Situations.compare=function() error("Unchanged gear triggered another comparison") end
    entry.star:press()
    gearSlot(11):fire("OnEnter")
    assert(GameTooltip.wish=="On wishlist" and tips[4]=="In target build")
    entry.star:press()
    G.Situations.compare=compare
    assert(statRow("stamina").parent.x+statRow("stamina").parent.w<=beast.parent.x)
    assert(beast.parent.x+beast.parent.w<=entry.x and entry.x+entry.w<=GearbrewWindow.w)
    assert(beast.accent:visible() and not forest.accent:visible())
    forest:fire("OnEnter")
    assert(table.concat(tips," "):find("Ring 1 • +2% movement",1,true) and not GameTooltip.wish)
    forest:press()
    assert(forest.accent:visible() and not beast.accent:visible())
    assert(G.state.fit.situation=="Forest / grassland" and not G.Character.view().area)
    assert(#G.state.rows==1 and G.state.rows[1].item.id==287043 and entry.note.txt=="+2% move")
    entry:fire("OnEnter")
    assert(tips[2]=="Gearbrew" and GameTooltip.wish=="Not on wishlist" and #tips<=9)
    assert(tips[4]=="In target build")
    assert(not G.action("save","Hunter of Beasts"))
    entry:fire("OnEnter")
    assert(tips[5]=="Saved build • Hunter of Beasts ("..G.buildRole(G.state)..")")
    assert(not G.action("rename","Hunter of Beasts","Hunt"))
    gearSlot(11):fire("OnEnter")
    assert(tips[5]=="Saved build • Hunt ("..G.buildRole(G.state)..")")
    assert(not G.action("delete","Hunt"))
    entry:fire("OnEnter")
    assert(tips[4]=="In target build" and not table.concat(tips):find("Saved build"))
    gearSlot(12):press()
    assert(G.state.fit.situation=="Forest / grassland" and G.state.fit.slot==12)
    gearSlot(11):press()
    beast:press()
    assert(G.state.fit.situation=="Beasts" and G.state.p.query.situation=="Beasts")
    press("Main-hand hit…")
    press("Attack power")
    assert(beast.before.txt=="0" and beast.after.txt=="+18" and beast.diff.txt=="+18")
    beast:fire("OnEnter")
    assert(table.concat(tips," "):find("Ring 1 • +18 AP",1,true))
    beast:press()
    assert(not G.state.fit.situation)
    press("No area…")
    press("Forest / grassland")
    assert(beast.after.txt=="+18")
    assert(statRow("holyResistance"):visible())
    press("Undo")
    assert(beast.after.txt=="0" and forest.after.txt=="—")
    press("Presets…")
    press("Undead Slayer")
    assert(G.state.result.equipment[13].id==13209 and G.state.result.equipment[18].id==249397)
    assert(G.state.fit.slot==13 and G.state.fit.situation=="Undead")
    press("Main-hand hit…")
    press("Raw swing estimate")
    assert(targetRow("Undead").after.txt=="?")
    press("Raw swing estimate…")
    press("Damage %")
    assert(targetRow("Undead").after.txt=="+1%")
    press("Undo")
    assert(not next(G.state.p.preview))
    assert(G.state.fit.slot==11 and not G.state.fit.situation)
    assert(find("Button","Attack power…"))
    -- Every row is visible on the same page and filters even if this slot has no matches.
    for _,group in ipairs({G.Situations.targets,G.Situations.areas}) do
        for _,name in ipairs(group) do
            local w=targetRow(name)
            assert(w.y<=0 and -w.y+w.h<=w.parent.h)
            w:press()
            assert(G.state.fit.situation==name and w.accent:visible() and not G.state.fit.stat)
            for _,result in ipairs(G.state.rows) do assert(result.item.situations[name]) end
        end
    end
    targetRow("Winter"):press()
    assert(not G.state.fit.situation and G.state.p.query.situation=="Beasts")
    press("Discover")
    assert(beast.accent:visible() and beast.parent.x>entry.x)
    forest:press()
    assert(G.state.p.query.situation=="Forest / grassland" and not G.state.fit.situation)
    assert(#G.state.rows>0)
    for _,result in ipairs(G.state.rows) do assert(result.item.situations["Forest / grassland"]) end
    forest:press()
    assert(not G.state.p.query.situation)
    press("Reset filters")
end
-- U3/U6/V05/V28/V37. One library for this character. Editing another
-- role's copy by name must never mutate or load the active one.
do
    G.action("blank")
    G.action("role","Holy")
    G.action("preview",{[10]="item:7348"})
    assert(not G.action("save","Sunday"))
    G.action("blank")
    G.action("role","Retribution")
    for i=1,8 do assert(not G.action("save","Solo "..i)) end
    assert(not G.action("save","Sunday"))
    press("Equipment")
    gearSlot(10):press()
    press("Builds")
    assert(find("Button","Equipment").trimY==46 and find("Button","Equipment").enabled)
    assert(G.savedBuilds()[1].name=="Sunday" and G.savedBuilds()[1].role=="Retribution")
    assert(find("Button","Next").enabled and gearSlot(10))
    GearbrewWindow:fire("OnMouseWheel",-1)
    assert(find("Button","Solo 8",true))
    local search=has("Find a build or role").parent
    search:SetText("Sunday")
    local function namedFor(role)
        for _,w in ipairs(widgets) do
            if w:visible() and w.title and w.title.txt=="Sunday" and w.sub.txt:find(role) then return w end
        end
    end
    assert(namedFor("Holy") and namedFor("Retribution") and not find("Button","Next"))
    namedFor("Holy"):press("RightButton")
    press("Rename…")
    naming.input:SetText("Raid healing")
    naming.submit:press()
    assert(G.state.selectedBuild=="Sunday" and namedFor("Retribution") and not namedFor("Holy"))
    assert(not next(G.state.p.preview) and G.state.p.role=="Retribution")
    search:SetText("holy")
    press("Raid healing")
    assert(G.state.p.role=="Holy" and G.state.fit.slot==10 and not G.state.panel)
    assert(G.state.p.preview[10]=="item:7348" and G.state.result.totals.crit==13 and gearSlot(10).mark.txt=="+")
    press("Undo")
    assert(G.state.p.role=="Retribution" and G.state.selectedBuild=="Sunday" and not next(G.state.p.preview))
    press("Builds")
    press("Equipment")
    assert(not G.state.panel and gearSlot(10))
    press("Builds")
    gearSlot(8):press()
    assert(not G.state.panel and G.state.fit.slot==8)
end
G.action("close")

-- U4, I6, V15/V17/V28. Reusing the same equipped copy is not a swap.
-- Displacing the off hand really does change two slots. Re-check combat.
local sword={id=401,key="sword",slot=16,owned="equipped",link="item:401:3",name="Sword",stats={}}
local shield={id=402,key="shield",slot=17,owned="equipped",link="item:402:0",name="Guard",stats={}}
local staff={id=403,key="staff",slot=16,name="Two hands",twoHand=true,link="item:403",stats={}}
catalog={items={staff=staff},count=1,index={all={"staff"},slot={},stat={},effect={}}}
s={class=class,spec="Retribution",level=60,stats={crit=12},equipped={[16]=sword,[17]=shield},
    owned={sword=sword,shield=shield}}
G.Client.metadata=function(v) return v.name,v.id,v.link end
G.action("open")
G.action("blank")
G.action("preview",{[16]="sword"})
assert(gearSlot(16).link==sword.link and gearSlot(16).mark.txt=="")
assert(not find("FontString","1 slot changed"))
G.action("preview",{[16]="staff"})
has("2 slots changed")
assert(gearSlot(17).mark.txt=="+" and not gearSlot(17).link and gearSlot(17).icon.texture==2017)
assert(gearSlot(16).icon.texture==403 and gearSlot(16).link==staff.link)
gearSlot(17):fire("OnEnter")
assert(table.concat(tips," "):find("Was Guard",1,true))
gearSlot(17):press()
press("Restore both hands")
assert(gearSlot(16).link==sword.link and gearSlot(17).link==shield.link)
press("Undo")
assert(not gearSlot(17).link and gearSlot(16).link==staff.link)
local oldSlot=gearSlot(16)
safe=false
G.event("PLAYER_REGEN_DISABLED")
assert(not gearSlot(16) and not oldSlot.run and not oldSlot.link and not GameTooltip.owner)
safe=true
G.event("PLAYER_REGEN_ENABLED")
assert(gearSlot(16).icon.texture==403)
G.action("close")

-- The adapter may know a spell's texture before it has a verified link.
-- A raw unrelated item link must not reappear as a tooltip fallback.
local spell={id=80,spellID=80,kind="enchant",key="spell",slot=16,link="item:80",stats={crit=1}}
catalog={items={spell=spell},count=1,index={all={"spell"},slot={},stat={crit={"spell"}},effect={}}}
G.Client.metadata=function(v)
    if v==spell then return nil,"NativeSpellTexture",nil end
    return v.name,v.id,v.link
end
G.action("open")
G.action("blank")
press("Discover")
press("Melee crit")
local result=has("Item 80").parent
assert(not result.link and result.icon.texture=="NativeSpellTexture")
local before=links
result:fire("OnEnter")
assert(links==before)
G.action("close")

-- Equipment, U1–U5, R1, I1, I5–I6, V09, V15–19, V28. Try several unowned
-- items in place, keeping all six resistances and the live outfit visible.
local function candidate(id)
    for _,w in ipairs(widgets) do
        if w:visible() and w.title and w.link=="item:"..id then return w end
    end
    error("Missing candidate "..id)
end
local old={key="old",id=500,slot=1,stats={stamina=8,fireResistance=4},owned="equipped",name="Old cap",link="item:500"}
local wornRing={key="copy:2",catalogKey="ring",id=2,slot=11,stats={hit=1},owned="equipped",name="Signet",link="item:2:0"}
s={class="PALADIN",level=60,spec="Retribution",stats={stamina=90,hit=7,crit=10,spellDamage=20,spellPenetration=15},
    baseResistance={fire=6},owned={old=old,["copy:2"]=wornRing},equipped={[1]=old,[11]=wornRing}}
local schools={"holy","fire","nature","frost","shadow","arcane"}
for i,school in ipairs(schools) do s.stats[school.."Resistance"]=i*5 end
local hat={key="hat",slot=1,armorType="Cloth",id=501,name="Cloth cap",link="item:501",quality=4,
    stats={stamina=12,fireResistance=1,frostResistance=10},sources={{kind="Raid",label="Raid boss"}}}
catalog={items={hat=hat,boots=item,ring=ring},count=3,index={all={},effect={},
    slot={[1]={"hat"},[8]={"boots"},[11]={"ring"},[12]={"ring"}},
    stat={frostResistance={"hat"},crit={"boots"},hit={"boots","ring"}}}}
G.Client.snapshot=function(_,_,bags) assert(not bags) return s end
G.action("open")
G.action("blank")
press("Discover")
press("Melee crit")
G.action("source","Raid")
press("Equipment")
gearSlot(1):press()
assert(G.state.fit.slot==1 and not G.state.fit.stat and G.state.p.query.stat=="crit")
assert(has("Raid boss").parent==candidate(501))
-- U1–U5, R1, I1, V01, V09, V13–16, V28. A melee character can click
-- caster stats immediately and narrow them without changing the preview.
do
    local stats,query,props=s.stats,G.state.p.query,hat.stats
    s.stats=G.copy(stats)
    s.stats.spellCrit,s.stats.spellHit,s.stats.healing=9,5,45
    s.conversions={spellCritRating={stat="spellCrit",perPoint=1/14},spellHitRating={stat="spellHit",perPoint=.1}}
    hat.stats={spellDamage=15,healing=22,critRating=14,spellHitRating=10}
    local keys={"spellDamage","spellCrit","spellHit","healing"}
    -- Each role uses the same mounted sheet, including the two Feral roles.
    local checked=0
    for class,roles in pairs(G.roles) do
        for _,role in ipairs(roles) do
            G.Character.show(nil,{s={class=class,stats=s.stats},p=G.blank(role),fit={}})
            for _,k in ipairs(keys) do assert(statRow(k).lines) end
            if class=="HUNTER" then assert(statRow("rangedCrit").lines) end
            if class=="MAGE" or role=="Holy" then
                assert(statRow("spellHaste").lines and statRow("mp5").lines and statRow("spellPenetration").lines)
            end
            checked=checked+1
        end
    end
    assert(checked==28)
    for _,k in ipairs(keys) do catalog.index.stat[k]={"hat"} end
    catalog.index.armorType={Cloth={"hat","boots"}}
    G.action("refresh")
    local last=statRow("hit")
    for _,k in ipairs(keys) do
        local w=statRow(k)
        assert(w.y<=last.y-last.h and w.label.h==w.h)
        w:press()
        assert(w.accent:visible() and G.state.fit.stat==k and #G.state.rows==1)
        assert(G.state.fit.sort=="gain" and G.state.rows[1].item==hat)
        last=w
    end
    assert(statRow("speed").y<=last.y-last.h and statRow("speed").y-statRow("speed").h>=-342)
    statRow("spellCrit"):press()
    assert(candidate(501).note.txt=="+1 pp")
    press("Armor…")
    press("Plate")
    assert(G.state.fit.armorType=="Plate" and #G.state.rows==0)
    has("Click to show all armor types.").parent:press()
    assert(not G.state.fit.armorType and G.state.fit.stat=="spellCrit")
    press("Armor…")
    assert(find("Button","Cloth",true)):press()
    assert(G.state.fit.armorType=="Cloth" and #G.state.rows==1)
    candidate(501):press()
    assert(statRow("spellDamage").after.txt=="35" and statRow("healing").after.txt=="67")
    assert(statRow("spellCrit").after.txt=="10%" and statRow("spellHit").diff.txt=="+1")
    press("Undo")
    s.conversions=nil
    press("Refresh")
    assert(candidate(501).note.txt=="14 rating")
    statRow("spellCrit"):press()
    gearSlot(11):press()
    assert(not find("Button","Cloth…") and candidate(2) and not G.activeArmor(G.state.fit))
    gearSlot(8):press()
    assert(find("Button","Cloth…") and candidate(1))
    gearSlot(1):press()
    press("Discover")
    press("Reset filters")
    press("Armor…")
    press("Leather")
    assert(G.state.p.query.armorType=="Leather" and #G.state.rows==0)
    press("Show all armor types")
    press("Armor…")
    assert(find("Button","Cloth",true)):press()
    assert(#G.state.rows==2 and not G.state.p.query.stat)
    press("Find more stats")
    local picker=has("Find a stat").parent.parent
    assert(picker.more.enabled and find("Button","Spell damage",true))
    picker.find:SetText("spell power")
    assert(picker.count.txt=="1–1 of 1")
    press("Spell damage")
    assert(#G.state.rows==1 and G.state.p.query.armorType=="Cloth" and G.state.p.query.stat=="spellDamage")
    press("Reset filters")
    assert(not G.state.p.query.armorType and not G.state.p.query.stat)
    G.state.p.query=query
    press("Equipment")
    assert(G.state.fit.armorType=="Cloth" and not G.state.fit.stat)
    press("Cloth…")
    press("All armor types")
    s.stats,hat.stats=stats,props
    for _,k in ipairs(keys) do catalog.index.stat[k]=nil end
    catalog.index.armorType=nil
    G.action("refresh")
end
-- I1–I4, V13–V14, V27–V30. Keep the parchment search field focused
-- across debounced results, and show fresh vs historical locations.
do
    hat.itemLevel=68
    hat.reportedLevel=true
    s.locations={[501]="bags"}
    G.action("refresh")
    local search=has("Search by name or ID").parent
    assert(search.kind=="EditBox" and search.trim and find("Button","Item level…"))
    assert(candidate(501).note.txt=="iLvl ~68" and candidate(501).ownedDot:visible())
    assert(not candidate(501).extra:visible() and candidate(501).location=="In bags")
    assert(candidate(501).sub.txt=="Raid boss" and not hat.owned)
    assert(candidate(500).ownedDot:visible() and candidate(500).location=="Equipped")
    assert(candidate(500).sub.txt=="Source unknown")
    local route=hat.sources[1]
    route.label="Upper Blackrock Spire → Rend · seen 71346"
    G.UI.render(G.state)
    assert(candidate(501).sub.txt=="Upper Blackrock Spire · Rend")
    candidate(501):fire("OnEnter")
    assert(table.concat(tips," "):find("seen 71346") and table.concat(tips," "):find("In bags"))
    assert(GameTooltip.wish=="Not on wishlist")
    candidate(501).star:press()
    candidate(501):fire("OnEnter")
    assert(GameTooltip.wish=="On wishlist" and tips[2]=="Gearbrew")
    candidate(501).star:press()
    route.kind,route.uiMapID,route.label="Vendor",12,"Vendor #43 → map 12 (45, 70) · Stormwind"
    G.UI.render(G.state)
    assert(candidate(501).sub.txt=="Stormwind · Vendor #43")
    route.kind,route.uiMapID,route.label="Quest",nil,"Quest reward → The God Hakkar"
    G.UI.render(G.state)
    assert(candidate(501).sub.txt=="Quest · The God Hakkar")
    route.kind,route.label="Raid","Raid boss"
    G.UI.render(G.state)
    press("Item level…")
    press("Owned first")
    assert(G.state.fit.sort=="owned")
    search:SetFocus()
    search:SetText("old")
    local stale=timers[#timers]
    search:SetText("CAP clo")
    assert(stale.cancelled and G.state.pending and search:visible() and search:HasFocus())
    stale.run()
    assert(G.state.pending)
    timers[#timers].run()
    assert(search:HasFocus() and not G.state.pending and G.state.rows[1].item==hat and #G.state.rows==1)
    assert(G.state.p.query.stat=="crit" and not G.state.p.query.terms)
    search:SetText("no match")
    search:fire("OnEnterPressed")
    has("No matches for Head")
    assert(not search:HasFocus() and #G.state.rows==0)
    search:SetText("501")
    search:fire("OnEnterPressed")
    assert(#G.state.rows==1 and G.state.rows[1].item==hat)
    press("×")
    assert(search:GetText()=="" and #G.state.rows==2 and search.prompt:visible())
    s.locations[501]="bank"
    G.event("BANKFRAME_OPENED")
    timers[#timers].run()
    assert(candidate(501).ownedDot:visible() and candidate(501).location=="In bank")
    local clock=time
    function time() return 90000 end
    s.locations[501]=3600
    G.event("BANKFRAME_CLOSED")
    timers[#timers].run()
    assert(not candidate(501).ownedDot:visible() and candidate(501).location:find("1d ago"))
    candidate(501):fire("OnEnter")
    assert(table.concat(tips," "):find("unconfirmed"))
    time=clock
    s.locations={}
    G.event("BAG_UPDATE_DELAYED")
    timers[#timers].run()
    assert(not candidate(501).ownedDot:visible() and not candidate(501).extra:visible())
    search:SetText("pending")
    local delayed=timers[#timers]
    G.event("PLAYER_REGEN_DISABLED")
    delayed.run()
    assert(G.state.paused and not search:visible() and delayed.cancelled)
    G.event("PLAYER_REGEN_ENABLED")
    search:fire("OnEscapePressed")
    assert(search:GetText()=="" and #G.state.rows==2)
    gearSlot(1):press()
end
assert(gearSlot(1).parent.x<statRow("stamina").parent.x and statRow("stamina").parent.x<candidate(501).x)
local count=#widgets
for i,school in ipairs(schools) do
    local w=statRow(school.."Resistance")
    assert(w.before.txt==tostring(i*5) and w.after.txt==w.before.txt and w.diff.txt=="")
end
statRow("fireResistance"):fire("OnEnter")
assert(table.concat(tips," "):find("Base resistance   6",1,true))
-- U1–U5, I1, V01, V28. Follow one stat across slots. A name search
-- belongs to its original slot, and Discover has a separate filter.
do
    gearSlot(8):press()
    statRow("hit"):press()
    local search=has("Search by name or ID").parent
    search:SetText("Boots")
    search:fire("OnEnterPressed")
    assert(#G.state.rows==1 and candidate(1))
    gearSlot(12):press()
    assert(G.state.fit.stat=="hit" and G.state.fit.sort=="gain")
    assert(statRow("hit").accent:visible() and find("Button","Stat gain…"))
    assert(search:GetText()=="" and candidate(2) and G.state.p.query.stat=="crit")
    gearSlot(1):press()
    assert(G.state.fit.stat=="hit" and #G.state.rows==0)
    has("No matches for Head")
    statRow("hit"):press()
    assert(not G.state.fit.stat and #G.state.rows==2)
end
statRow("frostResistance"):press()
assert(G.state.fit.stat=="frostResistance" and #G.state.rows==1)
assert(G.state.fit.sort=="gain" and candidate(501).note.txt=="+10")
press("Stat gain…")
press("Listed amount")
assert(candidate(501).note.txt=="10")
gearSlot(8):press()
assert(G.state.fit.stat=="frostResistance" and #G.state.rows==0)
gearSlot(1):press()
assert(G.state.fit.sort=="stat" and candidate(501).note.txt=="10")
G.action("fitSort","gain")
assert(statRow("frostResistance").accent:visible())
candidate(501):press()
assert(G.state.tab=="Equipment" and G.state.p.preview[1]=="hat" and gearSlot(1).link=="item:501")
assert(statRow("stamina").before.txt=="90" and statRow("stamina").after.txt=="94" and statRow("stamina").diff.txt=="+4")
assert(statRow("frostResistance").diff.txt=="+10" and statRow("fireResistance").diff.txt=="-3")
press("Builds")
do
    local preview=gearSlot(1)
    assert(G.state.tab=="Equipment" and preview.lines[1]=="Head • Cloth cap")
    preview:fire("OnEnter")
    assert(table.concat(tips," "):find("Was Old cap",1,true))
    preview:fire("OnLeave")
    assert(statRow("stamina").after.txt=="94")
    press("Items")
    assert(G.state.fit.stat=="frostResistance" and candidate(501))
end
statRow("frostResistance"):press()
assert(not G.state.fit.stat and #G.state.rows==2)
assert(G.state.fit.sort=="level" and candidate(501).note.txt=="iLvl ~68")
assert(not statRow("frostResistance").accent:visible())
gearSlot(8):press()
candidate(1):press()
assert(statRow("hit").after.txt=="6%" and statRow("stamina").after.txt=="94")
press("Changes")
assert(statRow("crit").diff.txt=="+2" and statRow("fireResistance").after.txt=="7")
press("Overview")
press("Overview…")
press("Spell")
assert(statRow("spellDamage").after.txt=="20" and statRow("holyResistance").after.txt=="5")
assert(statRow("spellPenetration").after.txt=="15" and statRow("mp5"):visible())
press("Spell…")
press("Overview")
press("Restore Feet")
assert(statRow("hit").after.txt=="7%" and G.state.p.preview[1]=="hat")
press("Undo")
assert(statRow("hit").after.txt=="6%")
gearSlot(1):press("RightButton")
press("Lock Head")
press("Reset unlocked")
assert(G.state.result and G.state.p.preview[1]=="hat" and not G.state.p.preview[8])
press("Undo")
press("Discover")
press("Reset unlocked")
assert(G.state.result and G.state.p.preview[1]=="hat" and not G.state.p.preview[8])
assert(not find("Button","Reset unlocked").enabled)
press("Undo")
press("Equipment")
press("Undo")
gearSlot(12):press()
-- One physical ring cannot fill two slots. A second catalog copy can.
assert(#G.state.rows==2)
for _,entry in ipairs(G.state.rows) do
    if entry.item==wornRing then assert(not entry.result and entry.reason:find("twice")) end
end
candidate(2):press()
assert(G.state.p.preview[12]=="ring" and statRow("hit").after.txt=="7%")
press("Discover")
assert(G.state.p.query.stat=="crit" and not G.state.p.query.sources.Raid)
assert(#G.state.rows==1 and G.state.rows[1].result.totals.hit==7)
press("Equipment")
press("Reset gear")
assert(not next(G.state.p.preview) and statRow("fireResistance").after.txt=="10" and gearSlot(1).link==old.link)
assert(s.equipped[1]==old and not s.equipped[8] and s.stats.stamina==90 and #widgets==count)
-- A swap on page two does not move the list. Previous pages recheck against
-- the current outfit and no page or slot interaction allocates more widgets.
catalog.byId={[501]="hat",[2]="ring",[1]="boots"}
for i=601,740 do
    local key="slot:"..i
    catalog.byId[i]=key
    catalog.items[key]={key=key,id=i,slot=1,stats={stamina=i-600},name=key,link="item:"..i}
    table.insert(catalog.index.slot[1],key)
end
local eval,calls=G.evaluate,0
G.evaluate=function(...) calls=calls+1 return eval(...) end
gearSlot(1):press()
assert(G.state.ranking and calls<=13)
timers[#timers].run()
assert(calls<=25)
G.evaluate=eval
assert(not G.state.ranking and G.state.pageNumber==1)
do
    local before=portraitReads
    GearbrewWindow:fire("OnMouseWheel",1)
    assert(G.state.pageNumber==1)
    GearbrewWindow:fire("OnMouseWheel",-1)
    assert(G.state.pageNumber==2)
    press("All stats")
    GearbrewWindow:fire("OnMouseWheel",1)
    assert(G.state.pageNumber==2,"Wheel paged behind the picker")
    press("Cancel")
    GearbrewWindow:fire("OnMouseWheel",1)
    assert(G.state.pageNumber==1 and portraitReads==before)
    while G.state.ranking do timers[#timers].run() end
end
press("Next")
local id=G.state.rows[1].item.id
candidate(id):press()
assert(G.state.pageNumber==2 and G.state.rows[1].item.id==id and statRow("stamina").after.txt==tostring(82+id-600))
-- Every slot shares one wishlist. Opening it does not disturb the current
-- page. A second page can shrink back to one when its last wish is removed.
do
    local gear=G.state.p.preview[1]
    candidate(id).star:press()
    assert(candidate(id).star.marked and G.state.p.preview[1]==gear and G.state.pageNumber==2)
    for _,entry in ipairs(G.state.rows) do
        if entry.item.id~=id then candidate(entry.item.id).star:press() end
    end
    G.action("wish","item:2")
    press("Wishlist • 12")
    assert(G.state.panel=="wishlist" and candidate(2).star.marked)
    assert(candidate(2).ownedDot:visible() and candidate(2).note.txt=="Ring")
    candidate(2):press()
    press("Ring 2")
    assert(G.state.p.preview[12]=="ring" and G.state.panel=="wishlist")
    press("Undo")
    press("Next")
    has("2 / 2")
    candidate(id).star:press()
    has("1 / 1")
    assert(#savedData.wishlist==11 and not G.state.p.preview[12])
    press("Back to items")
    assert(G.state.pageNumber==2 and G.state.rows[1].item.id==id and not candidate(id).star.marked)
    assert(#widgets==count and G.state.p.preview[1]==gear)
    while #savedData.wishlist>0 do G.action("wish",savedData.wishlist[1]) end
end
do
    local locations,reads=G.Client.locations,0
    G.Client.locations=function() reads=reads+1 return {[id]="bags"} end
    s.badgesRead=true
    local previous=#timers
    for i=1,20 do G.event("BAG_UPDATE_DELAYED") end
    assert(#timers==previous+1)
    timers[#timers].run()
    assert(reads==1 and G.state.pageNumber==2 and G.state.rows[1].item.id==id)
    assert(candidate(id).ownedDot:visible() and candidate(id).location=="In bags")
    s.badgesRead=nil
    G.Client.locations=locations
end
press("Prev")
while G.state.ranking do timers[#timers].run() end
assert(G.state.pageNumber==1 and #widgets==count)
-- U6, V05/V37. Save directly on the sheet without losing the list.
do
    press("Next")
    local prior=G.state.p.preview[1]
    press("Goals…")
    statRow("stamina"):press()
    local goalSlider=assert(find("Slider"))
    goalSlider:SetValue(100)
    timers[#timers].run()
    assert(G.state.pageNumber==2 and G.state.p.goals.stamina.value==100)
    goalSlider:SetValue(104)
    goalSlider:fire("OnMouseUp")
    press("Items")
    assert(G.state.pageNumber==2 and G.state.p.goals.stamina.value==104)
    press("Save build")
    local popup=has("Name the outfit").parent.parent
    local input=popup.input
    assert(input:HasFocus() and input:visible())
    input:SetText("   ")
    input:fire("OnEnterPressed")
    has("Enter a build name")
    input:SetText("My wardrobe")
    s.badgesRead=true
    G.event("BAG_UPDATE_DELAYED")
    assert(input:visible() and not popup.submit.enabled)
    timers[#timers].run()
    s.badgesRead=nil
    assert(input:HasFocus() and input:GetText()=="My wardrobe" and popup.submit.enabled)
    input:fire("OnEnterPressed")
    assert(not input:visible() and not input:HasFocus() and G.state.selectedBuild=="My wardrobe")
    assert(G.state.tab=="Equipment" and G.state.pageNumber==2 and G.state.fit.slot==1)
    assert(G.state.rows[1].item.id==id and G.state.p.preview[1]==prior)
    press("Save build")
    assert(input.highlighted=="My wardrobe")
    popup.submit:press()
    has("Replace the saved build?")
    input:fire("OnEscapePressed")
    assert(not input:visible())
    press("Save build")
    popup.submit:press()
    press("Replace")
    assert(not input:visible())
    press("Undo")
    assert(not G.state.p.preview[1])
    local calls,evaluate=0,G.evaluate
    G.evaluate=function(...) calls=calls+1 return evaluate(...) end
    press("Builds")
    local filter=has("Find a build or role").parent
    filter:SetText("xyz")
    has("No matching builds")
    filter:SetText("ward")
    assert(find("Button","My wardrobe",true))
    press("Builds")
    assert(not G.state.panel and G.state.pageNumber==2 and G.state.rows[1].item.id==id)
    assert(calls==0,"Opening or filtering personal builds reevaluated gear")
    G.evaluate=evaluate
    press("Builds")
    assert(filter:GetText()=="")
    assert(find("Button","My wardrobe",true)):press()
    assert(G.state.tab=="Equipment" and G.state.p.preview[1]==prior)
    assert(G.state.p.goals.stamina.value==104 and find("Button","Goals • 1"))
    assert(statRow("stamina").after.txt==tostring(82+id-600))
    press("Undo")
    assert(not G.state.p.preview[1] and statRow("stamina").after.txt=="90")
end
G.action("close")

-- R1, R6–R8, I6, I8, A5, V09, V16–19, V28, V39. Exercise the real
-- snapshot adapter, evaluator and window together for an enchanted item.
for key,fn in pairs(originalClient) do G.Client[key]=fn end
WOW_PROJECT_ID=18
local clientBuild="71542"
function GetBuildInfo() return "1.60.1",clientBuild,"Dec 16 2026",16001 end
function UnitLevel() return 60 end
function UnitClass() return "Paladin","PALADIN" end
function InCombatLockdown() return false end
function UnitStat(_,i) return 80,i==3 and 90 or 80 end
function UnitHealthMax() return 1000 end
function UnitArmor() return 450,500 end
function UnitHPPerStamina() return 10 end
function UnitResistance(_,school) return 0,0,school==2 and 10 or 0 end
STAMINA_BREAK=20
local head,unknownSet,missing="item:500:9999",nil,false
function GetInventoryItemLink(_,slot)
    if slot==1 then return "|H"..head.."|h[Old cap]|h" end
    if slot==4 then return "" end
end
function GetInventoryItemID() return 0 end
C_Item={
    IsItemDataCachedByID=function() return true end,
    GetItemInfo=function(ref)
        local old=type(ref)=="string" and ref:find("item:500")
        local link=old and ref or "item:"..ref
        return old and "Old cap" or "Cloth cap","|H"..link.."|h[Cap]|h",3,60,55,"","",1,
            "INVTYPE_HEAD",99,0,4,1,0,1,old and unknownSet or nil
    end,
    GetItemStats=function(link)
        if missing then return nil end
        return {ITEM_MOD_STAMINA_SHORT=8,RESISTANCE2_NAME=4,RESISTANCE0_NAME=75}
    end,
}
catalog.index.slot[1]={"hat"}
hat.stats.armor=80
G.action("open")
G.action("blank")
gearSlot(1):press()
-- Save the actual outfit without any swaps, close, then change the real
-- enchant. The loaded preview must resolve the original exact item link.
assert(not G.action("save","Before enchant change"))
G.action("close")
head="item:500:0"
G.action("open")
assert(not G.action("load","Before enchant change"))
assert(not G.state.result and G.state.summary:find("requirements unverified"))
local priorPermissions=C_PlayerInfo
C_PlayerInfo={CanUseItem=function(id) return id==500 end}
press("Refresh")
assert(G.state.result.equipment[1].enchant=="enchant:9999")
assert(G.state.result.equipment[1].link:find("item:500:9999") and not G.state.s.equipped[1].enchant)
assert(not G.state.result.equipment[1].owned and not G.state.p.preview[2])
press("Undo")
assert(not G.state.result.equipment[1].enchant)
C_PlayerInfo=priorPermissions
head="item:500:9999"
press("Refresh")
local function checkCap(tag)
    local sta=statRow("stamina")
    assert(sta.before.txt=="90" and sta.after.txt==tag.."94" and sta.diff.txt=="+4",
        "expected "..tag.."94 stamina (+4), got "..sta.after.txt.." "..sta.diff.txt)
    assert(statRow("armor").after.txt==tag.."505" and statRow("armor").diff.txt=="+5")
    assert(statRow("fireResistance").after.txt==tag.."7" and statRow("fireResistance").diff.txt=="-3")
    assert(statRow("health").after.txt=="~1040")
    assert(statRow("speed").after.txt=="?")
end
candidate(501):press()
checkCap("~")
has("enchant")
press("Goals…")
statRow("health"):press()
has("Now 1000   Preview ~1040")
press("Items")
assert(G.state.result.unresolved and not G.state.result.full and not G.state.result.totals.stamina)
statRow("stamina"):fire("OnEnter")
assert(table.concat(tips," "):find("enchant"))
item.stats.stamina=2
gearSlot(8):press()
candidate(1):press()
assert(statRow("stamina").after.txt=="~96" and statRow("health").after.txt=="~1060")
press("Restore Feet")
checkCap("~")
gearSlot(1):press()
press("Changes")
assert(statRow("stamina").diff.txt=="+4")
press("Overview")
press("Undo")
assert(statRow("stamina").after.txt=="~96")
press("Undo")
checkCap("~")
press("Undo")
assert(statRow("stamina").after.txt=="90" and statRow("stamina").diff.txt=="")
head,unknownSet="item:500:0",902
press("Refresh")
candidate(501):press()
checkCap("~")
has("set bonus")
unknownSet=nil
press("Refresh")
checkCap("")
missing=true
press("Refresh")
assert(statRow("stamina").after.txt=="?" and statRow("stamina").diff.txt=="")
has("Head stats unavailable")
-- A cache result for the displaced piece still counts after a new click.
press("Undo")
candidate(501):press()
missing=false
G.event("ITEM_DATA_LOAD_RESULT",500,true)
assert(G.state.pending,"lost the item-stat request when the player previewed a swap")
timers[#timers].run()
checkCap("")
press("Reset gear")
assert(statRow("armor").after.txt=="500")
-- Patch-day browsing still works. Only a selected piece triggers a live
-- stat read. The new amount overrides the stored one for this preview.
clientBuild="99999"
press("Refresh")
assert(G.state.s.compatible and G.state.s.unreviewed and G.state.c.byId[501]=="hat")
assert(statRow("health").before.txt=="1000" and statRow("health").after.txt=="1000")
assert(statRow("strength").before.txt=="80" and statRow("strength").after.txt=="80")
assert(statRow("fireResistance").before.txt=="10" and statRow("fireResistance").after.txt=="10")
has("Using 71542 item data")
do
    local original,reads=C_Item.GetItemStats,0
    C_Item.GetItemStats=function(link)
        if not link:find("item:501") then return original(link) end
        reads=reads+1
        return {ITEM_MOD_STAMINA_SHORT=15,RESISTANCE2_NAME=1,RESISTANCE0_NAME=80}
    end
    candidate(501):fire("OnEnter")
    assert(reads==0)
    candidate(501):press()
    assert(reads==1 and hat.stats.stamina==12 and G.state.result.equipment[1].stats.stamina==15)
    assert(statRow("stamina").after.txt=="~97" and statRow("stamina").diff.txt=="+7")
    assert(statRow("health").after.txt=="~1070")
    G.action("goal","stamina",{mode="min",value=96})
    assert(G.state.result.estimatedMatch and not G.state.result.full and G.gap(G.state,"stamina")==0)
    press("Goals • 1")
    statRow("stamina"):press()
    has("Estimated match")
    press("Items")
    assert(not G.action("save","Patch day"))
    assert(reads==1)
    press("Undo")
    assert(statRow("stamina").after.txt=="90")
    -- If the item API is unavailable, the selected catalog record is
    -- still usable as an estimate without changing the saved outfit.
    C_Item.GetItemStats=nil
    candidate(501):press()
    assert(statRow("stamina").after.txt=="~94")
    press("Undo")
    G.action("blank")
    C_Item.GetItemStats=original
end
clientBuild="71542"
press("Refresh")
assert(G.state.s.compatible and statRow("strength").after.txt=="80")
G.action("close")

-- Ground speed uses the second return even while stationary. Test an
-- unverified wearable, the real SPEED_UPDATE path, undo and no idle work.
local run=6.65
function GetUnitSpeed() return 0,run,21,2 end
BASE_MOVEMENT_SPEED=nil
item.stats.speed=8
item.unknown={speed=true}
item.speedMeaning="permanentOnFoot"
G.action("open")
G.action("blank")
gearSlot(8):press()
local rate=statRow("speed")
assert(rate.before.txt=="95%" and rate.after.txt=="95%" and rate.diff.txt=="")
candidate(1):press()
assert(rate.before.txt=="95%" and rate.after.txt=="~103%" and rate.diff.txt=="+8")
run=7.35
G.event("SPEED_UPDATE")
assert(G.state.pending)
timers[#timers].run()
assert(rate.before.txt=="105%" and rate.after.txt=="~113%" and rate.diff.txt=="+8")
press("Undo")
assert(rate.before.txt=="105%" and rate.after.txt=="105%" and rate.diff.txt=="")
run=nil
press("Refresh")
assert(rate.before.txt=="?" and rate.after.txt=="?")
G.action("close")
local timerCount=#timers
G.event("SPEED_UPDATE")
assert(timerCount==#timers)

-- U1, U7, P1–P2, V01, V23–28. Boot the real launcher with the catalog
-- unloaded. A drag, hide, resize or hover should never open the planner.
Minimap=CreateFrame("Frame",nil,UIParent)
Minimap:SetSize(144,144)
function Minimap:GetSize() return self.w,self.h end
function Minimap:GetCenter() return 500,400 end
function Minimap:HookScript(k,fn) self:SetScript(k,fn) end
function methods:RegisterForClicks(...) self.clicks={...} end
function methods:RegisterEvent(k) self.events=self.events or {} self.events[k]=true end
function methods:RegisterUnitEvent(k) self:RegisterEvent(k) end
function methods:UnregisterAllEvents() self.events={} end
function methods:SetPoint(_,a,b,x,y) self.x,self.y=x or a,y or b end
function GameTooltip:SetText(title) self.title=title end
local loads=0
GearbrewDB={version=1,minimapAngle=0,minimapNameHidden=true}
GearbrewCatalog=nil
SlashCmdList={}
C_Timer={NewTimer=function(_,fn)
    local handle={run=fn,Cancel=function(self) self.cancelled=true end}
    timers[#timers+1]=handle
    return handle
end}
C_AddOns={LoadAddOn=function(name)
    assert(name=="Gearbrew_Catalog")
    catalog.build="1.60.1.71427"
    catalog.apply71542=function(self) assert(self==catalog) end
    GearbrewCatalog=catalog
    loads=loads+1
end}
local initial=#widgets
assert(loadfile("Gearbrew/Bootstrap.lua"))("Gearbrew",G)
local events=widgets[initial+1]
events:fire("OnEvent","ADDON_LOADED","Gearbrew")
local launcher=assert(GearbrewMinimapButton)
assert(launcher.parent==Minimap and launcher:visible() and launcher.x==70 and launcher.y==0)
assert(#launcher.clicks==1 and launcher.clicks[1]=="LeftButtonUp")
assert(not GearbrewDB.minimapNameHidden)
local seal
for _,w in ipairs(widgets) do
    if w.parent==launcher then
        assert(not seal and w.texture=="Interface\\AddOns\\Gearbrew\\Media\\Gearbrew.tga")
        seal=w
    end
end
assert(seal:visible() and seal.w==32 and seal.h==32 and launcher.w==28 and launcher.h==28)
launcher:fire("OnEnter")
assert(GameTooltip.title=="Gearbrew" and #tips==2 and tips[2]:find("Drag"))
launcher:fire("OnLeave")
assert(not GameTooltip.owner)
launcher:press("RightButton")
assert(not G.state.open and not GearbrewDB.minimapNameHidden)
function launcher:GetCenter() return 500,300 end
function launcher:SetUserPlaced(v) assert(not v) end
launcher:fire("OnEnter")
assert(GameTooltip.owner==launcher and GameTooltip.title=="Gearbrew" and tips[1]:find("open"))
launcher:fire("OnMouseDown")
launcher:fire("OnDragStart")
assert(not GameTooltip.owner)
launcher:fire("OnDragStop")
launcher:press()
assert(GearbrewDB.minimapAngle==270 and math.abs(launcher.x)<1e-6 and launcher.y==-70)
Minimap:SetSize(180,180)
Minimap:fire("OnSizeChanged")
assert(launcher.y==-88)
SlashCmdList.GEARBREW("minimap")
assert(not launcher:visible() and GearbrewDB.minimapHidden)
SlashCmdList.GEARBREW("minimap reset")
assert(launcher:visible() and launcher.x<0 and launcher.y>0 and not GearbrewDB.minimapAngle)
assert(not G.state.open and loads==0 and not next(events.events) and #timers==timerCount)
launcher:fire("OnMouseDown")
launcher:press()
assert(G.state.open and G.state.tab=="Equipment" and GearbrewWindow:IsShown() and loads==1)
press("Discover")
press("Options")
press("Hide minimap icon")
assert(not launcher:visible() and GearbrewDB.minimapHidden)
press("Options")
press("Show minimap icon")
assert(launcher:visible() and not GearbrewDB.minimapHidden)
launcher:fire("OnEnter")
assert(tips[1]:find("close"))
launcher:fire("OnMouseDown")
launcher:press()
assert(not G.state.open and not GearbrewWindow:IsShown() and not GameTooltip.owner)
assert(not next(events.events) and loads==1)
