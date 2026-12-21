local _, G = ...

-- The first property is an example search. Nothing here is a requirement.
local roster = {
    DRUID={{"Balance","spellDamage","spellHit"},{"Feral Cat","attackPower","crit"},
        {"Feral Bear","armor","dodge"},{"Restoration","healing","mp5"}},
    HUNTER={{"Beast Mastery","rangedPower","rangedCrit","pet"},{"Marksmanship","rangedHit","rangedCrit"},
        {"Survival","stamina","rangedCrit"}},
    MAGE={{"Arcane","intellect","mana"},{"Fire","fireDamage","spellDamage"},
        {"Frost","frostDamage","spellCrit","conditionalCrit"}},
    PALADIN={{"Holy","healing","mp5"},{"Protection","defense","block"},
        {"Retribution","speed","hit"}},
    PRIEST={{"Discipline","intellect","mana","absorb"},{"Holy","healing","mana"},
        {"Shadow","shadowDamage","spellHit"}},
    ROGUE={{"Assassination","crit","hit","poison"},{"Combat","hit","attackPower"},{"Subtlety","speed","agility"}},
    SHAMAN={{"Elemental","spellCrit","natureDamage"},{"Enhancement","hit","attackPower"},
        {"Restoration","healing","mp5"}},
    WARLOCK={{"Affliction","shadowDamage","spellHit","periodic"},{"Demonology","stamina","intellect","pet"},
        {"Destruction","fireDamage","spellCrit"}},
    WARRIOR={{"Arms","strength","crit"},{"Fury","attackPower","hit"},{"Protection","blockValue","block"}},
}
G.roles = {}
for class, trees in pairs(roster) do
    G.roles[class] = {}
    for i, tree in ipairs(trees) do G.roles[class][i] = tree[1] end
end

function G.blank(role)
    return {role=role, activity="General", goals={}, required={}, locks={}, lockKeys={}, preview={},
        query={sort="default"}}
end

-- A preview and a real copy are distinct. An empty slot can also be
-- protected. Catalog choices retain the explicitly chosen enchant.
function G.lockIdentity(s, p, slot)
    local choice = p.preview[slot]
    if type(choice) == "table" then return choice.key .. "|" .. choice.enchant end
    if choice then return choice end
    local item = s.equipped[slot]
    return item and item.key or "empty"
end

function G.casterRole(class,role)
    return class=="MAGE" or class=="WARLOCK" or class=="PRIEST" or role=="Elemental"
        or role=="Balance" or role=="Restoration" or role=="Holy"
end

