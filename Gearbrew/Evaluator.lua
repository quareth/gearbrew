-- Gearbrew • C2, R1–R8, I5–I9. No client reads. The snapshot is the
-- authority for current totals, training and verified unit conversions.
local _, G = ...
local empty = {}
local armor = {Cloth=1, Leather=2, Mail=3, Plate=4}
local ceiling = {
    MAGE=1, PRIEST=1, WARLOCK=1, ROGUE=2, DRUID=2,
    HUNTER=3, SHAMAN=3, WARRIOR=4, PALADIN=4
}

-- Class training possibilities for Forever weapons (see docs/client.md).
-- The active character's learned skill or explicit equip permission wins.
local weaponClasses = {
    Axes="WARRIOR PALADIN HUNTER ROGUE SHAMAN",
    ["Two-Handed Axes"]="WARRIOR PALADIN HUNTER SHAMAN",
    Swords="WARRIOR PALADIN HUNTER ROGUE MAGE WARLOCK",
    ["Two-Handed Swords"]="WARRIOR PALADIN HUNTER",
    Maces="WARRIOR PALADIN ROGUE PRIEST DRUID SHAMAN",
    ["Two-Handed Maces"]="WARRIOR PALADIN DRUID SHAMAN",
    ["Fist Weapons"]="WARRIOR HUNTER ROGUE DRUID SHAMAN",
    Polearms="WARRIOR PALADIN HUNTER DRUID",
    Staves="WARRIOR HUNTER PRIEST SHAMAN MAGE WARLOCK DRUID",
    Daggers="WARRIOR HUNTER ROGUE PRIEST SHAMAN MAGE WARLOCK DRUID",
    Wands="PRIEST MAGE WARLOCK",
    Bows="WARRIOR HUNTER ROGUE", Guns="WARRIOR HUNTER ROGUE",
    Crossbows="WARRIOR HUNTER ROGUE", Thrown="WARRIOR ROGUE"
}

local function allowed(token, only, list)
    if not only and not list then return true end
    if not token then return nil end
    if only and token ~= only then return false end
    return not list or list[token] == true
end

-- Three answers: usable, forbidden, or unconfirmed / unmet prerequisite.
-- Spec, customary gear, and the player's choice of activity never gate wear.
function G.eligible(s, item)
    if not item then return nil, "Item unavailable" end
    if item.unreleased or item.available == false then return false, "Unavailable on this build" end
    if item.boundElsewhere then return false, "Bound to another character" end
    if s.level and s.level ~= 60 then return false, "Requires a level 60 character" end
    if item.level and item.level > 60 then return false, "Item level requirement exceeds 60" end
    local class = allowed(s.class, item.class, item.classes)
    local race = allowed(s.race, item.race, item.races)
    local faction = allowed(s.faction, item.faction)
    -- Confirmed exclusions take precedence over unknown information.
    if class == false then return false, "Class restriction" end
    if race == false then return false, "Race restriction" end
    if faction == false then return false, "Faction restriction" end
    local learned = s.proficiencies or empty
    local kind = item.armorType
    if armor[kind] then
        if not ceiling[s.class] then return nil, "Armor proficiency unknown" end
        if armor[kind] > ceiling[s.class] then return false, "Cannot wear "..kind end
        if learned[kind] == false then return nil, "Requires "..kind.." training" end
        if s.build and (kind == "Plate" or kind == "Mail") and not learned[kind]
            and item.usable == nil and item.owned ~= "equipped" then
            return nil, "Check "..kind.." training"
        end
    end
    if item.shield or item.kind == "enchant" and item.requiresShield then
        if s.class ~= "PALADIN" and s.class ~= "WARRIOR" and s.class ~= "SHAMAN" then
            return false, "Cannot equip shields"
        end
        if learned.Shields == false then return nil, "Check shield proficiency" end
    end
    if not class or not race or not faction then return nil, "Character requirements unknown" end
    if item.proficiency and not learned[item.proficiency] and item.owned ~= "equipped"
        and item.usable ~= true then
        local classes = weaponClasses[item.proficiency]
        if classes and s.class and not classes:find(s.class,1,true) then
            return false, "Cannot learn "..item.proficiency
        end
        return nil, "Check proficiency: "..item.proficiency
    end
    if (item.requiresDualWield or (item.slot == 17 and item.requiresWeapon)) and not s.dualWield then
        return nil, "Requires dual wield"
    end
    if item.profession then
        local rank = (s.professions or empty)[item.profession]
        if not rank or rank == 0 then return nil, "Requires "..item.profession.." to equip" end
        if item.professionRank and (type(rank) ~= "number" or rank < item.professionRank) then
            return nil, "Requires "..item.profession.." "..item.professionRank
        end
    end
    if item.routeFaction and s.faction ~= item.routeFaction and not item.owned then
        return nil, "Known source requires "..item.routeFaction
    end
    if item.prerequisite and not (item.owned == "equipped" or item.owned == "bags" or item.owned == "bank") then
        return nil, item.prerequisite
    end
    if item.usable == false then return false, "Cannot equip this item" end
    if item.eligibilityUnknown then return nil, "Equip requirements unverified" end
    return true
