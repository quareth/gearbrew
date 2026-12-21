-- The compact sheet stays mounted beside the item list. Expanded categories
-- reuse the same rows. The six schools are visible in every category.
local _,G = ...
local W = G.Widgets
local Character = {}
G.Character = Character

local names = {"Overview","Melee","Ranged","Spell","Defense","Recovery","Ratings","More ratings"}
local S=G.Situations
local metric,area="Main-hand hit",nil
local groups = {
    Melee={"mainRange","mainSpeed","offRange","offSpeed","attackPower","hit","offHandHit","crit",
        "haste","expertise","offHandExpertise"},
    Ranged={"rangedRange","rangedInterval","rangedPower","rangedHit","rangedCrit","rangedHaste","rangedExpertise"},
    Spell={"spellDamage","healing","spellHit","spellCrit","spellHaste","mp5","arcaneDamage","fireDamage",
        "frostDamage","holyDamage","natureDamage","shadowDamage","spellPenetration"},
    Defense={"health","armor","defense","dodge","parry","block","blockValue","stamina","agility"},
    Recovery={"health","mana","hp5","mp5","spirit","intellect","stamina","speed"},
    Ratings={"critRating","hitRating","offHandHitRating","hasteRating","expertiseRating","offHandExpertiseRating",
        "rangedCritRating","rangedHitRating","rangedHasteRating","rangedExpertiseRating"},
    ["More ratings"]={"spellHitRating","spellCritRating","spellHasteRating","dodgeRating","parryRating",
        "blockRating","defenseRating"},
}
local resist = {"arcaneResistance","fireResistance","frostResistance","natureResistance","shadowResistance","holyResistance"}
local schools = {arcaneResistance="Arcane",fireResistance="Fire",frostResistance="Frost",natureResistance="Nature",
    shadowResistance="Shadow",holyResistance="Holy"}
local schoolIcons = {
    arcaneResistance="Spell_Arcane_Blast",fireResistance="Spell_Fire_FlameBolt",
    frostResistance="Spell_Frost_FrostBolt02",natureResistance="Spell_Nature_Lightning",
    shadowResistance="Spell_Shadow_ShadowBolt",holyResistance="Spell_Holy_HolyBolt",
}
local short = {
    spellPenetration="Spell pen.",attackPower="Attack power",rangedPower="Ranged AP",rangedExpertise="Expertise",defense="Defense",
    offHandHit="Off-hand hit",offHandExpertise="Off-hand exp.",mp5="Mana / 5 sec",hp5="Health / 5 sec",
    mainRange="Main hand",mainSpeed="Swing time",offRange="Off hand",offSpeed="Off-hand time",
    rangedRange="Ranged",rangedInterval="Shot time",
}
local weaponSlot = {mainRange=16,mainSpeed=16,offRange=17,offSpeed=17,rangedRange=18,rangedInterval=18}
local panel,category,changes,more,heading
local rows,group,page = {},"Overview",1
local maxRows = 16

