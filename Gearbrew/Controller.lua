-- One active session. Client notifications mark dirty inputs and never do
-- collection themselves. Cancel before destroying a session or replacing work.
local _, G = ...
local state, db, host, parked, importing, wishlist
local timer, generation = nil, 0
local requestCount, attemptCount = 0, 0
local dirty, requests, attempted, undo, history, cursor, nextCursor, rankingPlan
local empty = {index={all={}, stat={}, effect={}, slot={}}, items={}, sets={}, count=0}

function G.start(storage, services)
    db, host, wishlist = G.database(storage), services, nil
    return db
end

-- Equipment has a transient slot catalog. Discover filters, build targets
-- and activity remain the player's own choices when moving between views.
local function activePlan()
    local p=state.p
    if state.tab~="Equipment" then return p end
    return {query=state.fit,preview=p.preview,locks=p.locks,lockKeys=p.lockKeys,
        activity=p.activity,goals={},required={},tryOn=true,
        localizedName=state.s.localized and G.Client.localizedName}
end

function G.cancelImport()
    importing=nil
end

local function cancel()
    if importing and G.UI.importStatus then
        G.UI.importStatus("Character data changed. Choose Preview outfit again when ready.")
    end
    G.cancelImport()
    generation = generation + 1
    if timer then timer:Cancel() timer = nil end
    requests, requestCount = {}, 0
    state.pending = false
end

local function pause(reason)
    if state.paused and state.message == reason then return end
    cancel()
    parked = nil
    state.paused, state.message = true, reason or "Paused until information is available."
    state.targetItems=nil
    state.rows, state.suggestions, state.result = {}, {}, nil
    state.s, state.hintsById, rankingPlan, state.projection = nil, {}, nil, nil
    state.hasNext, state.hasPrev = false, false
    dirty, attempted, history, cursor, nextCursor = {all=true}, {}, {}, nil, nil
    G.UI.render(state)
end

local function ready()
    local ok, why = G.Client.safe()
    if not ok then pause(why) end
    return ok
end

function G.gap(st, key)
    local target = st.p.goals[key]
    local total = st.result and st.result.totals[key]
    if total and target and target.mode == "min" then return math.max(0,target.value-total) end
end