end

local function interchangeable(item)
    return item.eitherHand or (item.kind == "enchant" and item.slot == 16 and not item.requiresTwoHand)
end

local function canPlace(s, item, slot)
    if item.twoHand then return slot == 16 end
    local index = item.slot
    if index == 11 or index == 12 then return slot == 11 or slot == 12 end
    if index == 13 or index == 14 then return slot == 13 or slot == 14 end
    if interchangeable(item) then return slot == 16 or (slot == 17 and s.dualWield) end
    return slot == index
end

-- Shared read-only choices. Browsing a slot can visit hundreds of items.
local single, rings, trinkets, hands = {},{11,12},{13,14},{16,17}
for i=1,19 do single[i]={i} end
function G.positions(s, item, requested)
    local slot = item.slot
    local choices = single[slot] or empty
    if slot == 11 or slot == 12 then choices = rings
    elseif slot == 13 or slot == 14 then choices = trinkets
    elseif interchangeable(item) and s.dualWield and not item.twoHand then choices = hands end
    if not requested then return choices end
    if choices[1]==requested or choices[2]==requested then return single[requested] end
    return empty
end

local function baseKey(choice)
    if type(choice) == "table" then return choice.key end
    return choice
end

-- An enchant needs the exact underlying piece. Persist both identities so
-- reloading a plan after a gear change never enchants a different item.
function G.mergePreview(c, s, preview, changes, locks)
    local merged = {}
    for slot, v in pairs(preview or empty) do merged[slot] = v end
    for slot, v in pairs(changes or empty) do
        local item = type(v) == "string" and G.resolve(c,s,v)
        if item and item.kind == "enchant" then
            local key = baseKey(merged[slot]) or (s.equipped[slot] or empty).key
            merged[slot] = {key=key, enchant=v}
        else
            merged[slot] = v
            -- A manual two-hander replaces an outfit's off hand too. Keep
            -- explicit pairs and locked pieces for the evaluator to reject.
            if slot == 16 and item and item.twoHand and locks and not locks[17]
                and not changes[17] then merged[17] = nil end
        end
    end
    return merged
end

