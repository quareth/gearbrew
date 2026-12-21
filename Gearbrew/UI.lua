-- Widgets are allocated on first use. One pool serves every catalog page,
-- the suggested swaps and the preview. No update script or tooltip-time reads.
local _, G = ...
local UI = {}
G.UI = UI

local W, H, N = 1140, 642, 12
local itemsX = W-326
local widgets = G.Widgets
local position, text, button = widgets.place, widgets.ink, widgets.button
local click, caption, enabled, unhover = widgets.click, widgets.caption, widgets.enable, widgets.leave
local summary, partners = nil, {}
local equipment,aside,divider,reset,sharing,saving,goals,saveButton
local frame, picker, slider, quantity, library, buildsButton, status, pageNote, prev, nextPage
local controls, rows, views, tabs, choices = {}, {}, {}, {}, {}
local state, view, editStat, page, controlCount, syncing
local notes, details = {}, {}
local lastTab, waiting
local shortcuts = {}
local equippedLabel,discoverFind,undoButton,searchAction
local function str(value) return tostring(value or "") end
local function label(k) return G.stats[k] and G.stats[k].label or k end
local function effect(k) return G.effects[k] or k end
local function slotName(k) return G.slots[k] or "Slot " .. str(k) end
local function sorted(t)
    local keys = {}
    for k in pairs(t or {}) do keys[#keys+1] = k end
    table.sort(keys)
    return keys
end
local function number(v)
    if v == nil then return "?" end
    return string.format("%.8g", v)
end
local function amount(k, v, diff, estimate)
    if v == nil then return "?" end
    local unit = G.stats[k] and G.stats[k].unit or ""
    if diff and unit == "%" then unit = " pp" end
    return (estimate and "~" or "") .. (diff and v > 0 and "+" or "") .. number(v) .. unit
end
local edit = widgets.edit
local function send(name,a,b)
    return function() G.action(name,a,b) end
end
local function ready()
    return state and not state.paused and not state.pending and state.s and G.Client.safe()
end
local function modal(level)
    local shade=position(CreateFrame("Frame",nil,frame),0,0,W,H)
    shade:SetFrameLevel(frame:GetFrameLevel()+level)
    shade:EnableMouse(true)
    widgets.fill(shade,5,5,W-10,H-10,.15,.07,.025,.5)
    shade.panel=CreateFrame("Frame",nil,shade)
    shade.panel:EnableMouse(true)
    return shade
end
-- Fit the original list once. Keep the search field and results still as
-- the player types. Simple choices such as a lock need no search field.
local function fitPicker(count)
    local search,paged=count>5,count>N
    local top=search and 79 or 50
    local foot=top+math.min(count,N)*28+9
    local height=foot+43
    position(picker.panel,(W-452)/2,math.floor((H-height)/2),452,height)
    widgets.page(picker.panel)
    picker.search:SetShown(search)
    picker.find:SetShown(search)
    for i,b in ipairs(choices) do position(b,18,top+(i-1)*28,416,24) end
    position(picker.back,18,foot,94,24):SetShown(paged)
    position(picker.more,340,foot,94,24):SetShown(paged)
    position(picker.count,127,foot,198,24)
    position(picker.divider,167,foot+5,118,14)
end
-- Searchable picker used for every long list, including role-specific stat choices.
local function choose(title,options,fn)
    local query, start = "",1
    fitPicker(#options)
    local function draw()
        local found = {}
        for _,pair in ipairs(options) do
            if string.find(string.lower(pair[1]),query,1,true) or pair.alias and pair.alias:find(query,1,true) then
                found[#found+1] = pair
            end
        end
        for i,b in ipairs(choices) do
            local pair = found[start+i-1]
            b.run = nil
            if pair then
                caption(b,pair[1])
                b.run = function() picker:Hide() fn(pair[2]) end
                b:Show()
            else b:Hide() end
        end
        enabled(picker.back,start>1)
        enabled(picker.more,start+#choices<=#found)
        local showCount=#options>N or query~="" or #found==0
        picker.divider:SetShown(not showCount)
        picker.count:SetShown(showCount)
        picker.count:SetText(#found==0 and "No matching options" or
            start .. "–" .. math.min(#found,start+#choices-1) .. " of " .. #found)
    end
    picker.heading:SetText(title)
    picker.back.run = function() start = start - #choices draw() end
    picker.more.run = function() start = start + #choices draw() end
    picker.find:SetScript("OnTextChanged",nil)
    picker.find:SetText("")
    picker.find:SetScript("OnTextChanged",function(self)
        query,start = string.lower(self:GetText()),1
        draw()
    end)
    picker:Show()
    draw()
end
local function options(list,fmt,first)
    local out = first and {{first}} or {}
    for _,k in ipairs(list) do out[#out+1] = {fmt and fmt(k) or k,k} end
    return out
end
-- Both pickers show the common spell stats on the first page. Leave the
-- canonical stat order alone for saved plans, change summaries and exports.
local function statOptions(first)
    local choices,seen=first and {{first}} or {},{}
    local function add(key)
        if seen[key] then return end
        seen[key]=true
        local alias=key=="spellDamage" and "spell power spell dmg" or key=="mp5" and "mp5"
        choices[#choices+1]={label(key),key,alias=alias}
    end
    for _,key in ipairs({"crit","hit","speed","spellDamage","spellCrit","spellHit","healing","spellHaste","mp5","attackPower"}) do
        add(key)
    end
    for _,key in ipairs(G.statKeys) do add(key) end
    return choices
end
local function armorMenu(run)
    choose("Armor type",options(G.armorTypes,nil,"All armor types"),run)
end
local function situationMenu(run)
    local s=G.Situations
    local list={{"Any creature or area"}}
    local index=state.c.index.situation or {}
    local function add(keys,prefix)
        for _,key in ipairs(keys) do
            if index[key] then list[#list+1]={prefix..key,key} end
        end
    end
    add(s.targets,"Vs. ")
    add(s.areas,"Area / time • ")
    add(s.families,"Family • ")
    choose("Creature, area or time",list,run)
end
local function selectStat(key)
    editStat,view,page = key,"Items",1
    G.action("filter","stat",key)
end
local function chooseStat()
    choose("Find a stat",statOptions("Any stat"),selectStat)
end
local function selectView(name)
    if not ready() then return end
    view,page = name,1
    UI.render(state)
end
-- Within one paint several rows can mention the same item, e.g. two
-- suggestions and a replacement slot. Metadata is discarded after painting.
local metadata
local function itemName(item)
    if not item then return "Unavailable" end
    local cached = metadata and metadata[item]
    if not cached then
        cached = {G.Client.metadata(item)}
        if not cached[1] or not cached[2] or not cached[3] then G.requestVisible(item) end
        if metadata then metadata[item] = cached end
    end
    -- Only the adapter can validate an exact item or spell link.
    return cached[1] or item.name or "Item "..str(item.id or item.key),cached[2],cached[3]
end
local function lookup(key)
    if type(key) == "table" then key = key.key end
    if key then return G.resolve(state.c,state.s,key) end
end
local function changeNames(changes)
    local names = {}
    for _,slot in ipairs(sorted(changes)) do
        local key = changes[slot]
        local name = key==G.emptySlot and "Empty" or itemName(lookup(key))
        if type(key) == "table" and key.enchant then name = name .. " + " .. itemName(lookup(key.enchant)) end
        names[#names+1] = slotName(slot) .. " • " .. name
    end
    return table.concat(names, "  /  ")
end
local function source(route)
    if metadata and metadata[route] then return metadata[route] end
    local clue = (G.Client.source and G.Client.source(route)) or route.label
    if clue then clue=clue:gsub(" → "," · ") end
    if metadata then metadata[route] = clue end
    return clue
end
local allSources={}
local function wishesOpen()
    return state.tab=="Equipment" and state.panel=="wishlist" or state.tab~="Equipment" and view=="Wishlist"
end
local function sourceQuery()
    if wishesOpen() or state.tab=="Equipment" and state.panel~="combinations" then return allSources end
    return state.p.query.ownedOnly and allSources or state.p.query
end
local function clueFor(item)
    if not item then return "Item unavailable" end
    local clue,route=G.source(item,sourceQuery(),state.c,state.s)
    if not route and not clue then clue,route=G.source(item,allSources,state.c,state.s) end
    if route then return source(route),route end
    -- Inventory location is not an acquisition route.
    return clue and clue:find("^Known source") and clue or "Source unknown"
end
local function origin(item)
    local clue,route=clueFor(item)
    if not route then return clue end
    -- Preserve the full observation and recipe in the tooltip. A recipe's
    -- localized name often just repeats the item on the line above.
    if route.kind=="Craft" then return clue:match("^(.-) · ") or clue end
    clue=clue:gsub(" · seen %d+",""):gsub(" · check rep",""):gsub("^Quest reward · ","Quest · ")
    if route.kind=="Dungeon" or route.kind=="Raid" then
        clue=clue:gsub(" · check source$",""):gsub(" · NPC #%d+$","")
    elseif clue=="PvP · check rank rewards" then return "PvP rank rewards" end
    if route.uiMapID then
        local place=clue:match("%) · (.+)$")
        if place then
            local who=clue:match("^(.-) · map %d+") or clue:match("^(.-) %(")
            if who then return place.." · "..who end
        end
    end
    return clue
end
local function changes(result,key,brief)
    if not result then return "Comparison unavailable" end
    local parts, took = {}, {}
    local function add(k)
        if not k or took[k] then return end
        took[k] = true
        local _,_,n,estimate = G.displayStat(state.s,result,k)
        if n then
            parts[#parts+1] = amount(k,n,true,estimate) .. " " .. label(k)
        elseif result.unknown[k] then
            parts[#parts+1] = label(k) .. " unknown"
        end
    end
    add(key)
    if result.groundDelta and (result.groundDelta~=0 or result.modeledSpeed) then add("speed") end
    local goals = sorted(state.p.goals)
    for _,k in ipairs(goals) do
        if result.delta[k] and result.delta[k]<0 then add(k) end
    end
    local keys = sorted(result.delta)
    for _,k in ipairs(keys) do if result.delta[k]<0 then add(k) end end
    for _,k in ipairs(goals) do
        if result.delta[k] and result.delta[k]>0 then add(k) end
    end
    local focused=key and #parts or 2
    for _,k in ipairs(keys) do if result.delta[k]>0 then add(k) end end
    if #parts==0 then return result.unresolved and "Stats unverified" or "No known change" end
    local full = table.concat(parts,"   ")
    if brief then return full,table.concat(parts,"   ",1,math.min(#parts,2,math.max(1,focused))) end
    if #parts>2 then return full,table.concat(parts,"   ",1,2).."  …" end
    return full
end
local locationLabels={equipped="Equipped",bags="In bags",bank="In bank",both="In bags and bank"}
local function ownership(item)
    local where=G.itemLocation(state.s,item)
    if item.kind~="enchant" and item.id and type(where)~="string" then
        for _,worn in pairs(state.s.equipped) do
            if worn.id==item.id then return "Equipped",true end
        end
    end
    if type(where)=="number" then
        local hours=math.max(0,math.floor((time()-where)/3600))
        local age=hours>=24 and math.floor(hours/24).."d" or hours>0 and hours.."h" or "<1h"
        return "Last seen in bank "..age.." ago • unconfirmed"
    end
    return locationLabels[where] or "Ownership unknown",locationLabels[where]~=nil
end
local function projectedGap(k,r,goal)
    if k~="speed" or not r or not r.groundDelta or not goal or goal.mode~="min" then return end
    local movement=state.s.movement
    if movement and (movement.offFoot or movement.observed==0) then return end
    local _,preview=G.displayStat(state.s,r,k)
    if not preview then return end
    local gap=goal.value-preview
    if gap>0 then return amount(k,gap,true,true).." needed" end
    return "Estimate reaches target"
end
local function gapText(k,r,gap,met)
    if gap>0 then return amount(k,gap,true,r.provisional).." needed" end
    return r.provisional and "Estimated match" or met
end
local function compareLine(k,r)
    local goal = state.p.goals[k]
    local current,proposed,_,estimate=G.displayStat(state.s,r,k)
    local now = amount(k,current)
    local planned = amount(k,proposed,false,estimate)
    local value = now .. " to " .. planned
    if goal and goal.mode=="min" then
        local gap = r and not r.unknown[k] and r.gaps[k]
        local verdict = projectedGap(k,r,goal) or "Unknown"
        if gap then verdict = gapText(k,r,gap,"Met") end
        value = value .. "    Min " .. amount(k,goal.value) .. "    " .. verdict
    elseif goal then value = value .. "    Maximize" end
    local school = k:match("^(.*)Resistance$")
    if school and state.s.baseResistance and state.s.baseResistance[school] then
        value = value .. "    Base " .. number(state.s.baseResistance[school])
    end
    return value
end
local function match(r)
    if not r then return "Unavailable" end
    if not next(state.p.goals) and not next(state.p.required) then return "Preview" end
    if r.full then return state.s.sheetWarning and "Meets sheet goals" or "Meets goals" end
    if r.estimatedMatch then return "Estimated match" end
    for k in pairs(state.p.goals) do if r.unknown[k] then return "Unverified" end end
    return "Partial"
end

-- Details use the same twelve rows. No fetch, evaluation or inventory scan on hover.
local function itemDetails(tip,w)
    local item=w.link or w.wishKey or w.location
    local nativeItem=w.link and w.link:find("item:",1,true)
    local compare=nativeItem and IsModifiedClick("COMPAREITEMS")
    if item then
        widgets.itemHeading(tip,state,w.wishKey,w.link)
        if w.location and w.location~="Ownership unknown" then tip:AddLine(w.location,1,1,1,true) end
    end
    local body=nativeItem and not compare and w.lines.brief or w.lines
    for i,line in ipairs(body) do
        -- WoW already names a linked item. Keep titles for combinations and uncached items.
        if line and line~="" and not (i==1 and w.link and w.star and line==w.star.itemName) then
            if i==1 and not item then tip:AddLine(line,1,.82,0,true)
            else tip:AddLine(line,1,1,1,true) end
        end
    end
    return compare
end

local function hover(w)
    if not w.lines or not ready() then return end
    local tip = GameTooltip
    tip:SetOwner(w,"ANCHOR_RIGHT")
    if w.link then
        widgets.itemOwner,widgets.redrawItem=w,nil
        tip:SetHyperlink(w.link)
        -- WoW can rebuild the link later when cached data arrives.
        widgets.redrawItem=itemDetails
    end
    local compare=itemDetails(tip,w)
    tip:Show()
    if compare and GameTooltip_ShowCompareItem then
        GameTooltip_ShowCompareItem(tip)
    end
end

local function starHover(b)
    if not b.key or not ready() then return end
    GameTooltip:SetOwner(b,"ANCHOR_RIGHT")
    GameTooltip:AddLine(b.marked and "Remove from wishlist" or "Add to wishlist",1,.82,0,true)
    GameTooltip:AddLine(b.itemName,1,1,1,true)
    GameTooltip:Show()
end
local function starClick(b)
    if not b.key or not ready() then return end
    unhover(b)
    G.action("wish",b.key)
end

local function setRow(w,a,b,c,d,item,fn,lines)
    local width = w:GetWidth()
    local icon,link
    if item then
        local name
        name, icon,link = itemName(item)
        a = a or name
        c=origin(item)
        w.star.itemName=name
    end
    widgets.setIcon(w,item,icon)
    local key=not state.wishlist.readOnly and w.wishKey
    widgets.wishState(w.star,key,key and state.wishlist.marked[key] or false,width)
    local owned
    w.location=nil
    if item then w.location,owned=ownership(item) end
    w.ownedDot:SetShown(owned or false)
    w.ownedEdge:SetShown(owned or false)
    local left = item and 42 or 9
    local narrow = width<400
    local right=width-(key and 30 or 8)
    local split = narrow and width-110 or 259
    if narrow and item then split=right-(b and #b>8 and 85 or 65) end
    local noteWidth = b and right-split or 0
    position(w.title,left,2,(b and split-6 or right)-left,17)
    position(w.note,split,2,math.max(1,noteWidth),17)
    local extraWidth=item and 105 or 205
    position(w.sub,left,19,right-left-(d and not narrow and extraWidth+6 or 0),17)
    w.extra:SetShown(not narrow and d~=nil)
    if not narrow then
        position(w.extra,right-extraWidth,19,extraWidth,17)
        w.extra:SetTextColor(.31,.18,.09)
    end
    w.note:SetJustifyH((narrow or item) and "RIGHT" or "LEFT")
    if w.smallTitle then
        w.title:SetFontObject(GameFontHighlight)
        w.smallTitle=nil
    end
    w.title:SetText(a)
    if item and GameFontHighlightSmall and w.title:IsTruncated() then
        w.title:SetFontObject(GameFontHighlightSmall)
        w.smallTitle=true
    end
    w.note:SetText(b or "")
    w.sub:SetText(c or "")
    w.extra:SetText(d or "")
    widgets.difference(w.note,narrow and b and (b:find("^%+") and 1 or b:find("^%-") and -1) or 0)
    w.link = link
    w.lines = lines or {a,b or "",c or "",d or ""}
    w.run = function(key)
        if not ready() then return end
        if key~="RightButton" and link and HandleModifiedItemClick and HandleModifiedItemClick(link) then return end
        if fn then fn(key) end
    end
    w:Show()
end

local function row(i,...)
    local w = rows[i]
    if view=="Preview" then
        position(w,512,204+(i-1)*38,348,37)
    else
        position(w,252,90+(i-1)*38,608,37)
    end
    setRow(w,...)
end

local function openGoals(key)
    if not ready() then return end
    editStat=key or state.p.primary or state.fit.stat or state.p.query.stat or state.shortcuts[1]
    page=1
    G.action("panel","goals")
end
local function preview(changes)
    G.action("preview",changes)
end
local function goalLines(lines,r)
    for _,k in ipairs(sorted(state.p.goals)) do
        lines[#lines+1] = label(k) .. "   " .. compareLine(k,r)
    end
    for _,k in ipairs(sorted(state.p.required)) do
        lines[#lines+1] = effect(k) .. (r.effects[k] and " present" or " required • unconfirmed")
    end
    for _,s in ipairs(r.reasons or {}) do lines[#lines+1] = s end
end
local kinds = {sprint="Temporary use",proc="Triggered",mounted="Mounted only",
    zone="Zone only",activity="Activity only",equip="Equip effect",shield="Requires shield"}
local function conditional(cond)
    local title = kinds[cond.kind] or cond.kind or "Conditional"
    local text = cond.label or (cond.stat and label(cond.stat)) or (cond.effect and effect(cond.effect))
    if cond.value then title = title .. " " .. amount(cond.stat,cond.value) end
    if text then title = title .. " • " .. text end
    if cond.activity then title = title .. " • " .. cond.activity end
    if cond.duration then title = title .. " • " .. cond.duration .. "s" end
    if cond.cooldown then title = title .. " • " .. cond.cooldown .. "s cooldown" end
    if not cond.verified then title = title .. " (unverified)" end
    return title
end
local function listed(item)
    local values = {}
    for _,k in ipairs(sorted(item.stats)) do
        values[#values+1] = label(k) .. " " .. amount(k,item.stats[k])
    end
    for _,k in ipairs(sorted(item.effects)) do values[#values+1] = effect(k) end
    if #values>0 then return "Listed " .. table.concat(values," • ") end
end
local function situationLines(lines,item)
    if not item.situations then return end
    for _,key in ipairs(sorted(item.situations)) do
        local row=item.situations[key]
        lines[#lines+1]=key.." • "..G.Situations.describe(row)
        if row.unknownAP or row.unknownSpell then
            lines[#lines+1]="Conflicting amounts. Check the in-game tooltip."
        end
    end
end
local function itemLines(lines,item,clue,brief)
    local first=#lines+1
    situationLines(lines,item)
    if item.prerequisite then lines[#lines+1] = item.prerequisite end
    if item.statHints and next(item.statHints) then
        local pending={}
        for _,k in ipairs(sorted(item.statHints)) do pending[#pending+1]=label(k) end
        lines[#lines+1]="Check in game • "..table.concat(pending,", ")
    end
    if item.unverifiedSet then lines[#lines+1]="Full set effects unverified." end
    if item.unresolved then lines[#lines+1] = "Some interactions are unknown." end
    if item.requiresShield then lines[#lines+1] = "Requires a shield" end
    if brief then
        for i=first,#lines do brief[#brief+1]=lines[i] end
        lines.brief=brief
    end
    if item.armorType then lines[#lines+1] = item.armorType end
    lines[#lines+1] = listed(item)
    for _,cond in ipairs(item.conditionals or {}) do lines[#lines+1] = conditional(cond) end
    for _,bonus in ipairs(item.set and state.c.sets and state.c.sets[item.set] or {}) do
        lines[#lines+1] = (bonus.name or item.set) .. " • " .. bonus.count .. " pieces"
        lines[#lines+1] = listed(bonus)
        for _,cond in ipairs(bonus.conditionals or {}) do lines[#lines+1] = conditional(cond) end
    end
    local q = sourceQuery()
    local seen = {[clue]=true}
    local function append(routes)
        for _,route in ipairs(routes or {}) do
            if (not route.faction or route.faction == state.s.faction) and
                (q.ownedOnly or not q.sources or q.sources[route.kind]) then
                local name = source(route)
                if name and not seen[name] then
                    lines[#lines+1] = name
                    seen[name] = true
                end
            end
        end
    end
    append(item.sources)
    local extra = item.kind ~= "enchant" and state.c.sourcesById and state.c.sourcesById[item.id]
    if extra~=item.sources then append(extra) end
end
local function lockChoice(slot)
    local lock = state.p.locks[slot]
    local item = (state.result and state.result.equipment or state.s.equipped)[slot]
    local title = slotName(slot) .. " • " .. (item and itemName(item) or "Empty")
    choose(title,{{(lock and "Unlock " or "Lock ") .. slotName(slot)}},send("lock",slot))
end
local function staleLock(slot)
    return state.staleLocks and state.staleLocks[slot]
end
local function describeSlot(slot,item,changed,locked,stale)
    local name,icon,link
    if item then name,icon,link = itemName(item) end
    local lines = {slotName(slot).." • "..(name or "Empty")}
    if stale then lines[#lines+1] = "Saved piece changed. Unlock to review." end
    if changed then
        local old = state.s.equipped[slot]
        lines[#lines+1] = "Preview • Was "..(old and itemName(old) or "empty")
        local choice = state.p.preview[slot]
        if type(choice)=="table" and choice.enchant then
            lines[#lines+1] = "Enchant • "..itemName(lookup(choice.enchant))
        end
    end
    if locked then lines[#lines+1] = "Locked" end
    if item then
        lines[#lines+1] = clueFor(item)
        situationLines(lines,item)
    end
    lines[#lines+1] = "Click to filter items • Right-click to "..(locked and "unlock" or "lock")
    return icon,link,lines
end

local function activateSlot(slot,link,key)
    if not ready() then return end
    if key=="RightButton" then lockChoice(slot) return end
    if link and HandleModifiedItemClick and HandleModifiedItemClick(link) then return end
    G.action("slot",slot)
end

local function rowDifference(entry)
    local item,r,p = entry.item,entry.result,state.p
    local q = state.tab=="Equipment" and state.fit or p.query
    -- In all-goals mode a partner can have none of the primary stat.
    local key = q.allGoals and p.primary or q.stat or p.primary
    local stats = item.stats or {}
    if q.allGoals and not stats[key] then
        for _,k in ipairs(sorted(p.goals)) do
            if stats[k] or stats[k.."Rating"] then key=k break end
        end
    end
    if entry.reason then return entry.reason end
    if q.effect or (key and not stats[key]) then
        for _,cond in ipairs(item.conditionals or {}) do
            if (q.effect and (cond.kind==q.effect or cond.effect==q.effect)) or (key and cond.stat==key) then
                return conditional(cond)
            end
        end
    end
    if q.effect and item.effects and item.effects[q.effect] then return effect(q.effect) end
    if key=="speed" and r and r.groundDelta then return changes(r,key,true) end
    if key and r and r.unknown[key] then
        local value,group=G.listedAmount(item,key)
        local raw=group==1 and not key:match("Rating$") and key.."Rating" or key
        if value then return "Listed "..amount(raw,value).." "..label(raw).." • net unknown" end
    end
    return changes(r,key,true)
end
local function choosePosition(positions,button,apply)
    if #positions==1 then return apply(positions[1]) end
    choose(button=="RightButton" and "Manage a lock" or "Replace which piece?",options(positions,function(slot)
        local current = (state.result and state.result.equipment or state.s.equipped)[slot]
        return slotName(slot) .. (state.p.locks[slot] and " (locked)" or "") ..
            " • " .. (current and itemName(current) or "Empty")
    end),apply)
end
local function itemRow(i,entry)
    local item = entry.item
    local diff,compact = rowDifference(entry)
    local situation=(state.tab=="Equipment" and state.fit or state.p.query).situation
    local bonus=item.situations and item.situations[situation]
    local clue = clueFor(item)
    local lines = {itemName(item),slotName(entry.slot or item.slot),diff,clue}
    local brief={clue}
    if not (item.unresolved and diff=="Stats unverified") then brief[2]=compact or diff end
    if G.itemLocation(state.s,item) and not item.owned then
        lines[#lines+1]="Matched by item ID. Enchants and variants may differ."
    end
    local level=item.itemLevel and ("iLvl "..(item.reportedLevel and "~" or "")..item.itemLevel)
    if level then lines[#lines+1]=level..(item.reportedLevel and " • reported raid adjustment" or "") end
    local displaced = (state.result and state.result.equipment or state.s.equipped)[entry.slot]
    if displaced then
        local what = item.kind=="enchant" and "Applies to " or "Replaces "
        lines[#lines+1] = what .. itemName(displaced)
    end
    itemLines(lines,item,clue,brief)
    if entry.result then
        if entry.result.modeledSpeed and entry.result.groundDelta then
            lines[#lines+1]=G.speedAssumption
            brief[#brief+1]=G.speedAssumption
        end
        if next(state.p.preview) then lines[#lines+1] = "Net change includes your existing preview." end
        goalLines(lines,entry.result)
    end
    if entry.available~=false then
        lines[#lines+1] = "Click to preview • Right-click for slot locks"
    else
        lines[#lines+1] = "Requirements must be confirmed before previewing."
        if not entry.reason then brief[#brief+1]=lines[#lines] end
    end
    if state.tab=="Equipment" then
        local slot = state.fit.slot
        local choice = state.p.preview[slot]
        local current = type(choice)=="table" and choice.key or choice
        local selected = current==item.key or type(choice)=="table" and choice.enchant==item.key
        local worn = state.s.equipped[slot]==item
        local metric=bonus and G.Situations.describe(bonus,true) or level
        if state.fit.sort=="gain" then
            local gain,estimated=G.equipmentGain(state.s,entry.result,state.fit.stat)
            metric=amount(state.fit.stat,gain,true,estimated)
            if not gain and entry.result then
                local value,group=G.listedAmount(item,state.fit.stat)
                if group==1 then metric=value.." rating" end
            end
            if gain and #metric>10 then
                metric=amount(state.fit.stat,tonumber(string.format("%.3g",gain)),true,estimated)
            end
        elseif state.fit.sort=="stat" then
            local value,group=G.listedAmount(item,state.fit.stat)
            metric=group==1 and value.." rating" or amount(state.fit.stat,value)
        end
        local w = rows[i]
        position(w,itemsX,122+(i-1)*38,309,37)
        setRow(w,nil,metric,clue,nil,item,function(button)
            if button=="RightButton" or state.p.locks[slot] then lockChoice(slot)
            elseif selected and item.kind=="enchant" and choice.key~=(state.s.equipped[slot] or {}).key then
                G.action("preview",{[slot]=choice.key})
            elseif selected or worn and choice then G.action("remove",slot)
            elseif entry.reason or not entry.result then status:SetText(entry.reason or "Cannot confirm this swap.")
            elseif not worn then G.action("preview",{[slot]=item.key}) end
        end,lines)
        w.highlight:SetWidth(309)
        w.highlight:SetShown(selected or false)
        return
    end
    local trying
    for _,slot in ipairs(entry.positions or {entry.slot}) do
        local choice=state.p.preview[slot]
        if choice==item.key or type(choice)=="table" and (choice.key==item.key or choice.enchant==item.key) then
            trying=slot
            break
        end
    end
    if trying then lines[2]="Trying • "..slotName(trying) end
    local q=state.p.query
    local slotHint=q.terms and not q.slot and slotName(trying or entry.slot) or nil
    local plainSearch=q.terms and not (q.stat or q.effect or q.allGoals or state.p.primary or entry.reason)
    local metric=bonus and G.Situations.describe(bonus) or plainSearch and level or compact or diff
    if q.sort=="stat" and (q.stat or state.p.primary) then
        local stat=q.stat or state.p.primary
        local value,kind=G.listedAmount(item,stat)
        if value then metric=label(stat).."  "..(kind==1 and value.." rating" or amount(stat,value)) end
    end
    row(i,nil,metric,clue,slotHint,item,function(button)
        local function try(slot)
            if button=="RightButton" or state.p.locks[slot] then return lockChoice(slot) end
            if entry.available==false or (not entry.result and slot==entry.slot) then
                status:SetText(entry.reason or "Cannot confirm this replacement.")
                return
            end
            preview({[slot]=item.key})
        end
        choosePosition(entry.positions or {entry.slot or item.slot},button,try)
    end,lines)
    rows[i].highlight:SetWidth(608)
    rows[i].highlight:SetShown(trying~=nil)
end

local function openWishlist()
    if not ready() then return end
    page=1
    if state.panel=="wishlist" then G.action("panel") else G.action("panel","wishlist") end
end

-- One list across roles and slots. Only resolve the displayed slice, and
-- let the normal preview path check eligibility and locks on a row click.
local function drawWishlist()
    local order=state.wishlist.order
    local fitting=state.tab=="Equipment"
    local limit=fitting and 11 or N
    local x,y,width=fitting and itemsX or 252,fitting and 122 or 90,fitting and 309 or 608
    local pages=math.max(1,math.ceil(#order/limit))
    page=math.max(1,math.min(page,pages))
    for i=1,limit do
        local key=order[#order-(page-1)*limit-i+1]
        if not key then break end
        local item,why=G.Wishlist.resolve(state.s,state.c,key)
        local slot=item.slot and slotName(item.slot)
        if item.slot==11 or item.slot==12 then slot="Ring" end
        if item.slot==13 or item.slot==14 then slot="Trinket" end
        local clue=clueFor(item)
        local lines={itemName(item),clue}
        if why then lines[#lines+1]=why
        else
            itemLines(lines,item,clue,{clue})
            lines[#lines+1]="Click to try • Right-click for slot locks"
        end
        local w=position(rows[i],x,y+(i-1)*38,width,37)
        local slots=not why and G.positions(state.s,item)
        local selected=false
        for _,n in ipairs(slots or {}) do
            local choice=state.p.preview[n]
            local piece=lookup(choice)
            if piece and G.Wishlist.key(piece)==key or type(choice)=="table" and choice.enchant==key then
                selected=true
            end
        end
        setRow(w,nil,slot,clue,nil,item,function(button)
            if why then status:SetText(why) return end
            choosePosition(slots,button,function(n)
                if button=="RightButton" or state.p.locks[n] then return lockChoice(n) end
                preview({[n]=item.key})
            end)
        end,lines)
        w.highlight:SetWidth(width)
        w.highlight:SetShown(selected)
    end
    if state.wishlist.readOnly then
        setRow(position(rows[1],x,y,width,37),"Wishlist unavailable",nil,"Your saved data was preserved.")
    elseif #order==0 then
        setRow(position(rows[1],x,y,width,37),"Your wishlist is empty",nil,"Click the star beside an item to save it.")
    end
    enabled(prev,page>1)
    enabled(nextPage,page<pages)
    caption(nextPage,"Next")
    pageNote:SetText(page.." / "..pages)
    local help="Click an item to try it. Click its gold star to remove it from this character's wishlist."
    status:SetText(state.message~="" and state.message or not state.result and state.summary or help)
end

-- A pair has independent, exact hyperlinks. The summary applies the pair,
-- as does a normal click on either partner.
local function comboRow(i,entry)
    local r = entry.result
    local title = match(r) .. " • " .. changeNames(entry.changes)
    local diff,compact = changes(r,state.p.primary or state.p.query.stat)
    local lines,parts = {title,diff},{}
    goalLines(lines,r)
    local function add(item)
        if not item then return end
        local name = itemName(item)
        local clue = clueFor(item)
        lines[#lines+1] = name .. " • " .. clue
        itemLines(lines,item,clue)
        parts[#parts+1] = {name,clue,item}
    end
    for _,slot in ipairs(sorted(entry.changes)) do
        local choice = entry.changes[slot]
        add(lookup(choice))
        if type(choice)=="table" and choice.enchant then add(lookup(choice.enchant)) end
    end
    local try = function() preview(entry.changes) end
    local gap
    for _,k in ipairs(sorted(r.gaps)) do
        if r.gaps[k]>0 then gap = label(k) .. " short " .. amount(k,r.gaps[k],true,r.provisional) break end
    end
    if state.panel=="combinations" then
        local first,y=(i-1)*3+1,124+(i-1)*137
        local header=position(rows[first],itemsX,y,309,37)
        setRow(header,title,nil,gap or compact or diff,nil,nil,try,lines)
        header.highlight:SetWidth(309)
        header.highlight:Show()
        for n=1,2 do
            local part=parts[n]
            if part then
                local w=position(rows[first+n],itemsX,y+n*38,309,37)
                setRow(w,part[1],nil,part[2],nil,part[3],try,lines)
            end
        end
        return
    end
    row(2*i-1,title,nil,compact or diff,gap,nil,try,lines)
    local a,b = parts[1],parts[2]
    if a then
        local w = rows[2*i]
        position(w,252,90+(2*i-1)*38,b and 302 or 608,37)
        setRow(w,a[1],nil,a[2],nil,a[3],try,lines)
        if b then setRow(partners[i],b[1],nil,b[2],nil,b[3],try,lines) end
    end
end
local function sourceSelection(q)
    if q.ownedOnly then return "Owned only" end
    if not q.sources then return "All sources" end
    if not next(q.sources) then return "All routes off" end
    return table.concat(sorted(q.sources),", ")
end
local function filterSummary(p)
    local q = p.query
    local search = q.allGoals and "All goals" or q.stat and label(q.stat) or "Any stat"
    if q.terms then search=(q.terms.id and "Item ID" or "Name").." • "..search end
    if q.effect then search = search .. " • " .. effect(q.effect) end
    if q.situation then search=search.." • "..q.situation end
    if G.activeArmor(q) then search=search.." • "..q.armorType end
    return search .. " • " .. (q.slot and slotName(q.slot) or "All slots") .. " • " .. sourceSelection(q)
end
local function movementInfo()
    local s = state.s
    if s.unknown and s.unknown.speed and s.movement then
        local ground = s.movement.observed
        return (ground and "Ground " .. amount("speed",ground) .. " now • " or "") ..
            "Permanent speed unverified", s.movement.reason
    end
end
local function compareRows()
    local p,r = state.p,state.result
    local list,shown = {},{}
    local function add(...) list[#list+1] = {...} end
    local function stat(k)
        if shown[k] then return end
        shown[k] = true
        local _,_,d,estimate = G.displayStat(state.s,r,k)
        local function edit()
            openGoals(k)
        end
        add((p.primary==k and "Primary • " or "") .. label(k),d and amount(k,d,true,estimate) or "Unknown",
            compareLine(k,r),nil,nil,G.stats[k] and edit or nil)
        if k=="speed" then
            local title,why = movementInfo()
            if title then add(title,nil,why or "Temporary benefits stay separate.") end
        end
    end
    for _,slot in ipairs(sorted(state.staleLocks)) do
        add(slotName(slot) .. " • Saved piece changed",nil,"Click to unlock, check the current item and lock again.",
            nil,nil,send("lock",slot))
    end
    if summary.key then
        shown[summary.key]=true
        if summary.key=="speed" then
            local title,why = movementInfo()
            if title then add(title,nil,why or "Temporary benefits stay separate.") end
        end
    end
    for _,k in ipairs(sorted(p.goals)) do stat(k) end
    for _,k in ipairs(sorted(p.required)) do
        add(effect(k),"Required",r and r.effects[k] and "Present" or "Unmet or unverified")
    end
    -- A search alone is a legitimate first visit, even with no numeric goals.
    if p.query.stat and not p.query.allGoals then stat(p.query.stat) end
    for _,slot in ipairs(sorted(p.preview)) do
        local choice = p.preview[slot]
        local item = lookup(choice)
        local enchant = type(choice)=="table" and lookup(choice.enchant)
        local old = state.s.equipped[slot]
        local name = slotName(slot).." • "..(choice==G.emptySlot and "Empty" or itemName(item))
        local function manage(button)
            if p.locks[slot] or button=="RightButton" then lockChoice(slot)
            else G.action("remove",slot) end
        end
        if choice~=G.emptySlot or old or p.locks[slot] then
            local clue=choice==G.emptySlot and "Empty in this outfit" or clueFor(item)
            local lines={name,clue}
            if old and r and old~=r.equipment[slot] then
                lines[#lines+1]="Replaces "..itemName(old)
            end
            lines[#lines+1]=p.locks[slot] and "Locked • Click to unlock" or "Remove • Right-click to lock"
            add(name,nil,clue,nil,item,manage,lines)
        end
        if type(choice)=="table" and choice.enchant then
            add("Enchant • " .. itemName(enchant),nil,clueFor(enchant),nil,enchant)
        end
    end
    for _,slot in ipairs(sorted(p.locks)) do
        if not p.preview[slot] and not staleLock(slot) then
            local item = r and r.equipment[slot] or state.s.equipped[slot]
            local title = slotName(slot) .. " locked • " .. (item and itemName(item) or "Empty")
            add(title,nil,"Click to unlock",nil,item,send("lock",slot))
        end
    end
    if r then
        for _,k in ipairs(sorted(r.delta)) do if r.delta[k]~=0 then stat(k) end end
        for _,v in ipairs(r.lost or {}) do add("Lost bonus",nil,v) end
        for _,v in ipairs(r.gained or {}) do add("Gained bonus",nil,v) end
        for _,v in ipairs(r.reasons or {}) do add("Comparison note",nil,v) end
        for _,v in ipairs(r.conditions or {}) do
            if type(v)=="string" then add("Conditional effect",nil,v) end
        end
        for _,k in ipairs(sorted(r.unknown)) do
            if not (state.s.unknown and state.s.unknown[k]) then stat(k) end
        end
    end
    return list
end

-- Reconfigure a fixed bank of controls instead of creating one per saved build or stat.
local function control(y,title,run,side,primary)
    controlCount = controlCount + 1
    local b = controls[controlCount]
    if not b then
        b = button(frame,0,0,218,"")
        controls[controlCount] = b
    end
    position(b,side=="right" and 128 or 18,y,side and 108 or 218,24)
    b.primary = primary or false
    enabled(b,true)
    caption(b,title)
    b.run = run
    b:Show()
    return b
end
local function note(y,value,heading)
    local field = notes[y]
    if not field then
        field = text(frame,22,y,213,20,heading and "Fancy14Font" or "GameFontNormal")
        if heading then field:SetTextColor(.39,.115,.045) end
        notes[y] = field
    end
    field:SetText(value)
    field:Show()
end
local function showSources()
    local q = state.p.query
    local routes = options(G.sources,function(kind)
        return (not q.sources or q.sources[kind]) and "On • "..kind or "Off • "..kind
    end,"Reset to all")
    for _,kind in ipairs(G.sources) do routes[#routes+1] = {"Only • "..kind,{[kind]=true}} end
    choose("Acquisition • toggle a route",routes,function(k)
        view,page = "Items",1
        if type(k)=="table" then G.action("filter","sources",k) else G.action("source",k) end
    end)
end
local function chooseRole()
    choose("Role shortcuts",options(state.roles,nil,"Automatic"),function(k) G.action("role",k) end)
end
local function chooseActivity()
    choose("Activity",options(G.activities),function(k) G.action("activity",k) end)
end
local function searchIdeas()
    local ideas={}
    for i,idea in ipairs(state.ideas) do ideas[i]={idea.name,i} end
    choose("Search ideas",ideas,function(id)
        view,page,editStat="Items",1,nil
        G.action("idea",id)
    end)
end
local function quickSearch(q,count)
    note(85,"Quick stats",true)
    equippedLabel:Show()
    for i=1,count do
        local key = state.shortcuts[i]
        local b = shortcuts[i]
        if not b then
            b = position(CreateFrame("Button",nil,frame),18,106+(i-1)*24,218,24)
            b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight","ADD")
            b:SetScript("OnClick",click)
            b.title = widgets.ink(b,8,1,146,22)
            b.value = widgets.ink(b,156,1,56,22,"GameFontHighlight","RIGHT")
            b.current = widgets.fill(b,0,0,218,24,.42,.18,.04,.13)
            b.accent = widgets.fill(b,0,0,3,24,.54,.10,.03,1)
            shortcuts[i] = b
        end
        local chosen = not q.allGoals and q.stat==key
        local current = G.displayStat(state.s,nil,key)
        b.current:SetShown(chosen)
        b.accent:SetShown(chosen)
        b.title:SetText(label(key))
        b.value:SetText(amount(key,current))
        b.run = function() selectStat(key) end
        b:Show()
    end
end
local function discover(p,q)
    local function filter(name,value)
        view,page = "Items",1
        G.action("filter",name,value)
    end
    local active = next(p.goals) or next(p.required)
    local count = math.min(active and 4 or 5,#state.shortcuts)
    quickSearch(q,count)
    local moreY = 108+count*24
    if moreY+(active and 27 or 0)<=213 then note(238,"Filters",true) end
    control(moreY,(not q.allGoals and q.stat) and label(q.stat).." • More…" or "Find more stats…", chooseStat)
    local armor=G.armorSlot(q.slot)
    control(261,q.slot and slotName(q.slot) or "All slots",function()
        choose("Equipment slot",options(sorted(G.slots),slotName,"All slots"),function(k) filter("slot",k) end)
    end,armor and "left" or nil)
    if armor then
        control(261,(q.armorType or "Armor").."…",function()
            armorMenu(function(kind) filter("armorType",kind) end)
        end,"right",q.armorType~=nil)
    end
    control(288,q.effect and effect(q.effect) or "Find an effect…",function()
        choose("Browse effects",options(sorted(G.effects),effect,"Any effect"),function(k) filter("effect",k) end)
    end)
    if active then
        control(moreY+27,q.allGoals and "Browsing all goals" or "Browse all goals",function() filter("allGoals",not q.allGoals) end)
    end
    local sources = q.sources and sorted(q.sources)
    local routeText = sources and (#sources==1 and sources[1] or #sources.." routes") or "All"
    local routes = control(315,q.ownedOnly and "All owned sources" or "Sources • "..routeText,showSources)
    enabled(routes,not q.ownedOnly)
    control(342,q.ownedOnly and "Show all" or "Owned only",function() filter("ownedOnly",not q.ownedOnly) end,"left")
    local bags = control(342,(q.ownedOnly or state.bags) and "Bags on" or "Check bags",send("bags"),"right")
    enabled(bags,not q.ownedOnly)
    local sorts = {default="Suggested",stat="Listed amount",slot="Slot",source="Source",quality="Quality"}
    control(369,"Sort • "..sorts[q.sort or "default"],function()
        local keys = {"default","slot","source","quality"}
        if q.stat or p.primary then table.insert(keys,2,"stat") end
        choose("Order by",options(keys,function(k) return sorts[k] end),function(k) filter("sort",k) end)
    end)
    control(396,"Reset filters",function() view,page,editStat="Items",1,nil G.action("resetFilters") end)
    control(423,q.situation and q.situation.."…" or "Creatures & areas…",function()
        situationMenu(function(key) filter("situation",key) end)
    end)
    control(450,"Role • "..(state.p.role or "Choose"),chooseRole)
    control(477,"Activity • "..state.p.activity,chooseActivity)
    control(504,"Search ideas…",searchIdeas,"left")
    control(504,"Options…",function()
        local choices={{state.hints and "Disable tooltip hints" or "Enable tooltip hints","hints"},
            {"Clear bank history…","bank"}}
        local visible=G.Minimap.visible()
        if visible~=nil then
            choices[#choices+1]={visible and "Hide minimap icon" or "Show minimap icon","minimap"}
        end
        choose("Options",choices,function(k)
            if k=="hints" then G.action("hints")
            elseif k=="minimap" then G.Minimap.toggle()
            else choose("Forget remembered bank items?",{{"Clear bank history"}},send("clearBank")) end
        end)
    end,"right")
    control(545,"Set a goal",function()
        openGoals((q.allGoals and p.primary) or q.stat)
    end,nil,true)
end
local function updateMinimum()
    local text = quantity:GetText()
    local n = tonumber(text)
    quantity:ClearFocus()
    if not ready() then return end
    if n and text:match("^%s*%+") then
        local base = G.displayStat(state.s,nil,editStat)
        if editStat=="speed" and state.s.movement and not state.s.movement.onFoot then
            status:SetText("Refresh on foot or enter a final run speed target.")
            return
        end
        if base == nil then
            status:SetText("Equipped value unknown. Enter a final target instead.")
            return
        end
        n = base + n
    end
    if n and n >= 0 and n < math.huge then
        G.action("goal",editStat,{mode="min",value=n})
    else status:SetText("Enter a nonnegative number for your final target.") end
end
local function progress(k)
    local goal=state.p.goals[k]
    if not goal then return "Choose a minimum or maximize this stat." end
    if goal.mode=="max" then return "Maximizing" end
    local gap=G.gap(state,k)
    return gap and gapText(k,state.result,gap,"Minimum met")
        or projectedGap(k,state.result,goal) or "Gap unknown"
end

local function goalOptions()
    local p=state.p
    local optionsList={
        {"Required effects • "..#sorted(p.required),"effects"},
        {"Locked slots • "..#sorted(p.locks),"locks"},
        {"Role • "..(p.role or "Automatic"),"role"},
        {"Activity • "..p.activity,"activity"},
    }
    if p.primary then table.insert(optionsList,1,{"Primary • "..label(p.primary),"primary"}) end
    if p.primary or next(p.required) then optionsList[#optionsList+1]={"Reset goals","reset"} end
    choose("Goal options",optionsList,function(action)
        if action=="primary" then
            choose("Primary goal",options(sorted(p.goals),label),function(k) G.action("primary",k) end)
        elseif action=="effects" then
            choose("Toggle required effects",options(sorted(G.effects),function(id)
                return (p.required[id] and "Required • " or "")..effect(id)
            end),function(id) G.action("require",id) end)
        elseif action=="locks" then
            choose("Lock or unlock a slot",options(sorted(G.slots),function(slot)
                local item=(state.result and state.result.equipment or state.s.equipped)[slot]
                local prefix=staleLock(slot) and "Lock changed • " or p.locks[slot] and "Locked • " or ""
                return prefix..slotName(slot).." • "..(item and itemName(item) or "Empty")
            end),function(slot) G.action("lock",slot) end)
        elseif action=="role" then
            choose("Role shortcuts",options(state.roles,nil,"Automatic"),function(k) G.action("role",k) end)
        elseif action=="activity" then
            choose("Activity",options(G.activities),function(k) G.action("activity",k) end)
        elseif action=="reset" then G.action("resetGoals") end
    end)
end

local function chooseGoal(key)
    editStat=key
    quantity:ClearFocus()
    UI.render(state)
end

local function goalTitle(k)
    local goal=state.p.goals[k]
    return label(k).." • "..(goal.mode=="max" and "Maximize" or amount(k,goal.value))
end

-- Goals replace only the slot browser. The doll and the stat sheet stay
-- mounted and use exactly the same preview as an ordinary item swap.
local function buildGoals()
    goals=position(CreateFrame("Frame",nil,equipment),itemsX,93,309,480)
    goals.stat=button(goals,6,0,297,"",function()
        choose("Select a stat",statOptions(),chooseGoal)
    end)
    goals.values=text(goals,6,33,297,21,"GameFontHighlight","CENTER")
    text(goals,6,65,297,20,"GameFontNormalSmall","CENTER"):SetText("Enter a final total or an increase like +5")
    quantity=edit(goals,8,90,124,15)
    quantity:SetScript("OnEnterPressed",updateMinimum)
    goals.minimum=button(goals,138,90,163,"Set minimum",updateMinimum,"primary")
    slider=position(CreateFrame("Slider",nil,goals),12,121,285,24)
    slider:EnableMouse(true)
    slider:SetOrientation("HORIZONTAL")
    slider:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
    slider:SetObeyStepOnDrag(true)
    if slider.GetThumbTexture and slider:GetThumbTexture() then slider:GetThumbTexture():SetSize(24,24) end
    widgets.fill(slider,0,10,285,4,.42,.215,.08,.82)
    slider:SetScript("OnValueChanged",function(_,v)
        if not syncing and state and state.panel=="goals" and not state.paused then
            quantity:SetText(number(v))
            G.action("slide",editStat,v)
        end
    end)
    slider:SetScript("OnMouseUp",send("settle"))
    goals.feedback=text(goals,4,150,301,22,"GameFontHighlight","CENTER")
    button(goals,7,183,145,"Maximize",function() G.action("goal",editStat,{mode="max"}) end)
    goals.remove=button(goals,157,183,145,"Remove goal",function() G.action("goal",editStat) end)
    widgets.fill(goals,7,225,295,1,.37,.15,.035,.45)
    goals.heading=text(goals,9,234,167,25,"Fancy16Font")
    button(goals,178,234,124,"Options…",goalOptions)
    goals.list={}
    for i=1,3 do
        goals.list[i]=button(goals,6,264+(i-1)*32,297,"",nil,"option")
    end
    goals.help=text(goals,11,266,287,68,"GameFontHighlight","CENTER")
    goals.help:SetWordWrap(true)
    goals.all=button(goals,7,364,295,"All goals…",function()
        choose("Edit a goal",options(sorted(state.p.goals),goalTitle),chooseGoal)
    end)
    goals.find=button(goals,7,414,295,"",function() G.action("fitStat",editStat) end)
    goals.combos=button(goals,7,454,295,"Combinations",function()
        page=1
        G.action("panel","combinations")
    end,"primary")
    goals:Hide()
end

local function drawGoals(p)
    local k=editStat
    local def,goal=G.stats[k],p.goals[k]
    caption(goals.stat,label(k).."…")
    local current,proposed,_,estimate=G.Character.values(state,k)
    goals.values:SetText("Now "..amount(k,current).."   Preview "..amount(k,proposed,false,estimate))
    local value=goal and goal.value or current
    syncing=true
    slider:SetMinMaxValues(0,math.max(def.max,value or 0))
    slider:SetValueStep(def.step)
    slider:SetValue(value or 0)
    syncing=false
    if not quantity:HasFocus() or quantity.stat~=k then quantity:SetText(value and number(value) or "") end
    quantity.stat=k
    caption(goals.minimum,def.unit=="%" and "Set minimum %" or "Set minimum")
    goals.feedback:SetText(progress(k))
    enabled(goals.remove,goal~=nil)
    local keys=sorted(p.goals)
    local required=#sorted(p.required)
    goals.heading:SetText("My goals • "..#keys..(required>0 and "  +"..required.." effects" or ""))
    for i,b in ipairs(goals.list) do
        local key=keys[i]
        b:SetShown(key~=nil)
        if key then
            caption(b,goalTitle(key)..(p.goals[key].mode=="min" and "   "..progress(key) or ""))
            b.run=function() chooseGoal(key) end
        end
    end
    goals.all:SetShown(#keys>3)
    goals.help:SetShown(#keys==0)
    goals.help:SetText(required>0 and "Review required effects in Options." or
        "Goals are optional. You can try items and save a build without setting any.")
    caption(goals.find,"Find "..label(k).." • "..slotName(state.fit.slot))
    enabled(goals.combos,#keys+required>0)
end

local function chooseOutfit()
    if not ready() then return end
    local outfits = {}
    for i,preset in ipairs(state.presets) do
        outfits[i]={preset.role.."   •   "..preset.name,i}
    end
    if state.c.index.situation then
        for i,preset in ipairs(G.Situations.presets) do
            outfits[#outfits+1]={"Situational   •   "..preset.name,-i}
        end
    end
    choose((state.s.className or state.s.class).." • Preview gear",outfits,function(id)
        editStat = nil
        if id<0 then return G.action("situationPreset",-id) end
        G.action("preset",id)
    end)
end
-- One reusable, focused edit box. Native copy/paste keeps sharing local.
function UI.importStatus(message)
    if sharing and sharing:IsShown() then
        sharing.hint:SetText(message)
    else
        state.message=message
        status:SetText(message)
    end
end

local function shareDialog(exporting)
    if not ready() then return end
    local code,why
    local name=state.selectedBuild or state.draft or state.p.role or "Shared build"
    if exporting then
        code,why=G.action("export",name)
        if not code then status:SetText(why or "Wait for current results.") return end
    end
    if not sharing then
        sharing=modal(30)
        local panel=position(sharing.panel,(W-540)/2,195,540,252)
        widgets.page(panel)
        widgets.flourish(panel,211,168,118)
        sharing.heading=widgets.ink(panel,26,23,488,27,"QuestTitleFont","CENTER")
        sharing.hint=widgets.ink(panel,34,52,472,42,"GameFontHighlight","CENTER")
        sharing.hint:SetWordWrap(true)
        -- One extra byte lets the parser reject oversized pastes instead of
        -- accepting a silently truncated but otherwise valid code.
        local input=edit(panel,40,135,461,G.shareLimit+1)
        sharing.input=input
        sharing.label=text(panel,40,102,72,24,"Fancy14Font")
        sharing.label:SetText("Share as")
        sharing.name=edit(panel,117,102,384,80)
        local function submit()
            if not ready() then return end
            if sharing.code then
                local nextCode,errorText=G.action("export",sharing.name:GetText())
                if not nextCode then sharing.hint:SetText(errorText) return end
                sharing.code=nextCode
                sharing.name:ClearFocus()
                sharing.hint:SetText("Press Ctrl+C to copy this outfit for another player of your class.")
                input:SetText(sharing.code)
                input:SetFocus()
                input:HighlightText()
            else
                editStat=nil
                G.action("import",input:GetText())
            end
        end
        local function dismiss() sharing:Hide() end
        sharing.submit=button(panel,124,191,166,"",submit,"primary")
        sharing.dismiss=button(panel,300,191,116,"",dismiss)
        sharing.name:SetScript("OnEnterPressed",submit)
        sharing.name:SetScript("OnEscapePressed",dismiss)
        sharing.name:SetScript("OnTextChanged",function()
            if sharing.code then
                sharing.code=""
                input:SetText("")
                sharing.hint:SetText("Press Enter or Select code to use the new name.")
            end
        end)
        input:SetScript("OnEnterPressed",submit)
        input:SetScript("OnEscapePressed",dismiss)
        input:SetScript("OnTextChanged",function(self,user)
            if user then
                G.cancelImport()
                if sharing.code then
                    self:SetText(sharing.code)
                    self:HighlightText()
                else sharing.hint:SetText("Preview this outfit on your own character.") end
            end
        end)
        sharing:SetScript("OnHide",function()
            G.cancelImport()
            input:ClearFocus()
            sharing.name:ClearFocus()
            sharing.code=nil
            input:SetText("")
        end)
    end
    library.find:ClearFocus()
    sharing.name:SetShown(exporting)
    sharing.label:SetShown(exporting)
    sharing.name:SetText(exporting and name or "")
    position(sharing.input,40,exporting and 135 or 113,461,24)
    sharing.code=code
    sharing.heading:SetText(exporting and "Export build" or "Import build")
    sharing.hint:SetText(exporting and "The full code is selected. Press Ctrl+C to copy it and share it with another player of your class."
        or "Paste a Gearbrew code with Ctrl+V. Preview the full outfit on your character, then save a copy if you like.")
    caption(sharing.submit,exporting and "Select code" or "Preview outfit")
    caption(sharing.dismiss,exporting and "Done" or "Cancel")
    sharing:Show()
    sharing.input:SetText(code or "")
    sharing.input:SetFocus()
    if exporting then sharing.input:HighlightText() end
end

-- One small naming dialog from any view. Saving never changes the
-- preview, the active slot, or the cursor of the current search.
local function nameDialog(entry)
    if not ready() or not entry and not state.result then return end
    if not saving then
        saving=modal(30)
        local panel=position(saving.panel,(W-432)/2,220,432,202)
        widgets.page(panel)
        saving.heading=text(panel,22,18,388,28,"QuestTitleFont","CENTER")
        saving.hint=text(panel,25,48,382,39,"GameFontHighlight","CENTER")
        saving.hint:SetWordWrap(true)
        local input=edit(panel,35,93,362,80)
        saving.input=input
        local function dismiss() saving:Hide() end
        local function submit()
            if not ready() or not saving:IsShown() then return end
            local name=G.buildName(input:GetText())
            if not name then
                saving.hint:SetText("Enter a build name without formatting (1–80 bytes).")
                return
            end
            if not saving.entry and state.selectedBuild==name and saving.confirm~=name then
                saving.confirm=name
                saving.hint:SetText("Replace the saved build? Enter a different name to keep both.")
                caption(saving.submit,"Replace")
                return
            end
            local why
            if saving.entry then why=G.action("rename",saving.entry,name)
            else why=G.action("save",name) end
            if why then saving.hint:SetText(why) else dismiss() end
        end
        saving.submit=button(panel,67,140,146,"Save",submit,"primary")
        button(panel,222,140,140,"Cancel",dismiss)
        input:SetScript("OnEnterPressed",submit)
        input:SetScript("OnEscapePressed",dismiss)
        input:SetScript("OnTextChanged",function()
            saving.confirm=nil
            caption(saving.submit,saving.entry and "Rename" or "Save")
            saving.hint:SetText(saving.prompt)
        end)
        saving:SetScript("OnHide",function() input:ClearFocus() saving.confirm,saving.entry=nil,nil end)
    end
    saving.entry=entry
    saving.heading:SetText(entry and "Rename build" or "Save build")
    saving.prompt=entry and entry.role.." • Choose a new name." or G.buildRole(state).." • Name the outfit on your sheet."
    if library then library.find:ClearFocus() end
    equipment.find:ClearFocus()
    discoverFind:ClearFocus()
    saving.hint:SetText(saving.prompt)
    caption(saving.submit,entry and "Rename" or "Save")
    saving:Show()
    saving.input:SetText(entry and entry.name or state.selectedBuild or state.draft or "")
    saving.input:SetFocus()
    saving.input:HighlightText()
end

local function step(dir)
    if not state.panel and (state.tab=="Equipment" or view=="Items") then G.action(dir>0 and "next" or "prev")
    else page=page+dir UI.render(state) end
end
-- The leading comparison remains pinned while the player pages through
-- secondary stats, losses, conditions and the individual preview choices.
local function buildSummary()
    summary = position(CreateFrame("Button",nil,frame),512,90,348,108)
    widgets.fill(summary,0,0,348,108,.47,.21,.03,.075)
    widgets.fill(summary,0,0,348,30,.41,.19,.04,.11)
    widgets.fill(summary,0,29,348,1,.36,.15,.035,.5)
    summary.title = text(summary,10,2,224,26,"Fancy14Font")
    summary.delta = text(summary,238,2,100,26,"GameFontHighlight","RIGHT")
    text(summary,11,34,192,18,"GameFontNormalSmall"):SetText("Equipped to Preview")
    summary.target = text(summary,214,34,122,18,"GameFontNormalSmall","RIGHT")
    summary.values = text(summary,11,52,212,25,"GameFontHighlightLarge")
    summary.minimum = text(summary,227,52,109,25,"GameFontHighlightLarge","RIGHT")
    summary.feedback = text(summary,11,80,326,22)
    summary:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight","ADD")
    summary:SetScript("OnClick",function(self)
        if ready() and self.key then
            openGoals(self.key)
        end
    end)
    summary:SetScript("OnEnter",hover)
    summary:SetScript("OnLeave",unhover)
    summary:SetScript("OnHide",unhover)
    summary:Hide()
end

local function showSummary()
    local p,r,s = state.p,state.result,state.s
    local key = p.primary or p.query.stat or editStat or state.shortcuts[1]
    if not key then return end
    local goal = p.goals[key]
    local current,proposed,delta,estimate = G.displayStat(s,r,key)
    local gap = r and not r.unknown[key] and r.gaps[key] or nil
    local title = (key==p.primary and "Primary • " or "")..label(key)
    summary.key = key
    summary.title:SetText(title)
    summary.delta:SetText(amount(key,delta,true,estimate))
    widgets.difference(summary.delta,delta or 0)
    summary.values:SetText(amount(key,current).." to "..amount(key,proposed,false,estimate))
    summary.target:SetText(goal and goal.mode=="min" and "Minimum" or "Goal")
    summary.minimum:SetText(goal and (goal.mode=="min" and amount(key,goal.value) or "Maximize") or "—")
    local message = "Browse only • Click to set a target"
    if goal and goal.mode=="min" then
        message = gap and gapText(key,r,gap,"Minimum met") or projectedGap(key,r,goal) or "Gap unknown"
    elseif goal then message = "Maximize • Click to edit" end
    summary.feedback:SetText(message)
    summary.lines = {title,compareLine(key,r),"Click to edit this goal."}
    summary:Show()
end

local function makeRow(x,y,w,stripe)
    local b = position(CreateFrame("Button",nil,frame),x,y,w,37)
    b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight","ADD")
    b.highlight=widgets.fill(b,0,0,309,37,.62,.20,.02,.17)
    b.highlight:Hide()
    if stripe then
        local bg = b:CreateTexture(nil,"BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(.38,.17,.04,.062)
    end
    widgets.icon(b,4,3,31)
    widgets.ownershipMark(b)
    b.star=widgets.wishButton(b,starHover,starClick)
    b.title = text(b,42,2,211,17)
    b.note = text(b,259,2,341,17)
    b.sub = text(b,42,19,348,17,"GameFontHighlightSmall")
    b.sub:SetTextColor(.28,.155,.066)
    b.extra = text(b,395,19,205,17,"GameFontHighlightSmall","RIGHT")
    b.extra:SetTextColor(.31,.18,.09)
    b:RegisterForClicks("LeftButtonUp","RightButtonUp")
    b:SetScript("OnClick",click)
    b:SetScript("OnEnter",hover)
    b:SetScript("OnLeave",unhover)
    return b
end

local function searchBox(parent,x,y,width,prompt,action)
    local find=edit(parent,x,y,width,64)
    find.prompt=text(find,9,0,width-20,24,"GameFontHighlightSmall")
    find.prompt:SetTextColor(.36,.22,.11)
    find.prompt:SetText(prompt)
    local clear=button(find,width-29,0,29,"×",function()
        find:SetText("")
        find:ClearFocus()
    end)
    clear:Hide()
    if find.SetTextInsets then find:SetTextInsets(8,31,1,1) end
    find:SetScript("OnTextChanged",function(self)
        if syncing then return end
        local value=self:GetText()
        if issecretvalue and issecretvalue(value) then return end
        self.prompt:SetShown(value=="")
        clear:SetShown(value~="")
        if state and state.open and not state.paused then
            if type(action)=="function" then return action(value) end
            if action=="discoverName" then view,page="Items",1 end
            G.action(action,value)
        end
    end)
    find:SetScript("OnEnterPressed",function(self) self:ClearFocus() G.action("settle") end)
    find:SetScript("OnEscapePressed",function(self) self:SetText("") self:ClearFocus() end)
    find.clear=clear
    return find
end

local function syncSearch(find,q)
    local search=q.name or ""
    local typed=find:GetText()
    if issecretvalue and issecretvalue(typed) or typed~=search then
        syncing=true
        find:SetText(search)
        syncing=false
    end
    find.prompt:SetShown(search=="")
    find.clear:SetShown(search~="")
end

-- Build management occupies the item column. The live sheet, comparison
-- and per-slot catalog cursor belong to Equipment throughout.
local function manageBuild(entry)
    choose(entry.role.." • Manage build",{{"Rename…","rename"},{"Delete…","delete"}},function(action)
        if action=="rename" then return nameDialog(entry) end
        choose("Delete this "..entry.role.." build?",{{"Delete "..entry.name}},send("delete",entry))
    end)
end

local function buildRows()
    local entries=G.savedBuilds()
    if not entries then return end
    local query=library.query
    local matches=entries
    if query~="" then
        matches={}
        for _,entry in ipairs(entries) do
            if entry.search:find(query,1,true) then matches[#matches+1]=entry end
        end
    end
    local limit=7
    local pages=math.max(1,math.ceil(#matches/limit))
    page=math.max(1,math.min(page,pages))
    for i=1,limit do
        local w=rows[i]
        unhover(w)
        w.highlight:Hide()
        local entry=matches[(page-1)*limit+i]
        if entry then
            local current=entry.role==G.buildRole(state) and entry.name==state.selectedBuild
            local description=entry.role..(entry.activity and "  •  "..entry.activity or "")
            setRow(position(w,itemsX,122+(i-1)*38,309,37),entry.name,current and "Editing" or nil,
                description,nil,nil,function(key)
                    library.find:ClearFocus()
                    if key=="RightButton" then return manageBuild(entry) end
                    editStat=nil
                    G.action("load",entry)
                end,{entry.name,description,"Click to load • Right-click to rename or delete"})
            w.highlight:SetWidth(309)
            w.highlight:SetShown(current)
        else
            w:Hide()
            w.lines,w.run=nil,nil
        end
    end
    local empty=#entries==0
    library.find:SetShown(not empty)
    equipment.rule:SetShown(not empty)
    library.empty:SetShown(#matches==0)
    library.empty.title:SetText(empty and "No saved builds yet" or "No matching builds")
    library.empty.help:SetText(empty and "Try gear on your sheet, then choose Save build above to keep the outfit."
        or "Try another name or role, or clear the search.")
    library.hint:SetShown(#matches>0)
    -- Page controls sit beside the list and appear only when needed.
    position(prev,itemsX,419,92,24):SetShown(pages>1)
    position(nextPage,itemsX+217,419,92,24):SetShown(pages>1)
    position(pageNote,itemsX+95,419,118,24):SetShown(pages>1)
    enabled(prev,page>1)
    enabled(nextPage,page<pages)
    caption(nextPage,"Next")
    pageNote:SetText(page.." / "..pages)
end

local function createLibrary()
    library=position(CreateFrame("Frame",nil,equipment),itemsX,89,309,483)
    library.query=""
    library.find=searchBox(library,0,0,309,"Find a build or role",function(value)
        if not ready() or state.panel~="builds" then return end
        library.query,page=value:lower(),1
        buildRows()
    end)
    library.empty=position(CreateFrame("Frame",nil,library),0,99,309,108)
    library.empty.title=text(library.empty,5,0,299,26,"QuestTitleFont","CENTER")
    widgets.flourish(library.empty,95,32,118)
    library.empty.help=text(library.empty,24,52,261,42,"GameFontHighlight","CENTER")
    library.empty.help:SetWordWrap(true)
    library.hint=text(library,0,303,309,23,"GameFontHighlightSmall","CENTER")
    library.hint:SetText("Click to load  •  Right-click to rename or delete")
    widgets.fill(library,0,364,309,1,.37,.15,.035,.54)
    text(library,4,373,155,20,"Fancy14Font"):SetText("Sheet role")
    text(library,167,373,140,20,"Fancy14Font"):SetText("Activity")
    library.role=button(library,0,397,158,"",chooseRole)
    library.activity=button(library,162,397,147,"",chooseActivity)
    button(library,0,459,105,"Start blank",function()
        editStat=nil
        G.action("blank")
    end)
    button(library,112,459,95,"Import…",function() shareDialog(false) end)
    library.export=button(library,214,459,95,"Export…",function() shareDialog(true) end)
    library:Hide()
end

local function drawLibrary()
    if not library then createLibrary() end
    if not library:IsShown() or #G.savedBuilds()==0 or library.selection~=state.selectedBuild then
        library.query,page="",1
        syncSearch(library.find,{})
        library:Show()
    end
    library.selection=state.selectedBuild
    caption(library.role,G.buildRole(state).."…")
    caption(library.activity,state.p.activity.."…")
    enabled(library.export,state.result~=nil)
    buildRows()
    local stale=next(state.staleLocks)
    status:SetText(stale and (slotName(stale).." • Saved piece changed. Right-click that slot to unlock it.")
        or state.message~="" and state.message or not state.result and state.summary
        or "Save build keeps the outfit on your sheet. Choose a slot to return to items.")
end

local function openBuilds()
    if not ready() then return end
    if state.panel=="builds" then G.action("panel")
    else G.action("panel","builds") end
end

-- Equipment reuses the item's exact native link, tooltip and paged search,
-- without moving the player to a different task on every swap.
local function buildEquipment()
    equipment=position(CreateFrame("Frame",nil,frame),0,0,W,H)
    for _,x in ipairs({269,549,itemsX-5}) do
        widgets.fill(equipment,x-2,60,5,515,.37,.15,.035,.055)
        widgets.fill(equipment,x,60,1,515,.37,.15,.035,.57)
    end
    equipment.rule=widgets.fill(equipment,itemsX,118,309,1,.37,.15,.035,.54)
    equipment.comboNote=text(equipment,itemsX+7,89,297,24,"GameFontNormalSmall")
    equipment.slot=text(equipment,itemsX+7,59,135,26,"QuestTitleFont")
    equipment.armor=button(equipment,itemsX+89,60,89,"Armor…",function()
        equipment.find:ClearFocus()
        armorMenu(function(kind) G.action("fitArmor",kind) end)
    end)
    equipment.filter=button(equipment,itemsX+145,60,164,"All stats…",function()
        if state.panel=="combinations" then return openGoals(editStat) end
        if state.panel then return G.action("panel") end
        local choices=statOptions("All stats")
        table.insert(choices,2,{"Creatures & areas…","situation"})
        choose("Filter this slot",choices,function(key)
            if key=="situation" then
                return situationMenu(function(value) G.action("fitSituation",value) end)
            end
            G.action("fitStat",key)
        end)
    end)
    local find=searchBox(equipment,itemsX,89,174,"Search by name or ID","fitName")
    equipment.find=find
    equipment.sort=button(equipment,itemsX+178,89,131,"Item level…",function()
        find:ClearFocus()
        local keys={"level","quality","name","source","owned"}
        if state.fit.stat then
            table.insert(keys,2,"gain")
            table.insert(keys,3,"stat")
        end
        choose("Sort this slot by",options(keys,function(k) return G.equipmentSorts[k] end),
            function(k) G.action("fitSort",k) end)
    end)
    widgets.fill(equipment,28,511,226,1,.36,.16,.03,.45)
    equipment.piece=text(equipment,20,517,242,23,"GameFontHighlight","CENTER")
    equipment.restore=button(equipment,17,548,148,"Restore slot",function()
        local slot=equipment.restoreSlot
        if state.p.locks[slot] then lockChoice(slot)
        else G.action("remove",slot) end
    end)
    equipment.presets=button(equipment,169,548,96,"Presets…",chooseOutfit)
    equipment:Hide()
end

local function statMenu(title,groups,select)
    choose(title,options(groups),select)
end

local function selectBonus(key)
    if not ready() then return end
    if state.tab=="Equipment" then return G.action("fitSituation",key) end
    view,page="Items",1
    G.action("filter","situation",key)
end

local function redrawBonuses()
    if ready() then
        local x=state.tab=="Equipment" and 554 or W-268
        G.Character.showBonuses(frame,x,state,hover,statMenu,redrawBonuses,selectBonus)
    end
end

local function redrawStats()
    if ready() and state.tab=="Equipment" then
        G.Character.show(frame,state,hover,statMenu,redrawStats,chooseGoal)
    end
end

local function drawCombinations()
    local list=state.suggestions
    local pages=math.max(1,math.ceil(#list/3))
    page=math.max(1,math.min(page,pages))
    equipment.comboNote:SetText(#list>0 and "Click any piece to try the whole option." or "No further combinations")
    for i=1,3 do
        local entry=list[(page-1)*3+i]
        if entry then comboRow(i,entry) end
    end
    if #list==0 then
        setRow(position(rows[1],itemsX,125,309,37),"Check goals, filters or locks",nil,
            "You can still try items in any slot.",nil,nil,function() openGoals(editStat) end)
    end
    enabled(prev,page>1)
    enabled(nextPage,page<pages)
    caption(nextPage,"Next")
    pageNote:SetText(page.." / "..pages)
    local k=state.p.primary
    local gap=k and label(k).." • "..progress(k).."   •   " or ""
    status:SetText(state.message~="" and state.message or gap..(state.summary or "").."   •   "..filterSummary(state.p))
end

local function drawEquipment()
    local q,p,r = state.fit,state.p,state.result
    local slot=q.slot
    local worn=(r and r.equipment or state.s.equipped)[slot]
    local editing,combining,wishing=state.panel=="goals",state.panel=="combinations",state.panel=="wishlist"
    local title=slotName(slot)
    local armor=not state.panel and G.armorSlot(slot)
    if equipment.hasArmor~=armor then
        equipment.hasArmor=armor
        equipment.slot:SetWidth(armor and 80 or 135)
        equipment.slot:SetFontObject(armor and Fancy14Font or QuestTitleFont or GameFontHighlight)
        position(equipment.filter,itemsX+(armor and 181 or 145),60,armor and 128 or 164,24)
        equipment.armor:SetShown(armor)
    end
    if armor then
        equipment.armor.primary=q.armorType~=nil
        enabled(equipment.armor,true)
        caption(equipment.armor,(q.armorType or "Armor").."…")
    end
    equipment.slot:SetText(state.panel=="builds" and "My builds" or editing and "Stat goals" or combining and "Combinations" or wishing and "Wishlist" or title)
    goals:SetShown(editing)
    if state.panel then equipment.find:ClearFocus() end
    if not editing then quantity:ClearFocus() end
    equipment.find:SetShown(not state.panel)
    equipment.sort:SetShown(not state.panel)
    equipment.comboNote:SetShown(combining or wishing)
    equipment.rule:SetShown(not editing)
    equipment.piece:SetText(worn and itemName(worn) or "Empty • "..title)
    caption(equipment.filter,combining and "Edit goals" or state.panel and "Items" or
        q.situation and q.situation.."…" or q.stat and label(q.stat).."…" or "All stats…")
    caption(equipment.sort,(G.equipmentSorts[q.sort] or "Item level").."…")
    syncSearch(equipment.find,q)
    -- The previewed main hand can be the reason this slot is empty.
    local displaced=slot==17 and r and not worn and r.equipment[16] and r.equipment[16].twoHand and state.s.equipped[17] and p.preview[16]
    local restore=displaced and 16 or slot
    equipment.restoreSlot=restore
    local both = displaced or slot==16 and p.preview[17] and p.preview[17]~=G.emptySlot
        and state.s.equipped[16] and state.s.equipped[16].twoHand
    caption(equipment.restore,p.locks[restore] and "Unlock "..slotName(restore)
        or both and "Restore both hands" or "Restore "..title)
    enabled(equipment.restore,p.preview[restore] or p.locks[restore])
    equipment:Show()
    G.Sheet.show(frame,state,hover,describeSlot,activateSlot,openGoals,openWishlist)
    redrawStats()
    if state.panel=="builds" then return drawLibrary() end
    if wishing then
        equipment.comboNote:SetText("All slots • Newest first")
        return drawWishlist()
    end
    if editing then
        drawGoals(p)
        local title,why=movementInfo()
        local help=editStat=="speed" and title and title.." • "..(why or "") or
            "Click a stat to edit its goal. Choose any gear slot to return to items."
        status:SetText(state.message~="" and state.message or not r and state.summary or help)
        return
    end
    if combining then return drawCombinations() end
    for i,entry in ipairs(state.rows) do itemRow(i,entry) end
    if #state.rows==0 then
        local w=rows[1]
        position(w,itemsX,122,309,37)
        local searching=state.hasNext
        setRow(w,searching and "Checking this slot…" or "No matches for "..title,nil,
            searching and "Looking for more items…" or q.terms and "Click to clear the search." or
                G.activeArmor(q) and "Click to show all armor types." or
                (q.stat or q.situation) and "Click to clear the filter." or "Choose another slot or try /gc with an item ID.",
            nil,nil,not searching and (q.terms and send("fitName","") or G.activeArmor(q) and send("fitArmor")
                or (q.stat or q.situation) and send("fitStat")) or nil)
    end
    enabled(prev,state.hasPrev)
    enabled(nextPage,state.hasNext)
    caption(nextPage,state.ranking and "Continue" or "Next")
    pageNote:SetText(state.ranking and "Checking…" or "Page "..state.pageNumber)
    local message=state.message
    if not message or message=="" then
        if not r then message=state.summary
        elseif state.linkNotice then message=state.linkNotice
        elseif r.issue then message=r.issue
        elseif r.modeledSpeed and not r.groundDelta and state.s.movement and state.s.movement.reason then
            message=state.s.movement.reason
        elseif state.s.warning then message=state.s.warning
        elseif r.unresolved then message="Comparison unavailable. Check your equipment and refresh."
        elseif next(p.preview) then
            local full,short=changes(r,q.stat)
            local reason=r.reasons[1]
            message=(short or full)..(reason and "   •   "..reason or "")
        else message="Choose a slot, then click an item to try it. Your equipped gear stays on." end
    end
    local note = state.s.catalogNotice or r and r.modeledSpeed and r.groundDelta and G.speedAssumption or
        r and r.estimate and "~ Estimated from readable stats. Unverified effects may change totals." or
        state.projection and next(state.projection) and "~ Estimated from attributes" or
        state.s.sheetWarning or state.c.partial and "Partial catalog"
    status:SetText(message..(note and "   •   "..note or ""))
end

local function offerSearch(title,action)
    caption(searchAction,title)
    searchAction.run=action
    searchAction:Show()
end

local function paint()
    local list
    if view=="Items" then
        for i,entry in ipairs(state.rows) do if i<=N then itemRow(i,entry) end end
        local q = state.p.query
        local filtered = q.stat or q.slot or G.activeArmor(q) or q.effect or q.situation or q.allGoals or q.ownedOnly or q.sources
        local searching = q.terms or filtered
        if #state.rows==0 then
            if state.hasNext then
                row(1,"Still checking matches",nil,"Checking more results under your filters…")
            elseif q.terms and filtered then
                row(1,"No matches with these filters",nil,filterSummary(state.p))
                offerSearch("Clear filters, keep search",send("resetFilters","keepName"))
            elseif q.terms then
                row(1,"No matching items",nil,"Try fewer words, the English name or the exact item ID.")
                -- A player may remember only part of a name. Offer one
                -- explicit retry without silently relaxing their search.
                local word
                if #q.terms>1 then
                    for _,term in ipairs(q.terms) do
                        if term:match("^[a-z]+$") and #term>=3 and #term<=20 and (not word or #term>#word) then
                            word=term
                        end
                    end
                end
                if word then offerSearch("Search for “"..word.."”",send("discoverName",word))
                else offerSearch("Clear search",send("discoverName","")) end
            elseif q.sources and not next(q.sources) and not q.ownedOnly then
                row(1,"All sources are off",nil,"Reset filters or choose a route in Sources.",nil,nil,send("resetFilters"))
                offerSearch("Show all sources",send("source"))
            elseif not searching then
                row(1,"Find gear by stat or slot",nil,"Choose a shortcut or browse effects. No targets required.")
            else
                row(1,"No matching items in this search",nil,filterSummary(state.p))
                if G.activeArmor(q) then
                    offerSearch("Show all armor types",send("filter","armorType"))
                elseif q.ownedOnly then
                    row(2,"Only confirmed items count",nil,"Visit the bank for current ownership or choose Show all.")
                elseif state.c.partial or state.c.count==0 then
                    row(2,"Coverage is incomplete",nil,"Try Check bags, paste an item link after /gc, or change the filters.")
                end
            end
        end
        pageNote:SetText(state.ranking and "More candidates to check" or
            (#state.rows>0 and ("Page "..state.pageNumber.." • "..(next(state.p.preview) and "Save build to keep this outfit" or "Click an item to preview")) or state.hasNext and "Continue searching" or
            not searching and "Choose a stat or slot" or
            "No matches"))
        enabled(prev,state.hasPrev)
        enabled(nextPage,state.hasNext)
        caption(nextPage,state.ranking and "Continue" or "Next")
        return
    end
    if view=="Preview" then
        G.Sheet.show(frame,state,hover,describeSlot,activateSlot)
        showSummary()
        list=compareRows()
    elseif view=="Combinations" then list=state.suggestions
    else list=details end
    local perPage = view=="Preview" and 9 or view=="Combinations" and math.floor(N/2) or N
    local pages = math.max(1,math.ceil(#list/perPage))
    page = math.max(1,math.min(page,pages))
    for i=1,perPage do
        local entry = list[(page-1)*perPage+i]
        if not entry then break end
        if view=="Combinations" then comboRow(i,entry)
        elseif view=="Preview" then row(i,unpack(entry,1,7))
        else row(i,entry,nil,"",nil) end
    end
    if #list==0 then
        if view=="Combinations" and (next(state.p.goals) or next(state.p.required)) then
            row(1,state.summary or "No verified combinations here",nil,"Check Preview for gaps and unknown values.")
            row(2,"Current search",nil,filterSummary(state.p))
            if next(state.p.locks) then
                row(3,"Locks preserved",nil,"Right-click an equipment slot to review its lock.")
            end
        else
            row(1,view=="Combinations" and "No suggestions yet" or "Choose a piece",
                nil,"Browse a slot or select an item in Discover.")
        end
    end
    pageNote:SetText((view=="Preview" and match(state.result) .. " • Equipped to Preview" or view) ..
        (pages>1 and "  "..page.."/"..pages or ""))
    enabled(prev,page>1)
    enabled(nextPage,page<pages)
    caption(nextPage,"Next")
end

local function build()
    frame = CreateFrame("Frame", "GearbrewWindow", UIParent)
    frame:Hide()
    frame:SetFrameStrata("DIALOG")
    frame:SetSize(W,H)
    frame:SetPoint("CENTER")
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart",function(self) self:StartMoving() end)
    frame:SetScript("OnDragStop",function(self) self:StopMovingOrSizing() end)
    frame:SetScript("OnHide",function() G.action("close") end)
    if UISpecialFrames then table.insert(UISpecialFrames,"GearbrewWindow") end
    widgets.page(frame)
    frame.close=widgets.closeButton(frame,send("close"))
    widgets.fill(frame,15,14,W-30,37,.46,.17,.026,.072)
    widgets.fill(frame,16,52,W-32,1,.37,.15,.035,.54)
    aside=widgets.fill(frame,15,57,224,521,.42,.18,.035,.064)
    divider=widgets.fill(frame,244,60,1,512,.37,.15,.035,.54)
    widgets.fill(frame,16,582,W-32,1,.37,.15,.035,.54)
    frame.badge = widgets.medallion(frame,23,19,27)
    frame.badge:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
    text(frame,57,15,99,31,"Fancy20Font"):SetText("Gearbrew")
    for i,name in ipairs({"Equipment","Discover"}) do
        tabs[name] = button(frame,157+(i-1)*94,20,92,name,function()
            view,page = name=="Discover" and "Items" or "Preview",1
            G.action("tab",name)
        end,"tab")
    end
    widgets.fill(frame,348,21,1,22,.37,.15,.035,.4)
    buildsButton=button(frame,355,20,82,"Builds…",openBuilds)
    saveButton=button(frame,441,20,96,"Save build",function() nameDialog() end,"primary")
    undoButton=button(frame,W-337,20,68,"Undo",send("undo"))
    reset=button(frame,W-265,20,116,"Reset gear",send("clear"))
    button(frame,W-145,20,87,"Refresh",send("refresh"))
    for i,name in ipairs({"Items","Wishlist","Combinations","Preview","Notes"}) do
        views[name] = button(frame,251+(i-1)*122,58,120,name,function() selectView(name) end,"tab")
    end
    for i=1,N do
        rows[i] = makeRow(252,90+(i-1)*38,608,i%2==1)
    end
    for i=1,math.floor(N/2) do partners[i] = makeRow(558,90+(2*i-1)*38,302,false) end
    buildSummary()
    buildEquipment()
    equippedLabel = widgets.ink(frame,161,85,69,20,"GameFontNormalSmall","RIGHT")
    equippedLabel:SetText("Equipped")
    equippedLabel:Hide()
    prev = button(frame,252,548,92,"Previous",function() step(-1) end)
    pageNote = text(frame,350,548,412,24,"GameFontHighlight","CENTER")
    nextPage = button(frame,768,548,92,"Next",function() step(1) end)
    status = text(frame,29,585,W-58,41,"GameFontNormal","CENTER")
    status:SetWordWrap(true)
    buildGoals()

    picker=modal(20)
    local panel=picker.panel
    local function dismiss() picker:Hide() end
    picker:SetScript("OnMouseDown",dismiss)
    picker.heading = text(panel,23,15,312,26,"Fancy16Font")
    button(panel,342,16,90,"Cancel",dismiss)
    picker.search = text(panel,23,48,61,26,"Fancy14Font")
    picker.search:SetText("Search")
    picker.find = edit(panel,88,48,332,60)
    picker.find:SetScript("OnEscapePressed",dismiss)
    for i=1,N do choices[i] = button(panel,18,0,416,"",nil,"option") end
    picker.back = button(panel,18,0,94,"Previous")
    picker.more = button(panel,340,0,94,"Next")
    picker.count = text(panel,127,0,198,24,"GameFontNormal","CENTER")
    picker.divider = widgets.flourish(panel,167,0,118)
    picker:SetScript("OnHide",function()
        picker.find:ClearFocus()
        picker.find:SetScript("OnTextChanged",nil)
        picker.back.run,picker.more.run = nil,nil
        for _,b in ipairs(choices) do b.run=nil end
    end)
    picker:Hide()
    discoverFind=searchBox(frame,18,59,218,"Find by name or item ID","discoverName")
    discoverFind:Hide()
    searchAction=button(frame,257,134,220,"",nil,"primary")
    searchAction:Hide()
    frame:EnableMouseWheel(true)
    frame:SetScript("OnMouseWheel",function(_,delta)
        if not ready() or picker:IsShown() or saving and saving:IsShown() or sharing and sharing:IsShown()
            or state.panel=="goals" or state.ranking and state.showingItems then return end
        if delta<0 and nextPage.wasEnabled then step(1)
        elseif delta>0 and prev.wasEnabled then step(-1) end
    end)
end
local function clearRows(keepEquipment)
    searchAction:Hide()
    searchAction.run=nil
    G.Sheet.hide(keepEquipment)
    G.Character.hide()
    if not keepEquipment then
        equipment.find:ClearFocus()
        equipment:Hide()
    end
    unhover(summary)
    summary:Hide()
    summary.key,summary.lines = nil,nil
    for _,group in ipairs({rows,partners}) do
        for _,w in ipairs(group) do
            unhover(w)
            unhover(w.star)
            w.star.key,w.star.itemName=nil,nil
            w.highlight:Hide()
            w:Hide()
            w.lines,w.run,w.link,w.wishKey = nil,nil,nil,nil
        end
    end
end
function UI.show()
    if not frame then build() end
    frame:SetScale(math.min(1,(UIParent:GetWidth()-12)/W,(UIParent:GetHeight()-12)/H))
    frame:Show()
end
function UI.center()
    if not frame then return end
    frame:ClearAllPoints()
    frame:SetPoint("CENTER")
end
function UI.hide()
    if not frame then return end
    picker:Hide()
    if sharing then sharing:Hide() end
    if saving then saving:Hide() end
    clearRows()
    G.Character.hideBonuses()
    if library then library.find:ClearFocus() library:Hide() end
    discoverFind:ClearFocus()
    discoverFind:Hide()
    for _,b in ipairs(controls) do b.run=nil end
    for _,b in ipairs(shortcuts) do b.run=nil end
    frame:Hide()
    state,editStat,details = nil,nil,{}
    view,page,lastTab,waiting = nil,1,nil,nil
end
function UI.pending(st)
    state = st
    if not frame or not frame:IsShown() then return end
    if not waiting then
        waiting = true
        enabled(buildsButton,false)
        enabled(saveButton,false)
        enabled(undoButton,false)
        enabled(reset,false)
        if saving then enabled(saving.submit,false) end
        if st.tab=="Equipment" and equipment:IsShown() then
            -- Keep the input focused while typing. Old results are inert.
            for _,w in ipairs(rows) do unhover(w) w:Hide() end
        else clearRows() end
        picker:Hide()
        pageNote:SetText("Updating…")
        enabled(prev,false)
        enabled(nextPage,false)
    end
    if state.panel=="goals" and editStat and not state.paused then goals.feedback:SetText(progress(editStat)) end
    status:SetText("Updating comparisons…")
end
function UI.render(st,background,readings)
    state = st
    if not frame or not frame:IsShown() then return end
    if not view or (lastTab~=state.tab and (state.tab=="Discover" or lastTab=="Equipment")) then
        view,page = state.tab=="Discover" and "Items" or "Preview",1
    end
    lastTab,waiting=state.tab,false
    local fitting=state.tab=="Equipment"
    state.showingItems = fitting and not state.panel or not fitting and view=="Items"
    G.continuePage()
    clearRows(fitting and not state.paused and state.s)
    if not background then picker:Hide() end
    if state.panel~="builds" or state.paused then
        if library and library:IsShown() then library.find:ClearFocus() library:Hide() end
        if sharing then sharing:Hide() end
    end
    local interactive=not state.paused and not state.pending and state.s
    enabled(saveButton,interactive and state.result~=nil)
    enabled(undoButton,interactive and G.canUndo())
    local canReset=false
    for slot in pairs(state.p.preview) do
        if not G.keepOnReset(state,slot) then canReset=true break end
    end
    enabled(reset,interactive and canReset)
    local showSearch=state.tab=="Discover" and not state.paused and state.s~=nil
    if showSearch then syncSearch(discoverFind,state.p.query) else discoverFind:ClearFocus() end
    discoverFind:SetShown(showSearch)
    if saving then
        if state.paused or not saving.entry and not state.result then saving:Hide() end
        enabled(saving.submit,not state.pending)
    end
    for _,b in ipairs(controls) do b:Hide() b.run=nil end
    for _,b in ipairs(shortcuts) do b:Hide() b.run=nil end
    for _,field in pairs(notes) do field:Hide() end
    controlCount = 0
    equippedLabel:Hide()
    buildsButton.primary=state.panel=="builds"
    enabled(buildsButton,interactive)
    for k,b in pairs(tabs) do
        enabled(b,k~=state.tab or k=="Equipment" and state.panel=="builds",k==state.tab)
    end
    for k,b in pairs(views) do b:SetShown(not fitting) enabled(b,k~=view) end
    aside:SetShown(not fitting)
    divider:SetShown(not fitting)
    caption(reset,next(state.p.locks) and "Reset unlocked" or "Reset gear")
    position(prev,fitting and itemsX or 252,548,92,24)
    position(nextPage,fitting and itemsX+217 or 768,548,92,24)
    position(pageNote,fitting and itemsX+95 or 350,548,fitting and 118 or 412,24)
    local paging=state.panel~="goals" or state.paused
    prev:SetShown(paging)
    nextPage:SetShown(paging)
    pageNote:SetShown(paging)
    if state.paused or not state.s then
        G.Character.hideBonuses()
        enabled(prev,false)
        enabled(nextPage,false)
        frame.badge:Hide()
        frame.badge.ring:Hide()
        pageNote:SetText("Paused")
        status:SetText(state.message or "Waiting for safe character data.")
        return
    end
    local coords = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[state.s.class]
    if coords then frame.badge:SetTexCoord(unpack(coords)) end
    frame.badge:SetShown(coords~=nil)
    frame.badge.ring:SetShown(coords~=nil)
    redrawBonuses()
    if fitting then
        if state.pending then return UI.pending(st) end
        metadata=readings or {}
        drawEquipment()
        metadata=nil
        return
    end
    local p,q = state.p,state.p.query
    discover(p,q)
    if state.pending then return UI.pending(st) end
    if view=="Wishlist" then
        metadata=readings or {}
        drawWishlist()
        metadata=nil
        return
    end
    details = {}
    if state.message and state.message~="" then details[#details+1]=state.message end
    local qActive = q.terms or q.stat or q.slot or G.activeArmor(q) or q.effect or q.situation or q.allGoals
    if view=="Items" and not qActive and not q.sources and not q.ownedOnly then details[#details+1]="Choose a stat, effect or slot to begin." end
    if q.stat=="speed" or q.effect=="permanentSpeed" or p.goals.speed then
        local title,why = movementInfo()
        if title then details[#details+1]=title end
        if why then details[#details+1]=why end
    end
    for _,v in ipairs(state.notices or {}) do details[#details+1]=v end
    if not state.result and state.summary and state.summary~="" then
        table.insert(details,1,state.summary)
    end
    if state.result and state.summary and state.summary~="" then
        if view=="Combinations" then table.insert(details,1,state.summary)
        elseif next(p.goals) or next(p.required) then details[#details+1]=state.summary end
    end
    if view=="Items" and state.ranking then
        table.insert(details,1,"Checking this page… Continue to advance now.")
    end
    if state.staleLocks and next(state.staleLocks) then
        table.insert(details,1,"Locked gear changed. Open Preview to review the affected slots.")
    end
    if qActive or q.sources or q.ownedOnly then details[#details+1] = filterSummary(p) end
    if next(p.preview) then details[#details+1] = "Net changes include all preview pieces." end
    details[#details+1] = "pp means percentage points. Targets are final totals."
    details[#details+1] = "Click an item to preview it. Right-click a row to lock or unlock its slot."
    metadata = readings or {}
    paint()
    metadata = nil
    status:SetText(table.concat(details,"   •   ",1,math.min(2,#details)))
end