local function notice(text)
    if text then state.notices[#state.notices+1] = text end
end

local function request(id)
    if not id or requests[id] or requestCount >= 32 then return end
    requestCount = requestCount+1
    requests[id] = generation
    if not attempted[id] then
        if attemptCount >= 96 then attempted, attemptCount = {}, 0 end
        attemptCount = attemptCount+1
        attempted[id] = true
        G.Client.request(id)
    end
end

-- One active page, including its preview and combination partners.
function G.requestVisible(item)
    if state and state.open and not state.paused and not state.pending
        and (not state.ranking or state.showingItems == false) and item and not (item.kind == "enchant" and item.spellID) then
        request(item.id)
    end
end

local function tooltipNote(result)
    if #result.lost > 0 then return "Loses "..result.lost[1] end
    local p = activePlan()
    local key = p.query.stat or p.primary
    local stat, delta = G.stats[key], result.delta[key]
    if stat and delta and delta ~= 0 and not result.unknown[key] then
        local unit = stat.unit == "%" and " pp" or ""
        return string.format("%+.6g%s %s",delta,unit,stat.label)
    end
end

local function visible(background)
    -- Changing a preview cancels old page requests. Reattach pending worn
    -- items, even if a preview now covers their slots. An arrival must
    -- refresh the original stats before the net difference is available.
    local s=state.s
    if s.uncached then
        for _,item in pairs(s.equipped) do
            if s.uncached[item.id] then request(item.id) end
        end
    end
    local hints, seen, metadata = {}, {}, {}
    for _, row in ipairs(state.rows) do
        local item, r = row.item, row.result
        local id = item.id
        if id and not state.ranking and not (item.kind == "enchant" and item.spellID) then
            local name, icon, link = G.Client.metadata(item)
            metadata[item] = {name,icon,link}
            if not name or not icon or not link then request(id) end
            if state.hints and not state.s.unreviewed and not state.ranking and r and not row.reason and not seen[id]
                and #G.positions(state.s,item) == 1 and link and not next(state.p.preview)
                and item.kind ~= "enchant" and not item.twoHand then
                local text = tooltipNote(r)
                if text then hints[id] = {link=link, text=text} end
            else hints[id] = nil end
            seen[id] = true
        end
    end
    state.hintsById = hints
    -- The renderer needs these same native values. Share only for this
    -- paint so a later item-cache event cannot reuse stale information.
    G.UI.render(state,background,metadata)
end

local browse
-- Finish only the requested page. Each continuation consumes another
-- bounded segment of its cursor and disarms on a new input or close.
function G.continuePage()
    if timer or not state or not state.open or state.paused or state.pending
        or not state.ranking or not nextCursor or not state.showingItems then return end
    local revision = generation
    timer = host.after(0.03, function()
        if revision ~= generation or not state or not state.open then return end
        timer = nil
        if not state.showingItems or not ready() then return end
        cursor = nextCursor
        browse(true)
    end)
end

browse = function(background)
    -- Keep stat confirmations stable across pages of the same search.
    -- Visible rows below use the latest preview, including new readings.
    local snapshot=state.s
    if snapshot.inspected~=rankingPlan.inspected then
        snapshot={}
        for key,value in pairs(state.s) do snapshot[key]=value end
        snapshot.inspected=rankingPlan.inspected
    end
    local rows, after, ranking = G.page(snapshot,rankingPlan,state.c,cursor,rankingPlan.tryOn and 11 or 12,128,background)
    if background and ranking then
        nextCursor = after
        G.continuePage()
        return
    end
    if state.recheck then rows = G.recheckRows(state.s,activePlan(),state.c,rows) end
    state.rows, nextCursor, state.ranking = rows, after, ranking
    state.pageNumber = (history.offset or 0) + #history + 1
    state.hasPrev, state.hasNext = #history > 0, after ~= nil
    visible(background)
end

local function capture()
    parked = nil
    local c = host.catalog() or empty
    local bank = state.ignoreBankHistory and {} or db.bank
    local s, reason = G.Client.snapshot(c,state.s,state.bags or state.p.query.ownedOnly,bank,dirty,true)
    if not s then pause(reason) return end
    if s.level ~= 60 then pause("Gearbrew supports level 60 on WoW Forever.") return end
    if s.compatible == false then c = empty end
    state.s, state.c, state.paused = s, c, false
    state.roles = G.roles[s.class] or {}
    state.presets = G.outfits[s.class] or {}
    if s.spec and state.detectedRole and s.spec ~= state.detectedRole then
        state.manualRole = false
    end
    if s.spec then state.detectedRole = s.spec end
    if not state.manualRole and s.spec and s.spec ~= state.p.role then
        state.p.role, state.selectedBuild = s.spec,nil
    end
    if state.link then
        local item, why = G.Client.item(state.link,nil,c)
        if item then
            s.owned[item.key] = s.owned[item.key] or item
            if state.newLink and state.tab=="Equipment" then
                -- Bring the requested copy to the front of its slot search.
                -- It remains a link, never proof of ownership.
                local slot = item.slot
                for _,possible in ipairs(G.positions(s,item)) do
                    if possible==state.fit.slot then slot=possible end
                end
                state.fit = {slot=slot,sort="level",lookup=item.key}
            end
        elseif why == "Uncached item" then
            local id=tonumber(state.link:match("item:(%d+)") or state.link)
            -- A numeric lookup can open its verified slot before WoW
            -- supplies the localized name. Never substitute for a variant.
            local key=c.byId and c.byId[id]
            if state.newLink and tonumber(state.link) and key and G.eligible(s,c.items[key])~=false then
                state.fit={slot=c.items[key].slot,sort="level",lookup=key}
            end
            request(id)
        end
        state.linkNotice = why
        if item then state.newLink = false end
    end
    dirty = {}
    return true
end

-- Check disputed stats and, on another build, each selected catalog piece.
-- Never scan candidate lists or persist observations in the catalog or plans.
local function inspectPreview(s,p,c)
    local checked
    for _,v in pairs(p.preview) do
        local key=type(v)=="table" and v.key or v
        local row=c.items[key]
        if row and not (s.owned and s.owned[key])
            and (s.unreviewed and row.kind~="enchant" and row.id
                or row.statHints or row.origin=="forever" and not next(row.stats)) then
            checked=checked or {}
            local item,why
            item=checked[key] or s.inspected and s.inspected[key]
            if not item then item,why=G.Client.item(row.id,nil,c) end
            if item and item.statsRead and item.catalogKey==key and item.slot==row.slot
                and not item.variant and not item.enchant then
                item.key=key
                checked[key]=item
            elseif why=="Uncached item" then
                s.uncached=s.uncached or {}
                s.uncached[row.id]=true
                request(row.id)
            end
        end
    end
    s.inspected=checked
end

local function refresh(keepPage,resume)
    cancel()
    if not ready() then return end
    if next(dirty) and not capture() then return end
    local s, p, c = state.s, state.p, state.c
    if not s then return end
    state.notices, state.staleLocks = {}, {}
    for slot, key in pairs(p.lockKeys) do
        if p.locks[slot] and G.lockIdentity(s,p,slot) ~= key then
            state.staleLocks[slot] = true
        end
    end
    notice(s.warning)
    notice(s.catalogNotice)
    notice(s.sheetWarning)
    notice(state.linkNotice)
    if db.readOnly then notice("Settings incompatible. Original data preserved.") end
    if c == empty then notice("Catalog unavailable. Showing accessible items only.")
    elseif c.count == 0 then notice("No verified catalog stats. Try bags or paste an item link.")
    elseif c.partial then notice("Partial catalog. Some items or sources are unknown.") end
    if (p.query.stat == "speed" or p.goals.speed) and s.unknown and s.unknown.speed then
        notice("Permanent run speed unverified. Listed bonuses may not stack.")
    end
    if state.choiceRole ~= p.role or state.choiceClass ~= s.class or #state.shortcuts == 0 then
        state.shortcuts, state.ideas = G.choices(s.class, p.role)
        state.choiceRole, state.choiceClass = p.role, s.class
    end
    -- Rehydrate game-only pieces when loading a saved shared build or
    -- refreshing the character snapshot. Never add them to owned inventory.
    if next(p.preview) then
        local missing,why=G.sharedItems(s,p,c)
        if not missing then notice(why)
        elseif next(missing) then
            s.uncached=s.uncached or {}
            for id in pairs(missing) do s.uncached[id]=true request(id) end
        end
    end
    local fitting = state.tab=="Equipment"
    inspectPreview(s,p,c)
    local result, reason = G.evaluate(s,p,c,{},nil,fitting)
    state.projection = fitting and G.Client.project and G.Client.project(s,result) or nil
    state.result = result
    state.savedItems=state.savedItems or G.savedItemIndex(state,db)
    state.targetItems=G.targetItemIndex(state)
    notice(reason)
    for slot, v in pairs(state.tab~="Equipment" and p.preview or {}) do
        local item = G.resolve(c,s,type(v)=="table" and v.key or v)
        local extra = type(v) == "table" and G.resolve(c,s,v.enchant)
        if item and not G.matches(s,p,c,item) and not (extra and G.matches(s,p,c,extra)) then
            notice(G.slots[slot].." preview outside current filters.")
        end
    end
    if (not fitting or state.panel=="combinations") and result and (next(p.goals) or next(p.required)) then
        state.suggestions, state.summary = G.suggest(s,p,c)
    else
        state.suggestions, state.summary = {}, reason or "Choose a goal to compare combinations."
    end
    state.recheck = keepPage or (resume and parked~=nil)
    if resume and parked then
        history,cursor,rankingPlan = parked.history,parked.cursor,parked.plan
        parked = nil
        browse()
    elseif keepPage then
        state.rows = G.recheckRows(s,activePlan(),c,state.rows)
        visible()
    else
        history, cursor, rankingPlan = {}, nil, G.copy(activePlan())
        rankingPlan.inspected=s.inspected
        browse()
    end
end

local function selectTab(tab)
    local equipment = state.tab=="Equipment"
    if not equipment and tab=="Equipment" then
        -- The previous page no longer describes a pending text edit.
        parked = not state.pending and {history=history,cursor=cursor,plan=rankingPlan} or nil
    end
    if tab~="Equipment" then state.newLink=false end
    state.tab = tab
    if equipment~=(tab=="Equipment") then
        refresh(false,equipment)
    else
        G.UI.render(state)
    end
end

local locationEvents={BAG_UPDATE_DELAYED=true,BANKFRAME_OPENED=true,BANKFRAME_CLOSED=true,
    BANK_TABS_CHANGED=true,PLAYERBANKSLOTS_CHANGED=true}
local function onlyBadgesChanged()
    if not state.s or not state.s.badgesRead or state.s.bagsRead or not next(dirty) then return false end
    for event in pairs(dirty) do if not locationEvents[event] then return false end end
    return true
end

local function queue(editing)
    if state.pending and not editing then return end
    cancel()
    local revision = generation
    state.pending = true
    G.UI.pending(state)
    timer = host.after(0.15, function()
        if revision == generation and state and state.open then
            timer = nil
            -- Picking up an unrelated item should not restart a search.
            -- Respect the same cancellation and client guards as a snapshot.
            if not editing and onlyBadgesChanged() then
                local locations,why=G.Client.locations(state.c,state.ignoreBankHistory and {} or db.bank)
                if not locations then return pause(why) end
                dirty,state.pending,state.s.locations={},false,locations
                if state.tab~="Equipment" or state.fit.sort~="owned" then return visible(true) end
            end
            -- Adjusting a target leaves the underlying slot query intact.
            refresh(editing and state.panel=="goals" and not next(dirty))
        end
    end)
end

function G.event(event, id, success)
    if not state or not state.open then return end
    if event == "BANKFRAME_CLOSED" then state.ignoreBankHistory = nil end
    if event == "PLAYER_REGEN_DISABLED" then pause("Paused during combat.") return end
    if event=="ITEM_DATA_LOAD_RESULT" and importing and importing.ids[id] then
        if not ready() then return end
        importing.ids[id]=nil
        if not success then
            G.cancelImport()
            return G.UI.importStatus("Item #"..id.." is unavailable. Check the code or try again.")
        end
        -- One retry only, after the last requested item arrives.
        if not next(importing.ids) then return G.action("import",importing.code,true) end
    end
    if event == "ITEM_DATA_LOAD_RESULT" and requests[id] ~= generation then return end
    -- The first event schedules one guarded snapshot. Further notifications
    -- add only their name to the set until that same snapshot runs.
    if state.pending and event ~= "ITEM_DATA_LOAD_RESULT" then
        dirty[event] = true
        return
    end
    if not ready() then return end
    if event == "ITEM_DATA_LOAD_RESULT" then
        requests[id] = nil
        if success then
            if state.newLink and id == tonumber(state.link:match("item:(%d+)") or state.link)
                or state.s and state.s.uncached and state.s.uncached[id] then
                dirty[event] = true
                queue(false)
            else
                -- Many row names may arrive together. A single repaint
                -- updates hints without restarting comparisons or paging.
                if not timer then
                    local revision = generation
                    timer = host.after(0.15,function()
                        if revision ~= generation or not state or not state.open then return end
                        timer = nil
                        if ready() then visible(true) end
                    end)
                end
            end
        end
        return
    end
    if state.paused then dirty.all = true refresh() return end
    if event == "PLAYER_REGEN_ENABLED" then return end
    dirty[event] = true
    queue(false)
end

local function show(link)
    if not state then
        state = {tab="Equipment", fit={slot=1,sort="level"}, p=G.blank(), rows={}, suggestions={}, notices={},
            message="", roles={}, shortcuts={}, presets={}, summary="", c=empty}
        G.state = state
    end
    if not state.open then
        state.open, state.hints, state.tab = true, db.hints, "Equipment"
        wishlist=wishlist or G.Wishlist.open(db)
        state.wishlist=wishlist
        history, undo, cursor = {}, {}, nil
        host.watch(true)
        G.UI.show()
    end
    state.panel=nil
    if link then
        state.link, state.newLink, state.tab = link, true, "Equipment"
    end
    dirty, attempted, state.message = {all=true}, {}, ""
    refresh()
end

local function close()
    if not state or not state.open then return end
    parked,state.builds = nil,nil
    state.savedItems,state.targetItems=nil,nil
    state.open, state.ignoreBankHistory, state.showingItems = false, nil, nil
    cancel()
    host.watch(false)
    state.rows, state.suggestions, state.hintsById, state.projection = {}, {}, {}, nil
    state.result, state.s, state.link, state.linkNotice, state.newLink, rankingPlan = nil,nil,nil,nil,nil,nil
    cursor, nextCursor, undo, history, dirty, attempted = nil, nil, nil, nil, nil, nil
    G.UI.hide()
end

local function checkpoint(outfit,wholePlan)
    return {preview=G.copy(state.p.preview),locks=G.copy(state.p.locks),
        lockKeys=G.copy(state.p.lockKeys), outfit=outfit, role=state.p.role,
        manual=state.manualRole, build=state.selectedBuild, draft=state.draft,
        fit=outfit and state.fit,
        plan=wholePlan and state.p or nil}
end

function G.canUndo()
    return undo and #undo>0
end

-- A locked off hand also needs its paired main hand if resetting that
-- slot would bring back the character's equipped two-hander.
function G.keepOnReset(st,slot)
    local p=st.p
    return p.locks[slot] or slot==16 and p.locks[17] and p.preview[17] and p.preview[17]~=G.emptySlot
        and st.s and st.s.equipped[16] and st.s.equipped[16].twoHand
end

-- Only index personal names while the library is actually being used.
function G.savedBuilds()
    if not state or not state.open or state.paused or state.panel~="builds" then return end
    if not state.builds or state.buildRole~=G.buildRole(state) or state.buildSelection~=state.selectedBuild then
        state.builds=G.listBuilds(state,db)
        state.buildRole,state.buildSelection=G.buildRole(state),state.selectedBuild
    end
    return state.builds
end

local function remember(previous)
    if #undo >= 20 then table.remove(undo,1) end
    undo[#undo+1]=previous or checkpoint()
end

local function report(msg)
    state.message = msg
    G.UI.render(state)
end

local function goal(p,k,v)
    if not G.stats[k] then return end
    parked=nil
    p.goals[k] = v
    if v and not p.primary then p.primary = k end
    if not v and p.primary == k then
        p.primary = nil
        for _, key in ipairs(G.statKeys) do if p.goals[key] then p.primary = key break end end
    end
    p.query.allGoals = next(p.goals) ~= nil or next(p.required) ~= nil
end

-- Imports and presets both land on the same live character sheet. Imported
-- goals and filters replace the current plan, so its undo restores them too.
local function tryOutfit(plan,title,shared,preset,slot)
    local previous=checkpoint(true,shared)
    if preset and G.Character then previous.view=G.Character.view() end
    remember(previous)
    state.p,state.manualRole,state.selectedBuild=plan,plan.role~=nil,nil
    state.draft=shared and title or nil
    state.targetView=preset
    state.fit={slot=slot or 1,sort="level",situation=preset and preset.key}
    state.panel=nil
    state.newLink,state.linkNotice=false,nil
    state.message=(shared and "Imported " or "Trying ")..title..". Undo restores your last preview."
    if shared then
        parked=nil
        state.tab="Equipment"
        refresh()
    elseif state.tab~="Equipment" then selectTab("Equipment")
    else refresh() end
end

local buildActions = {save=true,rename=true,delete=true,load=true}
function G.action(name,a,b)
    if name == "open" then return show(a) end
    if name == "close" then return close() end
    if not state or not state.open or not ready() then return end
    if state.paused then
        if name == "refresh" then refresh() end
        return
    end
    G.cancelImport()
    local p = state.p
    state.message = ""
    if name == "slide" then
        if not G.stats[a] or type(b) ~= "number" or not (b >= 0 and b < math.huge) then return end
        goal(p,a,{mode="min",value=b})
        queue(true)
        return
    elseif name == "settle" then
        if state.pending then refresh(state.panel=="goals" and not next(dirty)) end
        return
    elseif name == "refresh" then
        dirty, attempted = {all=true}, {}
    elseif name=="wish" then
        if state.pending or not G.Wishlist.toggle(state.wishlist,a) then return end
        -- No new ranking, inventory scan, or undo entry for a bookmark.
        return G.UI.render(state,true)
    elseif name == "tab" and (a=="Equipment" or a=="Discover") then
        state.panel=nil
        return selectTab(a)
    elseif name=="panel" then
        if state.pending or a and a~="goals" and a~="combinations" and a~="wishlist" and a~="builds" then return end
        local previous=state.panel
        state.panel=a
        if state.tab~="Equipment" then return selectTab("Equipment") end
        -- Opening the list does not change the search, sheet or inventory.
        if (a=="builds" and not previous or previous=="builds" and not a) and not next(dirty) then
            return G.UI.render(state)
        end
        return refresh(true)
    elseif name=="slot" and G.slots[a] then
        state.panel=nil
        state.newLink = false
        -- Keep the stat and its ordering across slots, leaving name and ID searches behind.
        local q=state.fit
        state.fit = {slot=a,stat=q.stat,situation=q.situation,armorType=q.armorType,sort=q.stat and q.sort or "level"}
        if state.tab~="Equipment" then return selectTab("Equipment") end
    elseif name=="fitArmor" and state.tab=="Equipment" and (a==nil or G.armorRank[a]) then
        state.panel,state.newLink=nil,false
        state.fit.armorType,state.fit.lookup=a,nil
    elseif name=="fitSituation" and state.tab=="Equipment" and (not a or G.Situations.keys[a]) then
        state.panel,state.newLink=nil,false
        state.fit.situation,state.fit.stat,state.fit.sort,state.fit.lookup=a,nil,"level",nil
    elseif name=="fitStat" and state.tab=="Equipment" and (not a or G.stats[a]) then
        state.panel=nil
        state.newLink = false
        state.fit.stat,state.fit.sort,state.fit.lookup=a,a and "gain" or "level",nil
        state.fit.situation=nil
    elseif name=="fitSort" and state.tab=="Equipment" and G.equipmentSorts[a] then
        if (a=="gain" or a=="stat") and not state.fit.stat then return end
        state.newLink=false
        state.fit.sort,state.fit.lookup=a,nil
    elseif type(a)=="string" and (name=="fitName" and state.tab=="Equipment"
        or name=="discoverName" and state.tab=="Discover") then
        local q=name=="fitName" and state.fit or p.query
        state.newLink=false
        q.name,q.terms,q.lookup=a~="" and a or nil,G.nameTerms(a),nil
        if a~="" then queue(true) return end
    elseif name == "next" or name == "prev" then
        if state.pending then return end
        if name == "next" and nextCursor then
            if not state.ranking then
                if #history >= 32 then
                    table.remove(history,1)
                    history.offset = (history.offset or 0) + 1
                end
                history[#history+1] = cursor and {after=cursor.after} or {}
            end
            cursor = nextCursor
        elseif name == "prev" and #history > 0 then cursor = table.remove(history)
        else return end
        cancel()
        attempted = {}
        browse()
        return
    elseif name == "lock" and G.slots[a] then
        remember()
        p.locks[a] = not p.locks[a] or nil
        p.lockKeys[a] = p.locks[a] and G.lockIdentity(state.s,p,a) or nil
    elseif name=="export" then
        if state.pending then return nil,"Wait for current results." end
        return G.exportBuild(state.s,p,state.c,state.result,a)
    elseif name=="import" then
        if state.pending then return G.UI.importStatus("Wait for current results.") end
        local plan,why,missing=G.importBuild(state.s,p,state.c,a)
        if plan then return tryOutfit(plan,why,true) end
        if missing then
            if b then return G.UI.importStatus("Item data unavailable. Refresh and retry.") end
            importing={ids=missing,code=a}
            for id in pairs(missing) do
                if not G.Client.request(id) then
                    G.cancelImport()
                    return G.UI.importStatus("Item #"..id.." is unavailable. Refresh and retry.")
                end
            end
        end
        return G.UI.importStatus(why)
    elseif name=="situationPreset" then
        if state.pending then return report("Wait for current results.") end
        local preset=G.Situations.presets[a]
        if not preset then return end
        local plan,count,slot=G.Situations.prepare(state.s,p,state.c,preset)
        if not plan then return report(count) end
        local title=preset.name.." • "..count..(count==1 and " swap" or " swaps")
        return tryOutfit(plan,title,false,preset,slot)
    elseif name == "preset" then
        if state.pending then return report("Wait for current results.") end
        local preset = state.presets[a]
        if not preset then return report("Choose an outfit for your class.") end
        local plan, why = G.prepareOutfit(state.s,p,state.c,preset)
        if not plan then return report(why) end
        return tryOutfit(plan,preset.role.." • "..preset.name)
    elseif name == "preview" then
        if state.pending then return report("Wait for current results.") end
        local result, why = G.evaluate(state.s,activePlan(),state.c,a)
        if not result then return report(why) end
        remember()
        p.preview = G.mergePreview(state.c,state.s,p.preview,a,state.tab=="Equipment" and p.locks)
    elseif name == "remove" then
        if p.locks[a] then return report("Unlock this slot first.") end
        local both = a == 16 and state.s.equipped[16] and state.s.equipped[16].twoHand
            and p.preview[17] and p.preview[17]~=G.emptySlot
        if both and p.locks[17] then return report("Unlock Off hand to restore both hands.") end
        remember()
        p.preview[a] = nil
        if both then p.preview[17] = nil end
    elseif name == "undo" then
        local last = table.remove(undo)
        if not last then return report("Nothing to undo.") end
        if last.plan then
            state.p,p,parked=last.plan,last.plan,nil
            dirty.all=true
        else
            p.preview,p.locks,p.lockKeys = last.preview,last.locks,last.lockKeys
        end
        if last.outfit then
            p.role,state.manualRole,state.selectedBuild,state.draft = last.role,last.manual,last.build,last.draft
            state.targetView=last.view
            if last.fit~=state.fit then
                state.fit=last.fit
                return refresh()
            end
        end
    elseif name == "clear" then
        if not next(p.preview) then return end
        local kept = {}
        for slot,choice in pairs(p.preview) do
            if G.keepOnReset(state,slot) then kept[slot]=choice end
        end
        if kept[16] and not p.locks[16] then
            state.message = "Kept both hands. Unlock the off hand to restore your two-hander."
        elseif next(kept) then
            state.message = "Locked items kept. Unlock them to restore all gear."
        end
        for slot in pairs(p.preview) do
            if not kept[slot] then
                remember()
                p.preview = kept
                break
            end
        end
    elseif name == "filter" then
        if a=="situation" and b and not G.Situations.keys[b] then return end
        if a=="armorType" and b~=nil and not G.armorRank[b] then return end
        p.query.lookup = nil
        p.query[a] = b
        if a == "stat" or a == "effect" or a=="situation" then p.query.allGoals = false end
        if a == "ownedOnly" then dirty.all = true end
    elseif name == "source" then
        p.query.lookup = nil
        local sources = p.query.sources
        if not a then p.query.sources = nil
        else
            if not sources then
                sources = {}
                for _, kind in ipairs(G.sources) do sources[kind] = true end
            end
            sources[a] = not sources[a] or nil
            local all = true
            for _, kind in ipairs(G.sources) do if not sources[kind] then all = false end end
            if all then p.query.sources = nil else p.query.sources = sources end
        end
    elseif name == "goal" then goal(p,a,b)
    elseif name == "primary" and p.goals[a] then p.primary,parked = a,nil
    elseif name == "require" then
        parked=nil
        p.required[a] = not p.required[a] or nil
        p.query.allGoals = next(p.goals) ~= nil or next(p.required) ~= nil
    elseif name == "resetGoals" then
        parked=nil
        p.goals,p.required,p.primary,p.query.allGoals = {},{},nil,false
    elseif name == "resetFilters" then
        local q=p.query
        if q.ownedOnly and not state.bags then dirty.all=true end
        p.query = {sort="default"}
        if a=="keepName" then p.query.name,p.query.terms=q.name,q.terms end
    elseif name == "activity" then p.activity = a
    elseif name == "role" then
        local role=a or state.s.spec
        if p.role~=role then state.selectedBuild=nil end
        p.role,state.manualRole=role,a~=nil
    elseif name == "bags" then
        state.bags,dirty.all = not state.bags,true
    elseif name == "clearBank" then
        db.bank,dirty.all,state.ignoreBankHistory = {},true,true
        state.message = "Bank history cleared."
    elseif name == "hints" then
        db.hints = not db.hints
        state.hints = db.hints
        -- Updating tooltip preferences doesn't change the ranked inventory.
        if not state.pending and not next(dirty) then return visible() end
    elseif name == "blank" or name == "idea" then
        if state.pending or name=="idea" and not state.ideas[a] then return end
        remember(checkpoint(true,true))
        if name=="blank" then
            state.p,state.selectedBuild,state.draft=G.blank(p.role),nil,nil
            state.fit={slot=state.fit.slot,sort="level"}
            state.message="Starting from your equipped gear. Undo restores the previous outfit."
        else
            -- A Discover shortcut changes the search, never the gear, locks or targets.
            local idea=state.ideas[a].plan
            state.p=G.copy(p)
            state.p.query,state.p.activity,state.p.role=G.copy(idea.query),idea.activity,idea.role
            if idea.role~=p.role then state.manualRole,state.selectedBuild=true,nil end
        end
        state.panel,parked=nil,nil
        if p.query.ownedOnly and not state.bags then dirty.all=true end
    elseif buildActions[name] then
        if state.pending then return "Wait for the current comparison." end
        if name=="save" and not state.result then return "Resolve the unavailable gear before saving." end
        local previous=name=="load" and checkpoint(true,true)
        local why = G.editBuild(state,db,name,a,b)
        if why then
            report(why)
            return why
        end
        state.builds=nil
        if name=="save" or name=="load" then state.draft=nil end
        if name == "load" then
            state.savedItems=nil -- Prefer the loaded name when several outfits use an item.
            remember(previous)
            state.manualRole,dirty.all = state.p.role ~= nil,true
            state.tab,state.panel,parked="Equipment",nil,nil
            state.fit={slot=state.fit.slot,sort="level"}
            state.link,state.linkNotice,state.newLink=nil,nil,false
            for slot, choice in pairs(state.p.preview) do
                local key = type(choice)=="table" and choice.key or choice
                local equipped = state.s.equipped[slot]
                if key:find("^owned:") and (not equipped or equipped.key ~= key) then
                    state.bags = true
                end
            end
        else
            state.savedItems=G.savedItemIndex(state,db)
            if name=="save" then return report("Saved "..state.selectedBuild..".") end
            local role=type(a)=="table" and a.role or G.buildRole(state)
            local prior=type(a)=="table" and a.name or a
            local renamed=name=="rename" and G.buildName(b) or nil
            for _,last in ipairs(undo) do
                if last.outfit and last.role==role and last.build==prior then last.build=renamed end
            end
            return report(renamed and "Renamed build to "..renamed.."." or "Deleted "..prior..".")
        end
    else return end
    local keep = name == "preview" or name == "clear" or name == "remove" or name == "undo" or name == "lock"
        or state.panel=="goals"
    refresh(keep and not next(dirty))
end