local function equip(s, c, slot, choice)
    local key = baseKey(choice)
    local item = key and G.resolve(c,s,key)
    local enchant = type(choice) == "table" and choice.enchant
    if item and item.kind == "enchant" then
        enchant, item, key = key, s.equipped[slot], nil
    end
    if not item and not key and enchant then return nil, "Choose an item to enchant first" end
    if not item then return nil, "Unavailable item in "..(G.slots[slot] or "preview") end
    if item.kind == "enchant" or not canPlace(s,item,slot) then return nil, "Wrong slot" end
    if item ~= s.equipped[slot] then
        local ok, reason = G.eligible(s,item)
        if not ok then return nil, reason end
    end
    if not enchant then return item end
    local effect = G.resolve(c,s,enchant)
    if not effect or effect.kind ~= "enchant" or not canPlace(s,effect,slot) then
        return nil, "Incompatible or missing enchant"
    end
    local ok, reason = G.eligible(s,effect)
    if not ok then return nil, reason end
    if effect.requiresShield and not item.shield then return nil, "Requires a shield" end
    if effect.requiresRanged and (slot ~= 18 or item.relic or not (item.rangedWeapon or item.proficiency)) then
        return nil, "Requires a ranged weapon"
    end
    if effect.requiresTwoHand and not item.twoHand then return nil, "Requires a two-handed weapon" end
    if effect.requiresOneHand and item.twoHand then return nil, "Requires a one-handed weapon" end
    if slot == 17 and (effect.slot == 16 or effect.requiresWeapon or effect.requiresOneHand)
        and not (item.requiresDualWield or item.requiresWeapon or item.eitherHand) then
        return nil, "Requires an off-hand weapon"
    end
    if enchant == item.enchant then return item end
    if item.includesEnchant then return nil, "Cannot separate existing enchant" end
    local enchanted = {}
    for k,v in pairs(item) do enchanted[k] = v end
    enchanted.enchant = enchant
    return enchanted
end

local function interacts(item)
    return item.set or item.enchant or item.speedMeaning or item.listedSpeed or item.conditionals or item.requiresShield
        or item.stackGroups or item.effects and next(item.effects)
end

-- Reuse the copy check for unchanged slots within one page or shortlist.
-- Unique groups, set members and linked or conditional equipment still go
-- through the ordinary interaction checks on every proposed change.
function G.batch(s)
    local batch = {plain={},copies={}}
    for slot, item in pairs(s.equipped) do
        local copy = item.copy or (item.owned and item.key)
        if copy then
            if batch.copies[copy] then return nil end
            batch.copies[copy] = slot
        end
        if slot ~= 16 and slot ~= 17 and not item.unique and not interacts(item) then
            batch.plain[slot] = item
        end
    end
    return batch
end

