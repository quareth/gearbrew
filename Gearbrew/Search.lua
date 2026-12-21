local _, G = ...
local empty = {}

-- Discovery uses the catalog indexes directly. Neither the shortlist nor its
-- work limits participate in eligibility, result counts or continuation.
local confirmed = {equipped = "Equipped", bags = "In your bags", bank = "In your bank"}
G.equipmentSorts = {level="Item level",gain="Stat gain",stat="Listed amount",
    quality="Rarity",name="Name",source="Source",owned="Owned first"}

-- A location by ID is a hint for browsing. Only an inspected physical
-- copy can pass the Owned only filter or supply its own modifiers.
function G.itemLocation(s,item)
    if item.kind=="enchant" then return nil end
    if item.owned=="lastSeen" then return item.lastSeen end
    return item.owned or (s.locations and s.locations[item.id])
end

local function normalize(value)
    return value:lower():gsub("'",""):gsub("[%s%p]+"," ")
end

function G.nameTerms(input)
    local terms={}
    for word in normalize(input):gmatch("%S+") do terms[#terms+1]=word end
    if #terms==1 and terms[1]:match("^%d+$") then
        terms.id=tonumber(terms[1])
        terms[1]="#"..terms.id.."#"
    end
    if #terms>0 then return terms end
end

local function matches(words,terms)
    if not words then return false end
    for _,term in ipairs(terms) do
        if not words:find(term,1,true) then return false end
    end
    return true
end
local function named(item,terms,localizedName)
    if terms.id then return terms.id==item.id end
    if matches(item.words,terms) or item.name and matches(normalize(item.name),terms) then return true end
    if localizedName then
        local localized=localizedName(item)
        if localized then return matches(normalize(localized),terms) end
    end
    return false
end

local generic = {}
for rating, aliases in pairs(G.ratingAliases or {}) do
    for _, key in ipairs(aliases) do
        generic[key], generic[key:gsub("Rating$", "")] = rating, rating
    end
end
local function keys(t)
    local a = {}
    for k in pairs(t) do a[#a + 1] = k end
    table.sort(a)
    return a
end

function G.source(item, q, c, s)
    local location = confirmed[item.owned]
    if q.ownedOnly then return location end
    local extra = item.kind ~= "enchant" and c and c.sourcesById and c.sourcesById[item.id]
    for pass = 1, 2 do
        local routes
        if pass == 1 then routes = item.sources else routes = extra end
        for _, route in ipairs(routes or empty) do
            if (not route.faction or (s and route.faction == s.faction))
                and (not q.sources or q.sources[route.kind]) then
                return route.label, route
            end
        end
    end
    if not q.sources then
        if not location and item.routeFaction and (not s or item.routeFaction ~= s.faction) then
            return "Known source requires "..item.routeFaction
        end
        return location or "Source unknown"
    end
end

local function contains(record, family, key)
    if family == "stat" then
        local stats = record.stats or empty
        if stats[key] ~= nil or stats[key .. "Rating"] ~= nil then return true end
        if not record.attackTypeSpecific and stats[generic[key]] then return true end
        local hints = record.statHints
        if hints and (hints[key] or hints[key.."Rating"] or
                not record.attackTypeSpecific and hints[generic[key]]) then return true end
    elseif family == "effect" and record.effects and record.effects[key] then
        return true
    end
    if not record.conditionals then return false end
    for _, bonus in ipairs(record.conditionals) do
        if bonus[family == "condition" and "kind" or family] == key then return true end
    end
    return false
end

local function contributes(item, c, family, key)
    if contains(item, family, key) then return true end
    local enchant = item.enchant and c.items[item.enchant]
    if enchant and contains(enchant, family, key) then return true end
    local thresholds = item.set and c.sets and c.sets[item.set]
    if not thresholds then return false end
    for _, bonus in ipairs(thresholds) do
        if contains(bonus, family, key) then return true end
    end
    return false
end

local function goalMatch(item, c, p)
    for key in pairs(p.goals) do
        if contributes(item, c, "stat", key) then return true end
    end
    for key in pairs(p.required) do
        if contributes(item, c, "effect", key) then return true end
    end
    return false
end

local positions = G.positions

local function anyGoal(p)
    return next(p.goals) or next(p.required)
end

local function selected(p, c, item)
    local q = p.query
    local armor=G.activeArmor(q)
    if armor and item.armorType~=armor then return false end
    if q.situation and not (item.situations and item.situations[q.situation]) then return false end
    if q.effect and not contributes(item, c, "effect", q.effect)
        and not contributes(item, c, "condition", q.effect) then return false end
    if q.allGoals and anyGoal(p) then
        if not goalMatch(item, c, p) then return false end
    elseif q.stat and not contributes(item, c, "stat", q.stat) then
        return false
    end
    if q.terms and not named(item,q.terms,p.localizedName) then return false end
    return true
end

function G.matches(s, p, c, item)
    return selected(p, c, item) and G.source(item, p.query, c, s) ~= nil
        and #positions(s, item, p.query.slot) > 0 and G.eligible(s, item) ~= false
end

local function interests(p)
    local list = {}
    if p.goals[p.primary] then list[1] = {"stat", p.primary} end
    for _, key in ipairs(keys(p.goals)) do
        if key ~= p.primary then list[#list + 1] = {"stat", key} end
    end
    for _, key in ipairs(keys(p.required)) do list[#list + 1] = {"effect", key} end
    return list
end

local function postings(c, pair)
    local bucket = c.index[pair[1]]
    return bucket and bucket[pair[2]] or {}
end

local function streams(p, c)
    local q = p.query
    if q.ownedOnly then return {} end
    local armor=G.activeArmor(q)
    if q.terms and not q.slot and c.index.all then
        if armor and c.index.armorType then return {{"armorType",armor}} end
        return {{"all"}}
    end
    if q.situation then return {{"situation",q.situation}} end
    if q.allGoals and anyGoal(p) then return interests(p) end
    if q.stat then
        -- For a common stat, walking the selected slot or single source
        -- can be much cheaper. makeRow still checks every active filter.
        local family,key="stat",q.stat
        local size=#postings(c,{family,key})
        local slot=q.slot and c.index.slot and c.index.slot[q.slot]
        if slot and #slot<size then family,key,size="slot",q.slot,#slot end
        local source=q.sources and next(q.sources)
        if source and not next(q.sources,source) and c.index.source then
            local list=c.index.source[source]
            if list and #list<size then family,key="source",source end
        end
        return {{family,key}}
    end
    -- A named trigger can be looked up without implying that it gives
    -- a permanent bonus or fulfills a required, verified effect.
    if q.effect then return {{"effect", q.effect},{"condition", q.effect}} end
    if q.slot then return {{"slot", q.slot}} end
    if q.sources then
        if not c.index.source then return {{"all"}} end
        local list = {}
        for _, kind in ipairs(keys(q.sources)) do list[#list + 1] = {"source", kind} end
        return list
    end
    if armor then
        if c.index.armorType then return {{"armorType",armor}} end
        return c.index.all and {{"all"}} or {}
    end
    -- Opening Discover shows accessible items and shortcuts without
    -- walking the catalog before the player asks for a property or slot.
    return {}
end

-- Owned copies carry independent identities. Hide the generic variant only
-- for confirmed, equivalent copies, never on the strength of a bank memory.
-- Owned maps are immutable within a captured snapshot. Don't repeatedly
-- sort hundreds of accessible copies for each goal, page or suggestion.
local inventories = setmetatable({}, {__mode="k"})
local function inventory(s)
    local cached = inventories[s.owned]
    if cached then return cached.list, cached.covered end
    local list, covered = {}, {}
    for key, item in pairs(s.owned) do
        list[#list + 1] = key
        covered[key] = true -- includes a pasted link with the exact catalog identity
        if confirmed[item.owned] and item.catalogKey then covered[item.catalogKey] = true end
    end
    table.sort(list)
    inventories[s.owned] = {list=list,covered=covered}
    return list, covered
end

local function gain(s, p, result, stat)
    if not stat then return 0 end
    if not result or result.unknown[stat] then return -math.huge end
    local delta = result.delta[stat]
    if not delta and result.totals[stat] and s.stats[stat] then
        delta = result.totals[stat] - s.stats[stat]
    end
    if not delta then return -math.huge end
    local goal = p.goals[stat]
    if goal and goal.mode == "min" and s.stats[stat] then
        -- A met floor confers no credit for additional points. A loss
        -- within the player's margin is also neutral for that goal.
        return math.min(delta, goal.value - s.stats[stat]) - math.min(0, goal.value - s.stats[stat])
    end
    return delta
end

local function rank(s, p, result, stat)
    local useful, met = 0, 0
    if result then
        for key, goal in pairs(p.goals) do
            if gain(s, p, result, key) > 0 then useful = useful + 1 end
            if goal.mode == "min" and not result.unknown[key] and result.totals[key]
                and result.totals[key] >= goal.value then met = met + 1 end
        end
        for key in pairs(p.required) do
            if result.effects[key] then useful, met = useful + 1, met + 1 end
        end
    end
    return useful, gain(s, p, result, stat), met
end

local function better(a, b)
    if a.sortGroup ~= b.sortGroup then return a.sortGroup < b.sortGroup end
    if a.sortValue ~= b.sortValue then return a.sortValue < b.sortValue end
    if a.available ~= b.available then return a.available end
    if a.owned ~= b.owned then return a.owned end
    if a.useful ~= b.useful then return a.useful > b.useful end
    if a.net ~= b.net then return a.net > b.net end
    if a.met ~= b.met then return a.met > b.met end
    if a.item.key ~= b.item.key then return a.item.key < b.item.key end
    return a.slot < b.slot
end

local function sameStats(a, b)
    for key,value in pairs(a) do if b[key] ~= value then return false end end
    for key in pairs(b) do if a[key] == nil then return false end end
    return true
end

-- Simple copies with identical properties and displacement have identical
-- ranking values. Share these only within a single immutable query pass.
-- Always evaluate the actual copy before showing any details or preview.
local function interchangeable(memo, item, slot)
    return memo and memo.worn and (item.owned == "bags" or item.owned == "bank") and item.stats
        and not memo.worn[item.copy or item.key] and slot ~= 16 and slot ~= 17
        and not (item.unique or item.set or item.enchant or item.kind or item.shield or item.listedSpeed or item.speedMeaning
            or item.requiresShield or item.conditionals or item.stackGroups or item.unresolved
            or next(item.effects or empty) or next(item.unknown or empty))
end

-- Use the same baseline as the character sheet. Keep unknown changes
-- distinct from zero and never use sheet estimates to satisfy Plan goals.
function G.equipmentGain(s,result,stat)
    if not result then return end
    local old,_,delta,estimated=G.displayStat(s,result,stat)
    if old and result.estimate and result.estimate[stat] then
        return result.estimate[stat]-old,true
    end
    return delta,estimated
end

-- Percentage points and raw ratings have different units. Keep the two
-- amounts in separate groups, followed by effects with no printed value.
function G.listedAmount(item,stat)
    if not stat then return nil,2 end
    local stats=item.stats or empty
    if stats[stat] then return stats[stat],0 end
    local rating=stats[stat.."Rating"] or not item.attackTypeSpecific and stats[generic[stat]]
    if rating then return rating,stat:match("Rating$") and 0 or 1 end
    return nil,2
end

local function makeRow(s, p, c, item, memo, rankOnly)
    if not selected(p,c,item) then return end
    local q = p.query
    local opts = positions(s, item, q.slot)
    if #opts==0 then return end
    local source, route = G.source(item, q, c, s)
    if not source then return end
    local ok, reason = G.eligible(s, item)
    if ok == false then return end
    local by,group = 0,0
    if q.sort == "slot" then by = item.slot
    elseif q.sort == "source" then by = source
    elseif q.sort == "quality" then by = -(item.quality or 0)
    elseif q.sort=="stat" then
        local value
        value,group=G.listedAmount(item,q.stat or p.primary)
        by=-(value or 0)
    elseif q.sort == "name" then
        if item.nameOrder then by=item.nameOrder
        else group,by=1,normalize(item.name or item.key) end
    elseif q.sort == "owned" then
        group=type(G.itemLocation(s,item))=="string" and 0 or 1
        by=-(item.itemLevel or 0)
    elseif q.sort == "level" then
        group,by=-(item.itemLevel or 0),-(item.quality or 0)
    end
    if q.lookup==item.key then group=-math.huge end
    -- Only evaluate visible rows when comparison cannot affect order.
    -- An unresolved replacement never earns numeric credit in Discover.
    -- A worn copy, inspection, conditional activation or required effect
    -- can change that conclusion, so always evaluate those normally.
    if memo and not memo.visible then
        local stat = p.primary or q.stat
        local neutral = not stat and not anyGoal(p)
        local unknown = not neutral and not p.tryOn and item.unresolved and not next(p.required)
            and not item.requiresShield and item.kind~="enchant" and G.resolve(c,s,item.key)==item
        if unknown then
            for _,slot in ipairs(opts) do
                local worn = s.equipped[slot]
                if worn and (worn==item or worn.id==item.id) then unknown=false break end
            end
        end
        if neutral or unknown then
            return {saved=true,item=item,slot=opts[1],sortGroup=group,sortValue=by,available=ok==true,
                owned=confirmed[item.owned]~=nil,net=stat and -math.huge or 0,useful=0,met=0}
        end
    end
    local best
    for _, slot in ipairs(opts) do
        local bucket, amount
        if ok and #opts == 1 and q.sort~="gain" and interchangeable(memo,item,slot) then
            bucket = memo[slot] or {}
            memo[slot] = bucket
            amount = item.stats[p.primary or q.stat] or 0
            local cached = bucket[amount]
            if cached and cached.item.attackTypeSpecific == item.attackTypeSpecific
                and sameStats(cached.item.stats,item.stats) then
                return {saved=true,item=item,slot=slot,sortGroup=group,sortValue=by,available=true,owned=true,
                    net=cached.net,useful=cached.useful,met=cached.met}
            end
        end
        local result, why
        if ok then
            result, why = G.evaluate(s,p,c,{[slot]=item.key},memo and memo.batch,p.tryOn and q.stat~=nil,
                rankOnly and memo.rankStats)
        end
        if q.sort=="gain" then by=-(G.equipmentGain(s,result,q.stat) or -math.huge) end
        local row = {
            item = item, slot = slot, positions = opts, source = source, route = route,
            result = result, reason = reason or why, sortGroup=group,sortValue = by,
            available = ok == true, owned = confirmed[item.owned] ~= nil,
        }
        row.useful, row.net, row.met = rank(s, p, result, p.primary or q.stat)
        if bucket then bucket[amount] = row end
        if not best or better(row, best) then best = row end
    end
    return best
end

-- Keep navigation stable when a player tries a swap, including while a
-- page is provisional. The cursor itself belongs to the original ranking.
function G.recheckRows(s, p, c, rows)
    local fresh = {}
    local memo = {batch=G.batch(s),visible=true}
    for _, row in ipairs(rows) do
        fresh[#fresh + 1] = makeRow(s, p, c, row.item, memo)
    end
    return fresh
end

local function insert(top, entry, limit, compare)
    local n = #top
    if n == limit and not compare(entry, top[n]) then return end
    local lo, hi = 1,n+1
    while lo < hi do
        local at = math.floor((lo+hi)/2)
        if compare(entry,top[at]) then hi=at else lo=at+1 end
    end
    if n == limit then top[n] = nil end
    table.insert(top,lo,entry)
end

-- A bound can only end a pass when every unseen variant ranks *strictly*
-- below the cutoff. Keep ties, including the alternative ring positions.
local function bounded(s, p, c, stream, item, last)
    local q = p.query
    if p.tryOn then return false end
    if not item or stream[1] ~= "stat" or not c.index.ranked then return false end
    local stat = stream[2]
    local printed = (item.stats or empty)[stat] or -math.huge
    if q.sort == "stat" and (q.stat or p.primary) == stat then
        -- The index orders direct amounts only. Rating aliases in the tail
        -- have to compete with one another before we can end the page.
        if generic[stat] and stat:match("Rating$") then return false end
        return last.sortGroup==0 and printed < -last.sortValue
    end
    if q.sort and q.sort ~= "default" then return false end
    if last.available and last.owned then return true end
    if not last.available or anyGoal(p) or next(p.preview) or (p.primary or q.stat) ~= stat
        or not (c.index.statSimple and c.index.statSimple[stat]) then return false end
    for _, worn in pairs(s.equipped) do
        if worn.enchant or worn.set or worn.conditionals or worn.requiresShield
            or worn.stackGroups or ((worn.stats or {})[stat] or 0) < 0 then
            return false
        end
    end
    return printed < last.net
end

-- In the common one-property search, additive candidates for one slot
-- share the same displacement. Merge their precomputed runs, evaluating
-- only each head and the replacements for emitted rows. Never use this
-- shortcut for fields that can interact with another changed property.
local function mergeable(run, stat)
    for _, key in ipairs(run.also) do
        if key == stat.."Rating" or generic[stat] == key then return false end
        if stat:match("Damage$") and key:match("Damage$") then return false end
        for _, affected in ipairs((G.derived or {})[key] or empty) do
            if affected == stat then return false end
        end
    end
    return true
end

-- Bookmarks retain sort fields and an immutable item reference, never
-- complete evaluated loadouts for the next page's unconsumed heads.
local function bookmark(row)
    if not row or row.saved then return row end
    return {saved=true, item=row.item, slot=row.slot, available=row.available,
        owned=row.owned, useful=row.useful, met=row.met, net=row.net, sortGroup=row.sortGroup,sortValue=row.sortValue}
end

local function indexedPage(s, p, c, cursor, limit, budget, stat, runs, owned, covered, memo)
    local posting = c.index.stat[stat]
    local reserve = math.max(limit, 72)
    local previous = cursor.after or {}
    -- Pages remember small cursor positions, never the sequence of all
    -- consumed keys. Pending work additionally retains at most one row
    -- per active run plus one page of exceptional candidates.
    local work = cursor.work
    if not work then
        work = {out={}, groups={}, extra={}, offset=1, list=1, last=previous.last}
        if previous.buffer then
            for i,row in ipairs(previous.buffer) do work.extra[i] = row end
            work.more,work.list = previous.more,#runs.groups+3
        end
        local first = previous.positions or {}
        for i, group in ipairs(runs.groups) do
            if mergeable(group,stat) then
                local at = first[i]
                work.groups[i] = {offset=at and at.offset or 1, mode=at and at.mode, head=at and at.head}
            end
        end
    end
    local groups, extra, out = work.groups, work.extra, work.out
    local function display(rows)
        for i,row in ipairs(rows) do
            if row.saved then rows[i] = makeRow(s,p,c,row.item) end
        end
        return rows
    end
    local function pending()
        if memo.background then return nil,{work=work,after=cursor.after},true end
        local partial = {}
        for i,row in ipairs(out) do partial[i] = row end
        for _,row in ipairs(extra) do insert(partial,row,limit,better) end
        for _, g in pairs(groups) do
            if g.head then insert(partial,g.head,limit,better) end
        end
        return display(partial),{work=work,after=cursor.after},true
    end
    -- Owned copies, sets, rating aliases, and interactions go through the
    -- general evaluator. Only this remainder needs a top-k selection.
    local function refill()
        while work.list <= #runs.groups + 2 do
            local n = work.list
            local list = n==1 and owned or n==2 and runs.other or
                (not groups[n-2] and runs.groups[n-2].raw)
            local k = list and list[work.offset]
            if not k then
                work.list,work.offset = n+1,1
            else
                if budget == 0 then return false end
                budget,work.offset = budget-1,work.offset+1
                local item
                if n == 1 then item = s.owned[k]
                elseif not covered[posting[k]] then item = c.items[posting[k]] end
                local row = item and makeRow(s,p,c,item,memo,#extra>=limit)
                if row and (not work.last or better(work.last,row)) then
                    if #extra == reserve then work.more = true end
                    insert(extra,#extra >= limit and bookmark(row) or row,reserve,better)
                end
            end
        end
        return true
    end

    local function advance(group, g)
        while not g.head and g.mode ~= "done" do
            local keyOrder = g.mode == "keys" or g.mode == "met"
            local list = keyOrder and group.byKey or group.raw
            local idx = list[g.offset]
            if not idx then
                if g.mode == "met" then
                    g.mode,g.offset = "short",1
                else
                    g.mode = "done"
                end
            elseif budget == 0 then
                return false
            else
                budget = budget - 1
                local key = posting[idx]
                local item = c.items[key]
                if not g.mode and (G.eligible(s,item) == false or #positions(s,item,p.query.slot)==0) then
                    g.mode = "done"
                else
                    local row = not covered[key] and makeRow(s,p,c,item)
                    if not row then
                        g.offset = g.offset + 1
                    elseif not g.mode and group.byKey and p.query.sort ~= "stat"
                        and (row.net == -math.huge or row.met > 0) then
                        -- Unavailable comparisons and capped gains tie by
                        -- identity. For a reached minimum merge the tied
                        -- prefix in key order, then the rest by net gain.
                        g.offset = 1
                        g.mode = row.net == -math.huge and "keys" or "met"
                    elseif (g.mode=="met" and row.met==0) or (g.mode=="short" and row.met>0) then
                        g.offset = g.offset + 1
                    else
                        g.head,g.mode = row,g.mode or "raw"
                    end
                end
            end
        end
        return true
    end

    while #out < limit do
        if not refill() then return pending() end
        local chosen, selected = extra[1],nil
        for i, group in ipairs(runs.groups) do
            local g = groups[i]
            if g then
                if not advance(group,g) then return pending() end
                if g.head and (not chosen or better(g.head,chosen)) then chosen,selected=g.head,g end
            end
        end
        if not chosen then break end
        out[#out+1] = chosen
        if selected then
            selected.head,selected.offset = nil,selected.offset+1
        else
            table.remove(extra,1)
            if #extra == 0 and work.more then
                work.more,work.list,work.offset,work.last = false,1,1,chosen
            end
        end
    end
    local filled = work.list > #runs.groups+2
    local more = not filled or #extra > 0
    local positions = {}
    for i,g in pairs(groups) do
        positions[i] = {offset=g.offset,mode=g.mode,head=bookmark(g.head)}
        local group = runs.groups[i]
        if g.mode ~= "done" and (g.offset<=#group.raw or g.mode=="met") then more=true end
    end
    local after = {positions=positions,last=bookmark(work.last),more=work.more}
    if filled then
        after.buffer = {}
        for i,row in ipairs(extra) do after.buffer[i] = bookmark(row) end
    end
    return display(out), more and {after=after} or nil,false
end

-- Level-ordered slot postings can seek past higher item levels. Start at
-- the first tie because eligibility and ownership vary by character.
local function levelOffset(c, list, last)
    local lo,hi = 1,#list+1
    while lo<hi do
        local mid = math.floor((lo+hi)/2)
        local item = c.items[list[mid]]
        local level,quality = -(item.itemLevel or 0),-(item.quality or 0)
        if level < last.sortGroup or level == last.sortGroup and quality < last.sortValue then
            lo = mid+1
        else
            hi = mid
        end
    end
    return lo
end

-- Retain only a page of best rows, independent of the total match count.
-- A pending cursor continues this same page on explicit input. Only publish
-- it as a settled page when no unexamined row can precede the last one.
function G.page(s, p, c, cursor, limit, budget, background)
    limit, budget = limit or 12, budget or 128
    cursor = cursor or {}
    local saved = cursor.after
    if saved and saved.batch then
        local out = {}
        local visible = {batch=G.batch(s),visible=true}
        local last = math.min(saved.offset+limit-1,#saved.batch)
        for i=saved.offset,last do
            out[#out+1] = makeRow(s,p,c,saved.batch[i].item,visible)
        end
        if last < #saved.batch then
            return out,{after={batch=saved.batch,offset=last+1,more=saved.more}},false
        end
        return out,saved.more and {after=saved.batch[last]} or nil,false
    end
    local top = {}
    for i, row in ipairs(cursor.top or {}) do top[i] = row end
    local stream, offset = cursor.stream or 0, cursor.offset or 1
    local overflow = cursor.overflow
    local owned, covered = inventory(s)
    -- A catalog duplicate is a hypothetical second copy. Physical copies
    -- are still checked by the evaluator and unique limits still apply.
    local slot = p.query.slot
    if p.tryOn and slot and (slot>=11 and slot<=14 or slot==16 or slot==17) then
        covered = s.owned
    end
    local lists = streams(p, c)
    -- Local inventory is already captured. Only entries matching the
    -- current lookup should consume comparison and paging capacity.
    -- A resumed catalog pass has already consumed the owned stream.
    -- Keep its budget without rescreening every copy in the player's bags.
    if stream==0 then
        local matching = {}
        for _, key in ipairs(owned) do
            local item = s.owned[key]
            if (not slot or #positions(s,item,slot)>0) and selected(p,c,item) then
                matching[#matching+1] = key
            end
        end
        owned = matching
    else owned = empty end
    -- Each bag variant can require a separate outfit evaluation. Spread
    -- large inventory searches over shorter passes with the same cursor.
    local large = cursor.large or #owned>64 and not (p.tryOn and not p.query.stat)
    if large then budget=math.min(budget,64) end
    -- Once a Discover page fills we keep only rank bookmarks. Avoid computing
    -- totals for every unrelated sheet line on those candidates. Display
    -- always resolves bookmarks with the complete, current comparison.
    local rankStats
    if not p.tryOn then
        rankStats = {}
        for key in pairs(p.goals) do rankStats[key]=s.stats[key] end
        if p.primary then rankStats[p.primary]=s.stats[p.primary] end
        if p.query.stat then rankStats[p.query.stat]=s.stats[p.query.stat] end
    end
    local memo = {batch=G.batch(s),background=background,rankStats=rankStats}
    if #owned > limit and not next(p.preview) then
        memo.worn = {}
        for _,worn in pairs(s.equipped) do
            if worn.copy or worn.key then memo.worn[worn.copy or worn.key] = true end
        end
    end
    local stat = #lists == 1 and lists[1][1] == "stat" and lists[1][2]
    local runs = stat and c.index.runs and c.index.runs[stat]
    local goal = next(p.goals)
    if runs and not p.tryOn and (not p.primary or p.primary == stat) and not next(p.required)
        and (not goal or (goal==stat and not next(p.goals, goal)))
        and p.query.sort ~= "quality" and p.query.sort ~= "source" then
        return indexedPage(s,p,c,cursor,limit,budget,stat,runs,owned,covered,memo)
    end
    -- Complex and multi-property queries keep a small read-ahead buffer
    -- of ranks. It avoids starting the same expensive pass every page.
    local ordered = c.index.slotByLevel and p.tryOn and p.query.sort=="level"
        and not p.query.lookup and #lists==1 and lists[1][1]=="slot"
    local reserve = ordered and limit or math.max(limit,72)
    local function visible()
        local rows, display = {},{batch=memo.batch,visible=true}
        for i=1,math.min(limit,#top) do
            local row = top[i]
            rows[i] = row.saved and makeRow(s,p,c,row.item,display) or row
        end
        return rows
    end
    local terms = p.query.terms
    local blocks = terms and not p.localizedName and c.index.nameBlocks
    local size = c.index.nameBlockSize
    while stream <= #lists do
        local pair = lists[stream]
        local list = stream == 0 and owned or (pair[1] == "all" and c.index.all or postings(c, pair))
        if blocks and pair and pair[1]=="all" and (offset-1)%size==0 then
            -- Skipping a block costs one unit. Matching blocks use the
            -- normal per-item budget, including when resuming mid-block.
            while budget>0 and list[offset] and not matches(blocks[(offset-1)/size+1],terms) do
                offset,budget=offset+size,budget-1
            end
        end
        local key = list[offset]
        if not key then
            stream, offset = stream + 1, 1
            if ordered and stream==1 and saved then
                offset = levelOffset(c,postings(c,lists[1]),saved)
            end
        else
            local item = stream == 0 and s.owned[key] or c.items[key]
            -- All owned copies are already accounted for. Require one
            -- actual extra match before offering another page.
            if ordered and stream==1 and overflow and #top==limit then
                local last = top[limit]
                local level = -(item.itemLevel or 0)
                if level > last.sortGroup or level == last.sortGroup and -(item.quality or 0)>last.sortValue then
                    break
                end
            end
            if #top >= limit and #lists == 1 and stream == 1 and bounded(s, p, c, pair, item, top[#top]) then
                overflow = true
                break
            end
            if budget <= 0 then
                return not background and visible() or nil, {stream = stream, offset = offset, top = top, after = cursor.after,
                    overflow = overflow, large = large}, true
            end
            offset, budget = offset + 1, budget - 1
            if stream > 0 and covered[key] then item = nil end
            -- The first matching goal owns a multi-goal candidate. This
            -- avoids an unbounded set of keys accumulated across pages.
            for i = 1, stream - 1 do
                local family, key = lists[i][1], lists[i][2]
                if item and family == "source" then
                    for _, route in ipairs(item.sources or empty) do
                        if route.kind == key and (not route.faction or s.faction == route.faction) then
                            item = nil
                            break
                        end
                    end
                elseif item and contributes(item, c, family, key) then
                    item = nil
                end
            end
            -- Stat gain in Equipment needs the comparison anyway. Keep
            -- it while the row is visible and discard it upon displacement.
            local rankOnly = not p.tryOn and #top>=limit
            local row = item and makeRow(s,p,c,item,memo,rankOnly)
            if row and (not cursor.after or better(cursor.after, row)) then
                if #top == reserve then overflow = true end
                if rankOnly or #top>=limit and not better(row,top[limit]) then row=bookmark(row) end
                insert(top,row,reserve,better)
                if top[limit+1] and not top[limit+1].saved then top[limit+1]=bookmark(top[limit+1]) end
            end
        end
    end
    local rows = visible()
    if #top > limit then
        for i,row in ipairs(top) do top[i]=bookmark(row) end
        return rows,{after={batch=top,offset=limit+1,more=overflow}},false
    end
    return rows,overflow and {after=top[limit]} or nil,false
end

-- Round-robin relevant postings rather than taking the first page of the
-- primary search. A secondary-only repair remains eligible even when that
-- goal is currently met. Acquire at most 24 slot choices per pool.
local function seeds(s, p, c, goals, start, finish, owned, covered)
    local out, added, sources, bins, order = {}, {}, {}, {}, {}
    if start > finish then return out end
    local armor=G.activeArmor(p.query)
    local function offer(item)
        if armor and item.armorType~=armor then return end
        if added[item.key] then return end
        added[item.key] = true
        if not G.source(item, p.query, c, s) or not G.eligible(s, item) then return end
        for _, slot in ipairs(positions(s, item, p.query.slot)) do
            local worn = s.equipped[slot]
            local chosen = p.preview[slot]
            local keepsChoice = not chosen or (item.kind == "enchant" and type(chosen) == "string")
            local linked = item.twoHand and (p.locks[17] or p.preview[17])
            if not linked and not p.locks[slot] and keepsChoice and not (worn and worn.key == item.key) then
                if not bins[slot] then
                    bins[slot] = {}
                    order[#order+1] = slot
                end
                local list = bins[slot]
                if #list < 24 then list[#list+1] = {slot=slot, item=item} end
            end
        end
    end
    local localKeys = {}
    for _, key in ipairs(owned) do
        for n = start, finish do
            local g = goals[n]
            if contributes(s.owned[key], c, g[1], g[2]) then
                localKeys[#localKeys+1] = key
                break
            end
        end
    end
    sources[1] = localKeys
    if not p.query.ownedOnly then
        for n = start, finish do
            local g = goals[n]
            local sets = c.index.thresholds and c.index.thresholds[g[1]]
            if sets and sets[g[2]] then sources[#sources+1] = sets[g[2]] end
            sources[#sources+1] = postings(c, g)
        end
    end
    local visits, offset = 0, 1
    local visitLimit = #sources > 2 and 256 or 128
    while visits < visitLimit do
        local before = visits
        for index, list in ipairs(sources) do
            local key = list[offset]
            if key then
                visits = visits + 1
                if index == 1 then offer(s.owned[key])
                elseif not covered[key] then offer(c.items[key]) end
            end
            if visits == visitLimit then break end
        end
        if visits == before then break end
        offset = offset + 1
    end
    -- Rotate slots before trying a second candidate at any one slot.
    -- Otherwise a long posting of similar helmets can hide a repair ring.
    for i=1,24 do
        local before = #out
        for _,slot in ipairs(order) do
            local seed = bins[slot][i]
            if seed then out[#out+1] = seed end
            if #out == 24 then return out end
        end
        if #out == before then break end
    end
    return out
end

local function worthInspecting(p, result, from)
    if not from then return true end
    for key, goal in pairs(p.goals) do
        -- A newly active permanent movement source is worth inspecting
        -- even when its stacking is unresolved. This earns no numeric
        -- gain and never certifies a target. A sprint cannot enter here.
        if key == "speed" and result.unknown.speed and result.effects.permanentSpeed
            and not from.effects.permanentSpeed and (goal.mode ~= "min" or not from.totals.speed
                or from.totals.speed < goal.value) then return true end
        local a, b = result.totals[key], from.totals[key]
        if a and b and a > b and (goal.mode ~= "min" or b < goal.value) then return true end
    end
    for key in pairs(p.required) do
        if result.effects[key] and not from.effects[key] then return true end
    end
    return false
end

local function preferred(a, b)
    if a.result.full ~= b.result.full then return a.result.full end
    if a.result.estimatedMatch ~= b.result.estimatedMatch then return a.result.estimatedMatch end
    if a.net ~= b.net then return a.net > b.net end
    if a.met ~= b.met then return a.met > b.met end
    if a.useful ~= b.useful then return a.useful > b.useful end
    if a.count ~= b.count then return a.count < b.count end
    if a.owned ~= b.owned then return a.owned > b.owned end
    return a.tie < b.tie
end

local function swap(a, b)
    if not b then return {[a.slot] = a.item.key} end
    if a.slot ~= b.slot then return {[a.slot] = a.item.key, [b.slot] = b.item.key} end
    if a.item.kind == "enchant" then a, b = b, a end
    if b.item.kind == "enchant" and a.item.kind ~= "enchant" then
        return {[a.slot] = {key=a.item.key, enchant=b.item.key}}
    end
end

function G.suggest(s, p, c)
    if not anyGoal(p) then return {}, "Choose a goal to see combinations." end
    local batch = G.batch(s)
    local baseline, why = G.evaluate(s, p, c, {}, batch)
    if not baseline then return {}, why end
    local owned, covered = inventory(s)
    local goals = interests(p)
    local leading = goals[1][1] == "stat" and goals[1][2] or nil
    local main = seeds(s, p, c, goals, 1, 1, owned, covered)
    local other = seeds(s, p, c, goals, 2, #goals, owned, covered)
    local results, seen, checked = {}, {}, 0
    local function attempt(a, b)
        if checked == 64 then return end
        local changes = swap(a, b)
        if not changes then return end
        local first = a.slot..":"..a.item.key
        local tie = first
        if b then
            local second = b.slot..":"..b.item.key
            if first > second then first, second = second, first end
            tie = first.."|"..second
        end
        if seen[tie] then return end
        seen[tie], checked = true, checked + 1
        local r = G.evaluate(s, p, c, changes, batch)
        if not b then a.result = r end
        if not r or not worthInspecting(p, r, baseline) then return end
        -- Suppress a redundant second change, but keep a partner that
        -- repairs a newly broken floor or completes a set threshold.
        if b and (not worthInspecting(p, r, a.result) or not worthInspecting(p, r, b.result)) then return end
        local entry = {changes=changes, result=r, count=b and 2 or 1, tie=tie}
        entry.owned = (confirmed[a.item.owned] and 1 or 0) + (b and confirmed[b.item.owned] and 1 or 0)
        entry.useful, entry.net, entry.met = rank(s, p, r, leading)
        insert(results, entry, 5, preferred)
    end
    local singles, firstSet, repairs = {}, {}, {}
    for _, pool in ipairs({main,other}) do
        for _,seed in ipairs(pool) do
            local id = seed.slot..":"..seed.item.key
            if not seen[id] then
                attempt(seed)
                singles[#singles+1] = seed
                local r = seed.result
                if r then
                    for _,goal in ipairs(goals) do
                        local key = goal[2]
                        local a,b = r.totals[key],baseline.totals[key]
                        if (a and b and a>b) or (r.effects[key] and not baseline.effects[key]) then
                            local list = repairs[key] or {}
                            repairs[key] = list
                            list[#list+1] = seed
                        end
                    end
                end
            end
        end
    end
    -- Use the actual net change of each trial, never its printed amount,
    -- to find partners for missed minimums or required effects. Reserve
    -- room for set completions and same-goal combinations.
    for _,seed in ipairs(singles) do
        local r = seed.result
        if checked >= 56 then break end
        if r and not r.full and not r.estimatedMatch then
            for _,goal in ipairs(goals) do
                local key = goal[2]
                if (r.gaps[key] or 0)>0 or r.missing[key] then
                    for _,candidate in ipairs(repairs[key] or {}) do
                        if candidate.slot ~= seed.slot then
                            attempt(seed,candidate)
                            break
                        end
                    end
                end
            end
        end
    end
    for _,seed in ipairs(singles) do
        local set = seed.item.set
        if set then
            local first = firstSet[set]
            if not first then firstSet[set] = seed
            elseif first.slot ~= seed.slot then attempt(first,seed) end
        end
    end
    -- Give every leading choice a complementary attempt before extending
    -- any one of them. The same-goal pool also permits two-piece bonuses.
    local function pair(left, right, same)
        for n = 1, #right do
            for i, a in ipairs(left) do
                if checked == 64 then return end
                local b = right[same and (i+n) or n]
                if b then attempt(a, b) end
            end
        end
    end
    pair(main, other, false)
    pair(main, main, true)
    pair(other, other, true)
    local status = results[1] and results[1].result.full and "Targets met" or "No verified full match"
    if results[1] and results[1].result.estimatedMatch then status = "Estimated match" end
    if not results[1] and baseline.full then
        status = "No verified improvement"
    end
    if s.sheetWarning and status == "Targets met" then status = "Meets current sheet targets" end
    local locks = next(p.locks) and " · Locks respected" or ""
    local browse = p.query.effect and not p.required[p.query.effect] and " · Effect browse only" or ""
    return results, status.." · Checked "..checked..(checked==1 and " option (limited)" or " options (limited)")..locks..browse
end