-- Search ideas only seed Discover. Full equipment presets are separate.
function G.choices(class, role)
    local shortcuts, seen, ideas = {}, {}, {}
    local function add(key)
        if key and not seen[key] then
            shortcuts[#shortcuts+1], seen[key] = key, true
        end
    end
    local function idea(name, stat, activity, effect)
        local p = G.blank(role)
        p.activity = activity or "General"
        p.query.stat, p.query.effect = stat, effect
        ideas[#ideas+1] = {name=name, plan=p}
    end
    for _, tree in ipairs(roster[class] or {}) do
        if role == tree[1] then add(tree[2]) add(tree[3]) end
        if tree[4] then
            idea(tree[1].." · "..G.effects[tree[4]], nil, nil, tree[4])
        else
            local title = class == "PALADIN" and tree[1] == "Protection" and "Guardian" or tree[1]
            idea(title.." · "..G.stats[tree[2]].label, tree[2])
        end
        ideas[#ideas].plan.role = tree[1]
    end
    if G.casterRole(class,role) then
        add("spellDamage") add("spellCrit") add("spellHit") add("healing") add("mp5")
    end
    add("crit") add("speed") add("hit")
    add("spellDamage") add("spellCrit")
    idea("Windrunner", "speed", "Battlegrounds", "permanentSpeed")
    idea("Shadow Ward", "shadowResistance")
    if class == "PALADIN" or class == "WARRIOR" or class == "SHAMAN" then
        idea("Maraudon Bastion", "block", "Solo")
    end
    if class == "PALADIN" then
        idea("Avenger", "holyDamage")
        idea("Untouchable", "dodge")
    end
    return shortcuts, ideas
end

-- Resolve a fresh arrangement before touching the plan. Starting from the
-- old preview would leave a previous off hand under a two-handed weapon.
function G.prepareOutfit(s, p, c, preset)
    local nextPlan = G.copy(p)
    nextPlan.role = preset.role
    for i,slot in ipairs(G.outfitSlots) do
        local id = preset.items[i]
        local key = c.byId and c.byId[id]
        if id ~= 0 and not key then
            return nil, "Missing item #"..id..". Check Gearbrew_Catalog and the game build."
        end
        nextPlan.preview[slot] = key
        if p.locks[slot] and G.lockIdentity(s,p,slot) ~= G.lockIdentity(s,nextPlan,slot) then
            return nil, "Unlock "..G.slots[slot].." to preview this outfit."
        end
    end
    local result, reason = G.evaluate(s,nextPlan,c,{})
    if not result then return nil,reason end
    return nextPlan
end

local function member(list, key)
    for _, v in ipairs(list or {}) do if key == v then return true end end
end

function G.buildName(name)
    if type(name) ~= "string" then return end
    local trimmed = name:match("^%s*(.-)%s*$")
    if #trimmed > 0 and #trimmed <= 80 and not trimmed:find("[%c|]") then return trimmed end
end

local function validKey(key)
    return type(key) == "string" and #key > 0 and #key <= 1024
end

-- Only accept the saved intent schema. Corrupt builds stay in storage for recovery.
function G.readPlan(input, class)
    if type(input) ~= "table" or type(input.query) ~= "table" then return end
    if input.role and not member(G.roles[class], input.role) then return end
    if not member(G.activities, input.activity) then return end
    local p = G.blank(input.role)
    p.activity = input.activity
    if input.primary and not G.stats[input.primary] then return end
    p.primary = input.primary
    local q = input.query
    if q.armorType~=nil and not G.armorRank[q.armorType] then return end
    if q.situation~=nil and not G.Situations.keys[q.situation] then return end
    if q.stat and not G.stats[q.stat] or q.slot and not G.slots[q.slot]
        or q.effect and not G.effects[q.effect] then return end
    if not member({"default","stat","slot","source","quality"}, q.sort or "default") then return end
    p.query = {stat=q.stat, slot=q.slot, armorType=q.armorType, effect=q.effect, situation=q.situation, sort=q.sort or "default",
        ownedOnly=q.ownedOnly == true, allGoals=q.allGoals == true}
    if q.sources ~= nil then
        if type(q.sources) ~= "table" then return end
        p.query.sources = {}
        for kind, on in pairs(q.sources) do
            if not member(G.sources,kind) or on ~= true then return end
            p.query.sources[kind] = true
        end
    end
    for _, name in ipairs({"locks","preview","required","goals"}) do
        if type(input[name]) ~= "table" then return end
    end
    for slot, on in pairs(input.locks) do
        if not G.slots[slot] or on ~= true then return end
        p.locks[slot] = true
    end
    if input.lockKeys ~= nil then
        if type(input.lockKeys) ~= "table" then return end
        for slot, key in pairs(input.lockKeys) do
            if not p.locks[slot] or not validKey(key) then return end
            p.lockKeys[slot] = key
        end
    end
    for slot in pairs(p.locks) do
        -- A legacy plan stored only the slot. Require an explicit new lock.
        p.lockKeys[slot] = p.lockKeys[slot] or "unrecorded"
    end
    for slot, v in pairs(input.preview) do
        if not G.slots[slot] then return end
        if validKey(v) then p.preview[slot] = v
        elseif type(v) == "table" and validKey(v.key) and validKey(v.enchant) then
            p.preview[slot] = {key=v.key, enchant=v.enchant}
        else return end
    end
    for key, on in pairs(input.required) do
        if not G.effects[key] or on ~= true then return end
        p.required[key] = true
    end
    for key, goal in pairs(input.goals) do
        if not G.stats[key] or type(goal) ~= "table" then return end
        if goal.mode == "max" then p.goals[key] = {mode="max"}
        elseif goal.mode == "min" and type(goal.value) == "number"
            and goal.value >= 0 and goal.value < math.huge then
            p.goals[key] = {mode="min", value=goal.value}
        else return end
    end
    if p.primary and not p.goals[p.primary] then return end
    return p
end

function G.database(db)
    if db == nil then db = {version=1} end
    if type(db) ~= "table" or db.version ~= 1 or
       (db.plans ~= nil and type(db.plans) ~= "table") then
        return {plans={}, bank={}, readOnly=true}
    end
    db.plans = db.plans or {}
    if type(db.bank) ~= "table" then db.bank = {} end
    db.hints = db.hints == true
    return db
end

function G.buildRole(state)
    return state.p.role or state.s.spec or "General"
end

-- One character library, still stored by role. Names may be repeated
-- across roles. Listing a build never loads or validates its outfit.
function G.listBuilds(state, db)
    local active=G.buildRole(state)
    local entries={}
    local function collect(role)
        local bucket=db.plans[role]
        if type(bucket)~="table" then return end
        for name,plan in pairs(bucket) do
            if G.buildName(name)==name then
                local activity=type(plan)=="table" and plan.activity
                entries[#entries+1]={name=name,role=role,
                    activity=member(G.activities,activity) and activity or nil,
                    search=(name.." "..role):lower()}
            end
        end
    end
    collect("General")
    for _,role in ipairs(G.roles[state.s.class] or {}) do collect(role) end
    table.sort(entries,function(a,b)
        if a.role==b.role then
            if a.role==active and a.name~=b.name and (a.name==state.selectedBuild or b.name==state.selectedBuild) then
                return a.name==state.selectedBuild
            end
            return a.name<b.name
        end
        if a.role==active or b.role==active then return a.role==active end
        return a.role<b.role
    end)
    return entries
end

-- Store identities only. Unchanged slots stay separate so reopening on the
-- same gear doesn't mark every slot as a swap or block all suggestions.
local function sheetKey(item)
    if not item then return G.emptySlot end
    if item.catalogKey and not item.enchant and not item.variant then return item.catalogKey end
    local ref=item.copy and item.copy:match("/(item:%d+[%d:%-]*)$") or item.link and item.link:match("item:%d+[^|]*")
    if ref and ref:match("^item:%d+[%d:%-]*$") then return "sheet:"..ref end
    return item.key
end

local function saveOutfit(state,p)
    local gear=state.result and state.result.equipment or state.s.equipped
    if state.s.incompleteGear then return "Refresh to identify your gear before saving." end
    p.worn={}
    for slot,title in ipairs(G.slots) do
        local item=gear[slot]
        if item and item.unidentified then return "Refresh to identify "..title.." before saving." end
        -- The two-hander itself clears the other hand. Restoring it should
        -- bring back the player's shield without a second manual restore.
        local displaced=slot==17 and gear[16] and gear[16].twoHand
        if not p.preview[slot] and not displaced then
            local key=sheetKey(item)
            if not validKey(key) then return "Cannot identify "..title.."." end
            p.worn[slot]=key
        end
    end
end

local function validWorn(p,worn)
    if worn==nil then return true end -- Original builds stored only explicit choices.
    if type(worn)~="table" then return false end
    for slot,key in pairs(worn) do
        if not G.slots[slot] or not validKey(key) or p.preview[slot] then return false end
    end
    return true
end

local function restoreOutfit(state,p,worn)
    if not validWorn(p,worn) then return false end
    for slot,key in pairs(worn or {}) do
        -- A changed physical lock still needs the player's review.
        if not p.locks[slot] and key~=sheetKey(state.s.equipped[slot]) then
            p.preview[slot]=key
        end
    end
    return true
end

-- Local saves can contain a full item string even after the copy has left
-- the bags. Reading its identity must never request data from the client.
function G.localItemRef(key)
    return key:match("^sheet:(item:%d+[%d:%-]*)$") or key:match("^owned:.+/(item:%d+[%d:%-]*)$")
        or key:match("^(item:%d+[%d:%-]*)$")
end

local function savedKeys(state,slot,choice)
    local key=type(choice)=="table" and choice.key or choice
    if not key or key==G.emptySlot then return end
    local enchant=type(choice)=="table" and choice.enchant or nil
    local item=G.resolve(state.c,state.s,key)
    if item then return G.Wishlist.key(item),enchant or item.enchant end
    local ref=G.localItemRef(key)
    local id=ref and (ref:match("^item:([1-9]%d*):") or ref:match("^item:([1-9]%d*)$"))
        or key:match("^shared:([1-9]%d*)$")
        or key:match("^shared:([1-9]%d*)~%-?[1-9]%d*$")
    if not id or #id>8 then return end
    local effect=ref and ref:match("^item:%d+:([1-9]%d*)")
    if effect and not enchant then
        enchant="enchant:"..effect
        local specific=enchant..":"..slot
        if state.c.items and state.c.items[specific] then enchant=specific end
    end
    return "item:"..id,enchant
end

-- Keep a long, unbroken build name from widening the native tooltip.
local function shortName(name)
    if #name<=24 then return name end
    local count=0
    for pos in name:gmatch("()[^\128-\191]") do
        count=count+1
        if count==25 then return name:sub(1,pos-1).."…" end
    end
    return name
end

-- Index once per library change. A pair of matching rings counts as one
-- build, even when the saved and currently owned copies differ.
function G.savedItemIndex(state,db)
    local index={}
    for _,entry in ipairs(G.listBuilds(state,db)) do
        local saved=db.plans[entry.role][entry.name]
        local plan=G.readPlan(saved,state.s.class)
        if plan and (not plan.role or plan.role==entry.role) and validWorn(plan,saved.worn) then
            local seen={}
            local label=shortName(entry.name).." ("..entry.role..")"
            local function add(key)
                if not key or seen[key] then return end
                seen[key]=true
                local match=index[key]
                if not match then index[key]={label=label,count=1}
                else match.count=match.count+1 end
            end
            for slot in ipairs(G.slots) do
                local choice=plan.preview[slot] or saved.worn and saved.worn[slot]
                local key,enchant=savedKeys(state,slot,choice)
                add(key)
                add(enchant)
            end
        end
    end
    return index
end

-- The target is the whole resolved preview, including retained pieces.
-- With no changes there is only the live sheet.
function G.targetItemIndex(state)
    if not state.result or not next(state.p.preview) then return end
    local index={}
    for _,piece in pairs(state.result.equipment) do
        local key=G.Wishlist.key(piece)
        if key then index[key]=true end
        if piece.enchant then index[piece.enchant]=true end
    end
    return index
end

function G.editBuild(state, db, action, a, b)
    local active=G.buildRole(state)
    local entry=type(a)=="table" and a
    local role=entry and entry.role or active
    local name=G.buildName(entry and entry.name or a)
    if role~=active and (action=="save" or role~="General" and not member(G.roles[state.s.class],role)) then
        return "Choose a build for this character."
    end
    local bucket=db.plans[role]
    if db.readOnly or bucket~=nil and type(bucket)~="table" then
        return "Incompatible settings. Saved data was preserved."
    end
    bucket=bucket or {}
    if not name then return "Enter a name without formatting (1–80 bytes)." end
    if action ~= "save" and not bucket[name] then return "Choose an existing build." end
    if action == "save" then
        if bucket[name] and state.selectedBuild ~= name then return "Load this build before updating it." end
        local saved = G.readPlan(state.p,state.s.class)
        if not saved then return "Invalid selections. Check goals and filters." end
        local why=saveOutfit(state,saved)
        if why then return why end
        db.plans[role]=bucket
        bucket[name] = saved
    elseif action == "load" then
        local saved = G.readPlan(bucket[name],state.s.class)
        if not saved or saved.role and saved.role~=role or not restoreOutfit(state,saved,bucket[name].worn) then
            return "Cannot load this build. Original saved data preserved."
        end
        if role~="General" then saved.role=role end
        state.p = saved
    elseif action == "rename" then
        local new = G.buildName(b)
        if not new or bucket[new] then return "Enter a new, unused name." end
        bucket[new], bucket[name] = bucket[name], nil
        if active==role and state.selectedBuild == name then state.selectedBuild = new end
        return
    elseif action == "delete" then
        bucket[name] = nil
        if active==role and state.selectedBuild == name then state.selectedBuild = nil end
        return
    end
    state.selectedBuild = name
end