local function assemble(s, p, c, changes, r, batch)
    local locks, preview = p.locks or empty, p.preview or empty
    local selected = preview
    if next(changes) then
        selected = next(preview) and G.mergePreview(c,s,preview,changes,p.tryOn and locks) or changes
    end
    for slot in pairs(selected) do
        if not G.slots[slot] then return nil, "Invalid slot" end
    end
    for slot, key in pairs(p.lockKeys or empty) do
        if locks[slot] and G.lockIdentity(s,p,slot) ~= key then
            return nil, "Locked piece changed in "..G.slots[slot]..". Unlock to review."
        end
    end
    local unique, limits, copies
    local affected, hasSets = {}, false
    local plain = batch and batch.plain or empty
    for slot = 1,19 do
        if plain[slot] and not selected[slot] then
            r.equipment[slot] = plain[slot]
        else
            local old = s.equipped[slot]
            local item = old
            if selected[slot] then
                if changes[slot] and locks[slot] then return nil, "Slot locked: "..G.slots[slot] end
                if selected[slot]==G.emptySlot then item=nil
                else
                    local candidate, reason = equip(s,c,slot,selected[slot])
                    if not candidate then return nil, reason end
                    item = candidate
                    -- An imported catalog choice can already be worn here.
                    -- Preserve the observed stats when the exact base and
                    -- permanent enchant agree. Never merge physical copies.
                    if old and old.id and old.id==item.id and old.enchant==item.enchant
                        and not item.copy and not item.owned and not old.unidentified
                        and old.variant==false and not item.variant
                        and (c.items[item.key] or s.shared and s.shared[item.key]) then
                        item=old
                    end
                end
            end
            local main = r.equipment[16]
            if slot == 17 and main and main.twoHand and item then
                if locks[17] then return nil, "Two-handed weapon would displace the locked off hand" end
                if selected[17] then return nil, "A two-handed weapon needs both hands" end
                r.reasons[#r.reasons+1] = "Two-handed weapon displaces "..(item.name or "the off hand")
                item = nil
            end
            if item then
                local uniqueKey = item.unique == true and (item.id or item.key) or item.unique
                local copy = item.copy or (item.owned and item.key)
                if uniqueKey then
                    if not unique then unique,limits = {},{} end
                    local count = (unique[uniqueKey] or 0) + 1
                    local limit = math.min(limits[uniqueKey] or math.huge, item.uniqueLimit or 1)
                    if count > limit then return nil, "Unique equipment conflict" end
                    unique[uniqueKey], limits[uniqueKey] = count, limit
                end
                if copy then
                    if not copies then copies = {} end
                    local other = batch and batch.copies[copy]
                    if copies[copy] or (other and plain[other] and not selected[other]) then
                        return nil, "Cannot equip one copy twice"
                    end
                    copies[copy] = true
                end
                r.equipment[slot] = item
            end
            -- Only the changed slots and sources capable of interacting with
            -- them need comparison. Still retain every equipped effect label.
            if item ~= old or item and interacts(item) then
                affected[#affected+1] = slot
                if item and item.set or old and old.set then hasSets = true end
            end
        end
    end
    return affected,nil,hasSets
end

local function add(totals, key, value)
    totals[key] = (totals[key] or 0) + value
end

-- Only a documented highest-only group is combined here. Unverified rules
-- travel as unknowns, never as additive bonuses. Rank independently by stat.
local function contribution(ctx, key, value, group)
    if group then
        ctx.highest = ctx.highest or {}
        local groups = ctx.highest[key]
        if not groups then groups = {}; ctx.highest[key] = groups end
        local old = groups[group]
        if old then
            if ctx.after then
                local reasons = ctx.result.reasons
                reasons[#reasons+1] = group.." does not stack ("..key..")"
            end
            if old >= value then return 0 end
        end
        groups[group] = value
        value = value - (old or 0)
    end
    add(ctx.stats, key, value)
    return value
end

-- A rating on an item can be printed alongside the equivalent percentage.
-- In that case apply only the percentage. Other raw changes are combined
-- before conversion, so an equal replacement needs no guessed coefficient.
local generic = {
    critRating={"rangedCritRating","spellCritRating"},
    hitRating={"offHandHitRating","rangedHitRating","spellHitRating"},
    hasteRating={"rangedHasteRating","spellHasteRating"},
    expertiseRating={"offHandExpertiseRating","rangedExpertiseRating"}
}
G.ratingAliases = generic

local function recordRating(ctx, rating, amount, stats)
    local stat = rating:sub(1,-7)
    if stats and stats[stat] ~= nil then return end
    if not ctx.ratings then ctx.ratings = {} end
    add(ctx.ratings, rating, amount)
end

local function uncertain(r, item, key)
    r.unknown[key] = true
    if key=="speed" and not (item.speedMeaning=="permanentOnFoot" and item.stats and item.stats.speed) then
        r.speedConflict = true
    end
    if key:sub(-6) ~= "Rating" then return end
    r.unknown[key:sub(1,-7)] = true
    if generic[key] and not item.attackTypeSpecific then
        for _, rating in ipairs(generic[key]) do
            r.unknown[rating], r.unknown[rating:sub(1,-7)] = true,true
        end
    end
end

local function numeric(ctx, item, key, value, group)
    value = contribution(ctx, key, value, group)
    if key:sub(-6) ~= "Rating" then return end
    recordRating(ctx,key,value,item.stats)
    if generic[key] and not item.attackTypeSpecific then
        for _,rating in ipairs(generic[key]) do
            if not (item.stats and item.stats[rating]) then
                contribution(ctx,rating,value)
                recordRating(ctx,rating,value,item.stats)
            end
        end
    end
end

local function condition(ctx, entry)
    if entry.activity then
        if not ctx.activity then return nil end
        if ctx.activity ~= entry.activity then return false end
    end
    if entry.kind == "activity" then return entry.activity ~= nil end
    if entry.kind == "equip" or entry.kind == "permanent" then return true end
    if entry.kind == "shield" then return ctx.shield end
    if entry.kind == "talent" then
        if not ctx.s.talents then return nil end
        return (ctx.s.talents[entry.talent] or 0) >= (entry.rank or 1)
    end
    if entry.kind == "race" then
        if not ctx.s.race then return nil end
        return ctx.s.race == entry.race
    end
    return false -- burst, proc, mount, buff, form, etc.
end

local function conditionText(entry)
    local stat = G.stats[entry.stat]
    local label = entry.label or G.effects[entry.effect] or entry.effect or
        (stat and stat.label) or entry.stat or "Effect"
    local text = label.." · "..(entry.activity or entry.kind)
    if entry.value then text = text.." "..entry.value..(stat and stat.unit or "") end
    if entry.duration and not entry.label then text = text.." · "..entry.duration.."s" end
    if entry.cooldown then text = text.." · "..entry.cooldown.."s cooldown" end
    if entry.verified ~= true then text = text.." (unverified)" end
    return text
end

local function conditionalEffect(item, key)
    if item.conditionals then
        for _,entry in ipairs(item.conditionals) do
            if entry.effect == key then return true end
        end
    end
end

-- Keep the source of uncertainty separate from a missing item. An
-- unverified interaction can still leave readable item-to-item differences.
local function incomplete(r,slot,reason,missing)
    r.unresolved = true
    if not r.issue or (missing and not r.missingStats) then
        r.issue = G.slots[slot].." "..reason
    end
    if missing then r.missingStats = true end
end

local function apply(ctx, item, changed)
    if item.requiresShield and not ctx.shield then return end
    local r = ctx.result
    if changed then
        if item.unresolved then
            local missing = not next(item.stats or empty) and not item.statsRead
            local reason = missing and "stats unavailable. Refresh after the item loads."
                or item.issue or "item effects unverified."
            incomplete(r,ctx.slot,reason,missing)
        end
        for key, flag in pairs(item.unknown or empty) do
            if flag then uncertain(r,item,key) end
        end
    end
    -- For printed passive speed bonuses with unverified stacking, model
    -- the strongest source in each outfit separately. Never let the model
    -- enter verified numeric contributions, goals or recommendation ranks.
    local listed = item.speedMeaning=="permanentOnFoot" and item.unknown and item.unknown.speed
        and not (item.stackGroups and item.stackGroups.speed) and item.stats and item.stats.speed
    listed = listed or item.listedSpeed
    if listed then
        ctx.fastest = math.max(ctx.fastest or 0,listed)
        if changed then r.modeledSpeed = true end
    end
    -- Unchanged flat stats cancel out. Participating stacking groups must
    -- still compete with a new source, even in an untouched slot.
    if changed or item.stackGroups then
        for key, value in pairs(item.stats or empty) do
            if key~="speed" or not listed then
                numeric(ctx, item, key, value, item.stackGroups and item.stackGroups[key])
            end
        end
    end
    if ctx.after and item.effects then
        for key, active in pairs(item.effects) do
            if active == true and not (item.unknown or empty)[key] and not conditionalEffect(item,key) then
                r.effects[key] = true
            end
        end
    end
    if not item.conditionals then return end
    for _,entry in ipairs(item.conditionals) do
        if ctx.after then r.conditions[#r.conditions+1] = conditionText(entry) end
        local active = condition(ctx, entry)
        local permanent = not entry.duration and not entry.zone and not entry.form
            and entry.permanent ~= false and (entry.stat ~= "speed" or not entry.activity)
        -- A known trigger can satisfy a requested effect without contributing
        -- its temporary amount to the permanent total.
        local context = entry.kind == "activity" or entry.kind == "shield"
            or entry.kind == "talent" or entry.kind == "race"
        if ctx.after and entry.effect and (active or not context) then
            if entry.verified == true and not (item.unknown or empty)[entry.effect]
                and (not entry.activity or entry.activity == ctx.activity) then
                r.effects[entry.effect] = true
            end
        end
        if active ~= false and permanent then
            if active and entry.verified == true then
                if entry.stat and entry.value then
                    numeric(ctx,entry,entry.stat,entry.value,entry.stackGroup)
                elseif entry.stat and changed then
                    uncertain(r,entry,entry.stat)
                end
            elseif entry.stat and (changed or (ctx.shieldChanged and entry.kind == "shield")
                or (entry.activity and ctx.activity ~= ctx.otherActivity)) then
                uncertain(r,entry,entry.stat)
            end
        end
    end
end

-- A second copy of the same ring is legal unless unique, but it does not
-- establish a second distinct set member. Keep both bounds so an ambiguous
-- threshold cannot be used as proof of a gain or loss.
local function countSets(gear)
    local counts = {}
    for _,item in pairs(gear) do
        if item.set then
            local member = item.setMember or item.id or item.key or item
            local id = item.set
            local info = counts[id]
            if not info then
                info = {distinct=0,total=0,seen={}}
                counts[id] = info
            end
            info.total = info.total + 1
            if not info.seen[member] then
                info.seen[member] = true
                info.distinct = info.distinct + 1
            end
        end
    end
    return counts
end

local function setActive(counts, id, bonus, shield)
    if bonus.requiresShield and not shield then return false end
    local info = counts[id]
    if not info or info.total < bonus.count then return false end
    if info.distinct >= bonus.count then return true end
    return nil
end

local function collect(s,p,c,r,gear,other,counts,otherCounts,after,affected)
    -- A single flat replacement already has its complete contribution.
    -- Read the immutable stats directly, leaving conversions, uncertainty
    -- and all interactions to the same paths as multi-slot comparisons.
    if #affected==1 then
        local slot = affected[1]
        local item = gear[slot]
        if not item then return empty,nil,0 end
        if item~=other[slot] and not interacts(item) and not item.unresolved and not next(item.unknown or empty) then
            local flat = true
            for key in pairs(item.stats or empty) do
                if key:sub(-6)=="Rating" then flat=false break end
            end
            if flat then return item.stats or empty,nil,0 end
        end
    end
    local shield = (gear[17] or empty).shield == true
    local otherShield = (other[17] or empty).shield == true
    local shieldChanged = shield ~= otherShield
    local current, planned = s.activity, p.activity or "General"
    if not s.build and not current then current = "General" end
    local ctx = {s=s,after=after,result=r,stats={},
        shield=shield,shieldChanged=shieldChanged,activity=current,otherActivity=planned}
    if after then ctx.activity,ctx.otherActivity = planned,current end
    local seen = counts and {}
    for i=1,#affected do
        local slot = affected[i]
        local item = gear[slot]
        if item then
            ctx.slot = slot
            local changed = item ~= other[slot]
            apply(ctx,item,changed or (item.requiresShield and shieldChanged))
            if item.enchant and not item.includesEnchant then
                local ench = G.resolve(c,s,item.enchant)
                if ench then
                    apply(ctx,ench,changed or (ench.requiresShield and shieldChanged))
                elseif changed then
                    incomplete(r,slot,"enchant unverified.")
                end
            end
            local id = item.set
            if id and not seen[id] then
                local bonuses = c.sets and c.sets[id]
                local distinct = counts[id].distinct
                if not bonuses and distinct ~= (otherCounts[id] or empty).distinct then
                    incomplete(r,slot,"set bonus unverified.")
                end
                for _,bonus in ipairs(bonuses or empty) do
                    local active = setActive(counts,id,bonus,shield)
                    local otherActive = setActive(otherCounts,id,bonus,otherShield)
                    if active == nil then
                        if otherActive ~= nil then
                            if bonus.stats and bonus.stats.speed then r.speedConflict=true end
                            incomplete(r,slot,"set bonus unverified (duplicate member).")
                            r.reasons[#r.reasons+1] = "Duplicate set member: "..(bonus.name or id)
                        end
                    elseif active then
                        local flipped = otherActive == false
                        if flipped then
                            local name = bonus.name or (id.." ("..bonus.count.." pieces)")
                            local list = after and r.gained or r.lost
                            list[#list+1] = name
                            r.reasons[#r.reasons+1] = (after and "Gain: " or "Lose: ")..name
                        end
                        apply(ctx,bonus,flipped)
                    elseif after and distinct < bonus.count then
                        r.conditions[#r.conditions+1] = (bonus.name or id).." · "..distinct.."/"..bonus.count.." pieces"
                    end
                end
                seen[id] = true -- apply each set once
            end
        end
    end
    return ctx.stats,ctx.ratings,ctx.fastest or 0
end

-- Missing conversions cannot be treated as a zero change in a related
-- sheet value. Keep the direct, independently readable item stat instead.
local derived = {
    agility={"crit","rangedCrit","attackPower","rangedPower","armor","dodge"},
    strength={"attackPower","blockValue"},
    intellect={"spellCrit","mana","mp5"},
    stamina={"health"},
    spirit={"mp5","hp5"},
    defense={"block","dodge","parry"}
}
G.derived = derived

local function withholdConversions(r,forSheet)
    for key, targets in pairs(derived) do
        if r.unknown[key] or (r.delta[key] and r.delta[key] ~= 0) then
            for _,target in ipairs(targets) do
                if forSheet and not r.unknown[target] then
                    r.direct = r.direct or {}
                    r.direct[target] = r.delta[target] or 0
                end
                r.unknown[target] = true
            end
        end
    end
end

-- Camelot displays the minimum of the six schools on its general damage
-- line. A change to just the lowest school can change that minimum.
local schools = {"arcaneDamage","fireDamage","frostDamage","holyDamage","natureDamage","shadowDamage"}
local function spellBonuses(s,r)
    local d,u = r.delta,r.unknown
    if not (d.spellDamage or d.arcaneDamage or d.fireDamage or d.frostDamage or d.holyDamage
        or d.natureDamage or d.shadowDamage or u.spellDamage or u.arcaneDamage or u.fireDamage
        or u.frostDamage or u.holyDamage or u.natureDamage or u.shadowDamage) then return end
    local general = r.delta.spellDamage or 0
    local minimum,complete,specific = nil,true,false
    for _, key in ipairs(schools) do
        if r.unknown.spellDamage then r.unknown[key] = true end
        if r.unknown[key] or (r.delta[key] or 0) ~= 0 then specific = true end
        if general ~= 0 then add(r.delta,key,general) end
        if s.stats[key] and not r.unknown[key] then
            local value = s.stats[key] + (r.delta[key] or 0)
            if not minimum or value < minimum then minimum = value end
        else complete = false end
    end
    if specific and s.stats.spellDamage then
        if complete then r.delta.spellDamage = minimum - s.stats.spellDamage
        else r.unknown.spellDamage = true end
    end
end

local function convertRatings(s,r,before,after)
    if not before and not after then return end
    local net = after or {}
    for rating, value in pairs(before or empty) do add(net,rating,-value) end
    for rating, value in pairs(net) do
        if value ~= 0 then
            local conversion = s.conversions and s.conversions[rating]
            local target = rating:sub(1,-7)
            if conversion and conversion.stat == target and type(conversion.perPoint) == "number"
                and conversion.perPoint > 0 and conversion.perPoint < math.huge and not r.unknown[rating] then
                add(r.delta,target,value * conversion.perPoint)
            else
                r.unknown[target] = true
            end
        end
    end
end

-- Shared presentation values for Equipment, Discover and Plan. The live
-- ground rate is usable at rest, independently of permanent verification.
function G.displayStat(s,r,key)
    -- On a new build the native sheet can still report equipped values.
    -- Never turn those readings into projected totals or goal matches.
    if s.compatible==false then return s.stats[key] end
    local current = not (s.unknown and s.unknown[key]) and s.stats[key] or nil
    if key=="speed" and s.movement then
        current = current or s.movement.observed
    end
    if not r then return current end
    if key=="speed" and current and r.groundDelta then
        local delta=r.groundDelta
        return current,current+delta,delta,delta~=0 or r.modeledSpeed or r.unresolved
    end
    if r.unknown[key] then return current end
    return current,r.totals[key],r.delta[key],r.provisional and r.totals[key]~=nil and r.delta[key]~=0
end

function G.evaluate(s,p,c,changes,batch,forSheet,rankStats)
    local r = {
        equipment={}, reasons={}, gained={}, lost={}, effects={}, conditions={},
        delta={}, totals={}, gaps={}, missing={}, unknown={}, full=true
    }
    local affected,reason,hasSets = assemble(s,p,c,changes or empty,r,batch)
    if not affected then return nil,reason end

    -- Both sets use identical rules. Apply only their difference to the
    -- character sheet, which already contains existing talent/racial effects.
    local oldSets, newSets
    if hasSets then
        oldSets = batch and batch.oldSets or countSets(s.equipped)
        if batch then batch.oldSets = oldSets end
        newSets = countSets(r.equipment)
    end
    local before, oldRatings, oldSpeed = collect(s,p,c,r,s.equipped,r.equipment,oldSets,newSets,false,affected)
    local after, newRatings, newSpeed = collect(s,p,c,r,r.equipment,s.equipped,newSets,oldSets,true,affected)
    for key,v in pairs(before) do r.delta[key] = -v end
    for key,v in pairs(after) do add(r.delta,key,v) end
    for key,v in pairs(s.unknown or empty) do
        if v then r.unknown[key] = true end
    end
    convertRatings(s,r,oldRatings,newRatings)
    spellBonuses(s,r)
    if s.build then
        withholdConversions(r,forSheet)
        -- Equipping or removing a shield changes whether the character can
        -- block. An observed chance or value cannot be carried across it.
        local wasShield = (s.equipped[17] or empty).shield == true
        if wasShield ~= ((r.equipment[17] or empty).shield == true) then
            r.unknown.block, r.unknown.blockValue = true,true
        end
    end
    if s.compatible == false then
        r.unresolved, r.full = true, false
        r.reasons[#r.reasons+1] = "Unverified client build"
    end
    -- Net change from the observed rate, including displaced enchants and
    -- thresholds. Preserve the player's non-gear modifiers in the baseline.
    if (r.unknown.speed or r.unresolved) and s.compatible~=false and not r.missingStats
        and not r.speedConflict then
        local observed = G.displayStat(s,nil,"speed")
        local delta = (r.delta.speed or 0) + newSpeed - oldSpeed
        if observed and (delta==0 or (observed>0 and not (s.movement and s.movement.offFoot)))
            and observed+delta>=0 then
            r.groundDelta = delta
        end
    end
    if r.unresolved then
        r.full = false
        r.reasons[#r.reasons+1] = r.issue or "Unknown item, enchant or set contribution"
        -- Only the active Equipment view can use these provisional totals.
        -- Save them before the strict comparison rejects the outfit. Never
        -- guess a missing item's stats, a disputed value or permanent speed.
        if forSheet and s.compatible~=false and not r.missingStats then
            r.estimate = {}
            for key,value in pairs(s.stats) do
                if key~="speed" and not r.unknown[key] then
                    r.estimate[key] = value + (r.delta[key] or 0)
                end
            end
        end
        for key in pairs(r.delta) do r.unknown[key] = true end
    end
    for key,value in pairs(rankStats or s.stats) do
        if r.unresolved then r.unknown[key] = true end
        if not r.unknown[key] then
            r.delta[key] = r.delta[key] or 0
            r.totals[key] = value + r.delta[key]
        end
    end
    for key, goal in pairs(p.goals or empty) do
        local total = r.totals[key]
        if total == nil then
            r.unknown[key], r.full = true, false
        elseif goal.mode == "min" then
            local gap = math.max(0, goal.value-total)
            r.gaps[key] = gap
            if gap > 0 then r.full = false end
        end
    end
    for key, required in pairs(p.required or empty) do
        if required and not r.effects[key] then r.missing[key], r.full = true,false end
    end
    for key in pairs(r.unknown) do r.delta[key] = nil end
    -- Preserve useful numbers and ranking on patch day without certifying a
    -- saved item effect or a hypothetical outfit against unreviewed rules.
    if s.unreviewed and (next(changes or empty) or next(p.preview or empty) or next(p.required or empty)) then
        r.provisional,r.estimatedMatch,r.full=true,r.full,false
    end
    return r
end