local melee={"attackPower","crit","hit","spellDamage","spellCrit","spellHit","healing"}
local ranged={"rangedPower","rangedCrit","rangedHit","spellDamage","spellCrit","spellHit","healing"}
local caster={"spellDamage","spellCrit","spellHit","healing","spellHaste","mp5","spellPenetration"}
local function overview(s,spec)
    local list={"health",s.stats.resource and "resource" or "mana","strength","agility","stamina","intellect",
        "spirit","armor"}
    local stats=G.casterRole(s.class,spec) and caster or s.class=="HUNTER" and ranged or melee
    for _,key in ipairs(stats) do list[#list+1]=key end
    list[#list+1]="speed"
    return list
end

-- The sheet and its goal editor share display estimates. Goal checks
-- still compare verified totals from the evaluator.
function Character.values(st,key)
    local s,r = st.s,st.result
    local old,preview,delta,estimated = G.displayStat(s,r,key)
    if weaponSlot[key] then
        old = s.weapons and s.weapons[key]
        local slot = weaponSlot[key]
        if not r or r.unresolved or s.equipped[slot]~=r.equipment[slot] then return old end
        local power = slot==18 and "rangedPower" or "attackPower"
        local haste = slot==18 and "rangedHaste" or "haste"
        local affected = key:find("Range") and power or haste
        if r.unknown[affected] or (r.delta[affected] or 0)~=0 then return old end
        return old,old
    end
    if not r then return old end
    local approximate = st.projection and st.projection[key]
    if not approximate and r.estimate then approximate=r.estimate[key] end
    if old and approximate then return old,approximate,approximate-old,true end
    return old,preview,delta,estimated
end

local function format(key,value,delta,precise)
    if value==nil then return "?" end
    if type(value)=="string" then return value end
    local percent=G.stats[key] and G.stats[key].unit=="%"
    local unit = percent and (delta and " pp" or "%") or weaponSlot[key] and " s" or ""
    local number = string.format(precise and "%.8g" or "%.2f",value)
    if not precise then
        number=number:gsub("0+$",""):gsub("%.$","")
        if value~=0 and tonumber(number)==0 then number=value>0 and "<0.01" or ">-0.01" end
    end
    return (delta and value>0 and number:sub(1,1)~="<" and "+" or "")..number..unit
end

local function populate(w,st,key)
    w.key,w.filtered=key,false
    if not key then w:Hide() w.lines=nil return end
    local base = key:gsub("Rating$","")
    local name = key=="resource" and st.s.resource or schools[key] or short[base] or
        G.stats[base] and G.stats[base].label or key
    if key=="speed" and st.s.movement and st.s.movement.offFoot then name="Ground speed" end
    if group=="Changes" and key~=base then name=name.." rating" end
    local before,after,delta,estimate = Character.values(st,key)
    local flagged = estimate and "~" or ""
    local label = G.stats[key] and G.stats[key].label or name
    local lines = {label,"Equipped   "..format(key,before,false,true),
        "Preview   "..flagged..format(key,after,false,true)}
    if delta and delta~=0 then lines[#lines+1]="Change   "..format(key,delta,true,true) end
    if key=="mp5" and st.s.baseMP5 then
        lines[#lines+1]="The sheet shows combat regen. Equipped base mana / 5 sec   "..format(key,st.s.baseMP5)
    elseif key=="resource" and st.s.energyRegen then
        lines[#lines+1]="Equipped energy / sec   "..format(key,st.s.energyRegen)
    end
    if schools[key] then
        local school=key:match("^(.*)Resistance$")
        local raw=st.s.baseResistance and st.s.baseResistance[school]
        if raw then lines[#lines+1]="Base resistance   "..raw end
        lines[#lines+1]="The sheet shows effective resistance."
    end
    if st.s.compatible==false then
        lines[#lines+1]=st.s.warning or "Update Gearbrew to preview changes on this build."
    elseif key=="speed" and st.s.movement then
        local movement=st.s.movement
        lines[#lines+1]="Current ground rate relative to normal running (100%), even at rest."
        if movement.reason then lines[#lines+1]=movement.reason end
        if estimate then
            lines[#lines+1]="~ Keeps other movement modifiers fixed. Permanent speed is unverified."
            if st.result.modeledSpeed then lines[#lines+1]=G.speedAssumption end
        elseif before and not after and not movement.offFoot then
            lines[#lines+1]=st.result and st.result.issue or "This change cannot be predicted reliably."
        end
    elseif estimate and st.result.estimate then
        lines[#lines+1]="~ Estimated from readable stats. Unverified effects can change this total."
        if st.result.issue then lines[#lines+1]=st.result.issue end
    elseif estimate and st.result.provisional then
        lines[#lines+1]=st.s.catalogNotice or "Estimated change. Check the in-game item tooltip."
    elseif estimate then
        lines[#lines+1]="~ Based on the client’s attribute bonuses. Modifiers can change this total."
    elseif after==nil then
        lines[#lines+1]=st.result and st.result.missingStats and st.result.issue or
            "An equipped value or the effect of this swap is unverified."
    end
    if G.stats[key] then
        w.filtered=st.fit.stat==key
        lines[#lines+1]=st.panel=="goals" and "Click to edit this goal." or
            w.filtered and "Click to show all stats." or "Click to find items with this stat."
    end
    w.lines=lines
    w.label:SetText(name)
    if w.filtered then w.label:SetTextColor(.51,.08,.03)
    else w.label:SetTextColor(.18,.085,.035) end
    w.accent:SetShown(w.filtered)
    w.before:SetText(format(key,before))
    w.after:SetText(flagged..format(key,after))
    if delta and math.abs(delta)>0.00000001 then
        w.diff:SetText((format(key,delta,true):gsub(" pp$","")))
        W.difference(w.diff,delta)
    elseif key=="speed" and delta==0 and st.result.modeledSpeed then
        w.diff:SetText("0")
        w.diff:SetTextColor(.33,.21,.13)
    else
        w.diff:SetText("")
    end
    w:Show()
end

local function bonusValue(field,value)
    field:SetText(value)
    if value=="—" or value=="0" or value=="0%" then field:SetTextColor(.5,.36,.22)
    else field:SetTextColor(.18,.085,.035) end
end

local function targetRow(w,row)
    local target=row.target
    local hit=metric=="Main-hand hit" or metric=="Ranged hit"
    local raw=metric=="Raw swing estimate"
    local function amount(v,delta)
        if not delta and (raw or v==0) then return format("",v) end
        return format("",v,true)..(v and metric=="Damage %" and "%" or "")
    end
    local lines={target..(area and " • "..area or "")}
    if raw then
        lines[#lines+1]="Estimated main-hand average before armor. Uses the weapon's base range and sheet AP."
        lines[#lines+1]="Adds matching AP before the damage modifier. Excludes crits, forms, procs and flat weapon effects."
    else
        lines[#lines+1]="Known passive bonuses only. Other gear stats stay on the main sheet."
    end
    if hit then
        lines[#lines+1]="Extra damage on a 100-point raw hit before armor. No crits, procs or ability scaling."
        lines[#lines+1]="Extra AP x base weapon seconds / 14, then apply the damage bonus."
    elseif metric=="Spell damage" then
        lines[#lines+1]="Up to this much additional spell damage. Actual scaling depends on the spell."
    end
    local function side(name,v,speed,bonus,region)
        lines[#lines+1]=name.."   "..amount(v)..(speed and "   •   "..speed.." s" or "")
        for _,part in ipairs({bonus or false,region or false}) do
            if part then
                for _,line in ipairs(part.lines) do lines[#lines+1]=line end
            end
        end
    end
    side("Equipped",row.before,row.from,row.worn,row.wornArea)
    side("Preview",row.after,row.to,row.tried,row.triedArea)
    if not row.before or not row.after then
        lines[#lines+1]="? Missing or disputed inputs. Check weapon data, power and preview availability."
    end
    w.lines=lines
    bonusValue(w.before,amount(row.before))
    bonusValue(w.after,amount(row.after))
    w.diff:SetText(row.delta~=0 and amount(row.delta,true) or "")
    W.difference(w.diff,row.delta or 0)
    -- A proc, spell or other conditional can be relevant even with zero passive hit damage.
    w.detail:SetShown(row.worn~=nil or row.tried~=nil)
end

local function changed(st)
    local list,unknown = {},{}
    for _,key in ipairs(G.statKeys) do
        if not schools[key] then
            local before,after,delta = Character.values(st,key)
            if delta and math.abs(delta)>0.00000001 then list[#list+1]=key
            elseif before and not after then unknown[#unknown+1]=key end
        end
    end
    for _,key in ipairs(unknown) do list[#list+1]=key end
    return list
end

local function build(parent,enter,pick,redraw)
    panel=W.place(CreateFrame("Frame",nil,parent),273,60,272,515)
    W.fill(panel,0,26,272,489,1,.95,.75,.115)
    W.fill(panel,161,27,60,479,.42,.18,.04,.095)
    W.fill(panel,6,49,260,1,.32,.14,.05,.6)
    category=W.button(panel,0,0,161,"Overview…",function()
        pick("Character stats",names,function(value)
            group,page=value,1
            redraw()
        end)
    end)
    changes=W.button(panel,164,0,108,"Changes",function()
        group,page=group=="Changes" and "Overview" or "Changes",1
        redraw()
    end)
    heading=W.ink(panel,7,30,96,19,"GameFontNormalSmall")
    W.ink(panel,105,30,55,19,"GameFontNormalSmall","RIGHT"):SetText("Equipped")
    W.ink(panel,161,30,58,19,"GameFontNormalSmall","RIGHT"):SetText("Preview")
    W.ink(panel,220,30,46,19,"GameFontNormalSmall","RIGHT"):SetText("+/-")
    W.fill(panel,6,342,260,1,.38,.16,.03,.62)
    W.fill(panel,6,371,260,1,.38,.16,.03,.62)
    W.fill(panel,6,343,260,28,.32,.13,.04,.13)
    W.ink(panel,8,342,256,29,"QuestTitleFont","CENTER"):SetText("Resistances")
    for i=1,maxRows+#resist do
        local y=i<=maxRows and 52+(i-1)*22 or 374+(i-maxRows-1)*22
        local w=W.place(CreateFrame("Button",nil,panel),0,y,272,22)
        if i%2==1 then w.stripe=W.fill(w,0,0,272,22,.31,.16,.06,.065) end
        w.accent=W.fill(w,1,2,3,18,.54,.10,.03,.96)
        local school=resist[i-maxRows]
        if school then
            W.icon(w,7,4,14)
            w.icon:SetTexture("Interface\\Icons\\"..schoolIcons[school])
            w.rim:SetVertexColor(.4,.22,.11)
        end
        local x=school and 27 or 7
        w.label=W.ink(w,x,0,106-x,22)
        w.before=W.ink(w,106,0,54,22,"GameFontHighlight","RIGHT")
        w.before:SetTextColor(.32,.20,.11)
        w.after=W.ink(w,161,0,58,22,"GameFontHighlight","RIGHT")
        w.diff=W.ink(w,220,0,46,22,"GameFontHighlightSmall","RIGHT")
        w:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight","ADD")
        w:SetScript("OnClick",function(self)
            if self.lines and G.stats[self.key] then
                if panel.editGoal then panel.editGoal(self.key)
                elseif self.filtered then G.action("fitStat")
                else G.action("fitStat",self.key) end
            end
        end)
        w:SetScript("OnEnter",enter)
        w:SetScript("OnLeave",W.leave)
        rows[i]=w
    end
    more=W.button(panel,6,317,260,"",function() page=page+1 redraw() end)
    panel.divider=W.flourish(panel,74,322,124)
    panel.none=W.ink(panel,8,65,256,24,"GameFontHighlight","CENTER")
    panel.none:SetText("No other stat changes")
end

function Character.hide()
    if not panel or not panel:IsShown() then return end
    for _,w in ipairs(rows) do W.leave(w) w.lines=nil end
    panel:Hide()
end

function Character.view()
    return {group=group,page=page,metric=metric,area=area}
end

function Character.show(parent,st,enter,pick,redraw,editGoal)
    if not panel then build(parent,enter,pick,redraw) end
    panel.editGoal=st.panel=="goals" and editGoal or nil
    local list=groups[group] or (group=="Changes" and changed(st) or overview(st.s,st.p.role or st.s.spec))
    -- Use the divider space for four more clickable rows on Overview.
    -- Only reposition the existing widgets when crossing between layouts.
    local limit=group=="Overview" and maxRows or group=="Spell" and #groups.Spell or 12
    if panel.limit~=limit then
        panel.limit=limit
        local h=limit==maxRows and 18 or 22
        for i=1,maxRows do
            local w=rows[i]
            W.place(w,0,52+(i-1)*h,272,h)
            if w.stripe then w.stripe:SetSize(272,h) end
            w.accent:SetSize(3,h-4)
            w.label:SetSize(99,h)
            w.before:SetSize(54,h)
            w.after:SetSize(58,h)
            w.diff:SetSize(46,h)
        end
    end
    local pages=math.max(1,math.ceil(#list/limit))
    if page>pages then page=1 end
    W.caption(category,(group=="Changes" and "More stats" or group).."…")
    W.caption(changes,group=="Changes" and "Overview" or "Changes")
    heading:SetText(group:lower():find("ratings") and "Rating" or "Stat")
    panel.none:SetShown(#list==0)
    more:SetShown(pages>1)
    panel.divider:SetShown(pages==1 and limit==12)
    if pages>1 then W.caption(more,"More changes  "..page.."/"..pages) end
    for i=1,maxRows do
        local entry=i<=limit and list[(page-1)*limit+i] or nil
        populate(rows[i],st,entry)
    end
    for i,k in ipairs(resist) do populate(rows[maxRows+i],st,k) end
    panel:Show()
end

-- Equipment and Discover reuse one compact column. Selecting an area filters
-- gear. The separate area selector only changes the target comparison.
local bonuses
local shortArea={["Forest / grassland"]="Forest / grass",["Cities / strongholds"]="Cities / forts"}
local function buildBonuses(parent,enter,pick,redraw,selectBonus)
    local b=CreateFrame("Frame",nil,parent)
    bonuses=b
    b.rows={}
    W.fill(b,0,26,250,489,1,.95,.75,.115)
    W.fill(b,151,27,51,178,.42,.18,.04,.095)
    W.fill(b,174,209,76,300,.42,.18,.04,.095)
    b.metric=W.button(b,0,0,141,"",function()
        pick("Compare target bonuses",S.metrics,function(value) metric=value redraw() end)
    end)
    b.area=W.button(b,144,0,106,"",function()
        local options={"No area bonus"}
        for _,key in ipairs(S.areas) do options[#options+1]=key end
        pick("Add to target bonuses",options,function(value)
            area=value~="No area bonus" and value or nil
            redraw()
        end)
    end)
    local function header(y,label,split,width)
        W.fill(b,2,y+22,246,1,.32,.14,.05,.6)
        W.ink(b,6,y,split-6,22,"Fancy14Font"):SetText(label)
        W.ink(b,split,y,width-2,22,"GameFontNormalSmall","RIGHT"):SetText("Equipped")
        W.ink(b,split+width,y,width-2,22,"GameFontNormalSmall","RIGHT"):SetText("Preview")
    end
    header(27,"Targets",99,52)
    W.ink(b,204,27,41,22,"GameFontNormalSmall","RIGHT"):SetText("+/-")
    W.fill(b,2,208,246,22,.32,.13,.04,.1)
    header(208,"Areas & time",98,75)
    local function filter(self)
        if not self.lines or not self.target then return end
        if self.filtered then selectBonus(nil) else selectBonus(self.target) end
    end
    local function add(i,y,h,name,split,width,creature)
        local w=W.place(CreateFrame("Button",nil,b),0,y,250,h)
        b.rows[#b.rows+1]=w
        if i%2==1 then W.fill(w,0,0,250,h,.31,.16,.06,.055) end
        w.accent=W.fill(w,0,1,3,h-2,.54,.10,.03,.96)
        w.label=W.ink(w,6,0,split-8,h,"GameFontHighlightSmall")
        w.label:SetText(shortArea[name] or name or "Other")
        w.target=name
        w.before=W.ink(w,split,0,width-2,h,"GameFontHighlightSmall","RIGHT")
        w.after=W.ink(w,split+width,0,width-2,h,"GameFontHighlightSmall","RIGHT")
        if creature then
            w.diff=W.ink(w,204,0,41,h,"GameFontHighlightSmall","RIGHT")
            w.detail=W.fill(w,91,7,3,3,.48,.19,.02,.9)
        end
        if name then
            w:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight","ADD")
            w:SetScript("OnClick",filter)
        end
        w:SetScript("OnEnter",enter)
        w:SetScript("OnLeave",W.leave)
    end
    for i=1,#S.targets+1 do add(i,52+(i-1)*17,17,S.targets[i],99,52,true) end
    for i,name in ipairs(S.areas) do add(i,235+(i-1)*16,16,name,98,75,false) end
end

local function areaRow(w,before,after)
    local lines={w.target}
    local function side(field,totals,title)
        local effect=totals and totals[w.target]
        local text=effect and effect.label or (totals and "—" or "?")
        bonusValue(field,text)
        if effect then
            lines[#lines+1]=title
            for _,line in ipairs(effect.lines) do lines[#lines+1]=line end
        elseif not totals then lines[#lines+1]=title.."   Unknown" end
    end
    side(w.before,before,"Equipped")
    side(w.after,after,"Preview")
    w.lines=lines
end

function Character.hideBonuses()
    if not bonuses then return end
    W.leave(bonuses.metric)
    W.leave(bonuses.area)
    for _,w in ipairs(bonuses.rows) do W.leave(w) w.lines=nil end
    bonuses.snapshot,bonuses.result=nil,nil
    bonuses:Hide()
end

function Character.showBonuses(parent,x,st,enter,pick,redraw,selectBonus)
    if not bonuses then buildBonuses(parent,enter,pick,redraw,selectBonus) end
    local b=bonuses
    local view=st.targetView
    if view then
        if view.group then
            group,page,metric,area=view.group,view.page,view.metric,view.area
        else
            area=view.area and view.key or nil
            metric=view.metric or (st.s.class=="HUNTER" and "Ranged hit" or "Main-hand hit")
        end
        st.targetView=nil
    end
    local filter=(st.tab=="Equipment" and st.fit or st.p.query).situation
    -- Paging, starring or opening Builds keeps the same two evaluated outfits.
    if b.snapshot==st.s and b.result==st.result and b.metricKey==metric and b.areaKey==area
        and b.active==filter and b.tab==st.tab then return end
    b.snapshot,b.result,b.active,b.tab=st.s,st.result,filter,st.tab
    b.metricKey,b.areaKey=metric,area
    W.place(b,x,60,250,515)
    W.caption(b.metric,metric.."…")
    if metric=="Main-hand hit" or metric=="Ranged hit" then
        b.metric.tooltipText="Extra damage on a 100-point hit before armor."
    else
        b.metric.tooltipText=metric.." • Choose what to compare against each target."
    end
    W.caption(b.area,(shortArea[area] or area or "No area").."…")
    b.area.tooltipText=(area or "No area bonus").." • Add an area to the target comparison."
    local oldPower,newPower
    if metric=="Raw swing estimate" then oldPower,newPower=Character.values(st,"attackPower") end
    local targets,before,after=S.compare(st,metric,area,oldPower,newPower)
    for i,w in ipairs(b.rows) do
        W.leave(w)
        if targets[i] then targetRow(w,targets[i]) else areaRow(w,before,after) end
        if st.s.unreviewed then
            w.lines[#w.lines+1]="Estimated from catalog bonuses. Check the in-game item tooltip."
        end
        w.filtered=w.target~=nil and w.target==filter
        w.accent:SetShown(w.filtered)
        if w.filtered then w.label:SetTextColor(.51,.08,.03)
        else w.label:SetTextColor(.18,.085,.035) end
        if w.target then
            w.lines[#w.lines+1]=w.filtered and "Click to clear the filter." or "Click to find matching gear."
        end
    end
    b:Show()
end
