local _, G = ...
local Client = {}
G.Client = Client

-- Build numbers choose data, not whether the planner runs. Use the newest
-- applicable snapshot, or the original one for an earlier 1.60 client.
function Client.catalogBuild(build,version,catalog)
    if type(version)~="string" or type(build)~="string" or not build:match("^[1-9]%d*$") then return end
    local patch=tonumber(version:match("^1%.60%.(%d+)$"))
    if not patch then return end
    local newer=patch>1 or patch==1 and tonumber(build)>=71542
    local revision=catalog and catalog.dataBuild or (newer and "71542" or "71427")
    return revision, version~="1.60.1" or build~=revision
end

-- Camelot 1.60.1 UI export 28a0b34. Register unit events for "player" only.
Client.events = {
    "PLAYER_ENTERING_WORLD", "PLAYER_LEVEL_UP", "PLAYER_EQUIPMENT_CHANGED", "COMBAT_RATING_UPDATE",
    "PLAYER_TALENT_UPDATE", "ACTIVE_TALENT_GROUP_CHANGED", "TRAIT_CONFIG_UPDATED",
    "SKILL_LINES_CHANGED", "SPELL_POWER_CHANGED", "UNIT_STATS", "UNIT_RESISTANCES",
    "UNIT_ATTACK_POWER", "UNIT_RANGED_ATTACK_POWER", "UNIT_MAXHEALTH", "UNIT_MAXPOWER",
    "UNIT_DAMAGE", "UNIT_RANGEDDAMAGE", "UNIT_ATTACK_SPEED", "UNIT_DISPLAYPOWER",
    "BAG_UPDATE_DELAYED", "BANKFRAME_OPENED", "BANKFRAME_CLOSED",
    "BANK_TABS_CHANGED", "PLAYERBANKSLOTS_CHANGED", "WEAPON_ENCHANT_CHANGED",
    "SPEED_UPDATE", "ZONE_CHANGED_NEW_AREA", "PLAYER_MOUNT_DISPLAY_CHANGED", "UPDATE_SHAPESHIFT_FORM",
}

local restricted = "Paused while player information is restricted."
local function readable(value)
    if issecretvalue and issecretvalue(value) then error(restricted, 0) end
    return value
end

-- The pcall status only says whether the call succeeded. Check *every* return
-- before any of the caller's fallbacks, comparisons, arithmetic or formatting.
local function checked(ok, ...)
    if not ok then return nil end
    if issecretvalue then
        for n = 1, select("#", ...) do readable(select(n, ...)) end
    end
    return ...
end

local function read(fn, ...)
    if type(fn) ~= "function" then return nil end
    return checked(pcall(fn, ...))
end

local function field(t, key)
    if type(t) == "table" then return readable(t[key]) end
end

local function permitted()
    if type(InCombatLockdown) ~= "function" then return false, restricted end
    local ok, combat = pcall(InCombatLockdown)
    if not ok or readable(combat) or read(UnitAffectingCombat, "player") then
        return false, "Paused during combat."
    end
    if C_Secrets then
        if not issecretvalue then return false, restricted end
        local function blocked(fn, ...)
            return fn and read(fn, ...) ~= false
        end
        if blocked(C_Secrets.ShouldUnitStatsBeSecret)
            or blocked(C_Secrets.ShouldUnitIdentityBeSecret, "player")
            or blocked(C_Secrets.ShouldUnitHealthMaxBeSecret, "player")
            or blocked(C_Secrets.ShouldUnitPowerMaxBeSecret, "player", 0) then
            return false, restricted
        end
    end
    local project = readable(WOW_PROJECT_ID)
    local version, build, _, interface = read(GetBuildInfo)
    if project ~= 18 or type(interface)~="number" or not (interface>=16000 and interface<16100)
        or interface%1~=0 or not build then
        return false, "Requires WoW Forever 1.60.x."
    end
    return true, nil, tostring(build), version
end

function Client.safe()
    local ok, safe, reason, build, version = pcall(permitted)
    if not ok then return false, restricted end
    return safe, reason, build, version
end

-- Suppress errors and never forward client exception strings to the UI/log.
local function guarded(fn, ...)
    local safe, reason, build, version = Client.safe()
    if not safe then return nil, reason end
    local ok, value, b, c = pcall(fn, build, version, ...)
    if not ok then return nil, restricted end
    return value, b, c
end

local function hit(rating, modifier)
    if not rating then return nil end
    local points, bonus = read(GetCombatRatingBonus, rating), read(modifier)
    if points and bonus then return points + bonus end
end

local function power(fn)
    local base, positive, negative = read(fn, "player")
    if base and positive and negative then return base + positive + negative end
end

-- Only candidate denominators for this build and level. See docs/client.md.
-- A native rating/bonus pair must agree before we expose a conversion. A
-- zero/zero pair by itself cannot establish a scale.
local ratingKinds = {
    {"crit", "CR_CRIT_MELEE", 14}, {"hit", "CR_HIT_MELEE", 10},
    {"rangedCrit", "CR_CRIT_RANGED", 14}, {"rangedHit", "CR_HIT_RANGED", 10},
    {"spellCrit", "CR_CRIT_SPELL", 14}, {"spellHit", "CR_HIT_SPELL", 10},
    {"haste", "CR_HASTE_MELEE", 10}, {"spellHaste", "CR_HASTE_SPELL", 10},
    {"rangedHaste", "CR_HASTE_RANGED", 10}, {"expertise", "CR_EXPERTISE", 10},
    {"dodge", "CR_DODGE", 12}, {"parry", "CR_PARRY", 15},
    {"block", "CR_BLOCK", 5}, {"defense", "CR_DEFENSE_SKILL", 1},
}
local function near(actual, expected)
    return type(actual) == "number" and math.abs(actual - expected) < 0.00001
end

local function corroborated(id, value, perUnit)
    if type(value) ~= "number" then return false end
    local bonus = read(GetCombatRatingBonus, id)
    if not near(bonus, value / perUnit) then return false end
    local probe = GetCombatRatingBonusForCombatRatingValue
    if probe then
        return near(read(probe, id, perUnit), 1) and near(read(probe, id, 2 * perUnit), 2)
    end
    return value ~= 0
end

local function ratings(s)
    local function accept(stat, perUnit)
        s.conversions[stat.."Rating"] = {stat=stat, perPoint=1 / perUnit}
    end
    s.conversions = {}
    for _, spec in ipairs(ratingKinds) do
        local stat, id, perUnit = spec[1], readable(_G[spec[2]]), spec[3]
        if id then
            local value = read(GetCombatRating, id)
            s.stats[stat.."Rating"] = value
            if s.compatible and corroborated(id, value, perUnit) then
                accept(stat, perUnit)
                if stat == "hit" then accept("offHandHit", perUnit) end
                if stat == "expertise" then
                    accept("offHandExpertise", perUnit)
                    accept("rangedExpertise", perUnit)
                end
            end
        end
    end
end

-- Optional character-sheet display. Keep these readings separate from the
-- rating/goal solver and never call client APIs for each candidate or hover.
local function weapons(s)
    local main,off,ranged = read(UnitAttackSpeed,"player")
    local lo,hi,loOff,hiOff = read(UnitDamage,"player")
    local interval,loRange,hiRange = read(UnitRangedDamage,"player")
    local function range(low,high)
        if low and high and high>0 then
            return math.max(1,math.floor(low)).."–"..math.ceil(high)
        end
    end
    s.weapons = {mainSpeed=main,mainRange=range(lo,hi),rangedInterval=ranged or interval,
        rangedRange=range(loRange,hiRange)}
    if off and off>0 then
        s.weapons.offSpeed,s.weapons.offRange=off,range(loOff,hiOff)
    end
end

-- Camelot PaperDollFrameStats.lua, SetStatTooltip2. A "~" is a projection
-- of the displayed attribute contribution, not a verified target total.
-- Compute only for the selected outfit and only from supported inputs.
local function project(_,_,s,r)
    local out = {}
    local totals = r.estimate or r.totals
    local function difference(key,fn,...)
        local before,after = s.stats[key],totals[key]
        if not before or not after then return end
        if before==after then return 0 end
        local first,last = fn(before,...),fn(after,...)
        if first and last then return last-first end
    end
    local function attribute(value,api,index,scale)
        local rate = read(api,index,value)
        if rate then return rate*(scale or 1) end
    end
    local function threshold(value,cutoff,rate)
        if cutoff and rate and cutoff>=0 and rate>0 then
            return math.min(value,cutoff)+math.max(0,value-cutoff)*rate
        end
    end
    local function set(key,delta)
        if delta and r.direct[key] and s.stats[key] then
            out[key] = s.stats[key]+r.direct[key]+delta
        end
    end
    if r.direct.health then
        set("health",difference("stamina",threshold,readable(STAMINA_BREAK),read(UnitHPPerStamina,"player")))
    end
    if r.direct.mana and s.stats.mana and s.stats.mana>0 then
        set("mana",difference("intellect",threshold,readable(INTELLECT_BREAK),readable(MANA_PER_INTELLECT)))
    end
    if r.direct.attackPower then
        local str = difference("strength",attribute,GetAttackPowerForStat,1)
        local agi = difference("agility",attribute,GetAttackPowerForStat,2)
        if str and agi then set("attackPower",str+agi) end
    end
    if r.direct.rangedPower then
        set("rangedPower",difference("agility",attribute,GetRangedAttackPowerForStat,2))
    end
    if r.direct.crit or r.direct.rangedCrit then
        local delta = difference("agility",attribute,GetCritChanceFromStat,2,100)
        set("crit",delta)
        set("rangedCrit",delta)
    end
    if r.direct.spellCrit then
        set("spellCrit",difference("intellect",attribute,GetSpellCritChanceFromStat,4,100))
    end
    if r.direct.armor then
        set("armor",difference("agility",function(value) return 2*value end))
    end
    if r.direct.blockValue and s.equipped[17] and s.equipped[17].shield
        and r.equipment[17] and r.equipment[17].shield then
        set("blockValue",difference("strength",function(value) return math.floor(value/20) end))
    end
    return out
end

function Client.project(s,r)
    if not s.compatible or not r or not r.direct or (r.unresolved and not r.estimate) then return end
    local values = guarded(project,s,r)
    return values
end

local activityByInstance = {none="General", party="Dungeon", raid="Raid", pvp="Battlegrounds"}
local function sheet(s)
    local stats = s.stats
    stats.health = read(UnitHealthMax, "player")
    local regen = read(GetHealthRegen)
    if regen then stats.hp5 = regen*5 end
    weapons(s)
    local powerID, token = read(UnitPowerType, "player")
    if powerID and powerID~=0 and token and (not C_Secrets or not C_Secrets.ShouldUnitPowerMaxBeSecret
        or read(C_Secrets.ShouldUnitPowerMaxBeSecret,"player",powerID)==false) then
        s.resource = readable(_G[token]) or token
        s.stats.resource = read(UnitPowerMax,"player",powerID)
        if token=="ENERGY" then s.energyRegen=read(GetPowerRegen) end
    end
    stats.mana = read(UnitPowerMax, "player", 0)
    local _, armor = read(UnitArmor, "player")
    stats.armor = armor
    for i, stat in ipairs({"strength", "agility", "stamina", "intellect", "spirit"}) do
        local _, effective = read(UnitStat, "player", i)
        stats[stat] = effective
    end
    local base, modifier = read(UnitDefenseSkill, "player")
    if base and modifier then stats.defense = base + modifier end
    stats.hit = hit(CR_HIT_MELEE, GetHitModifier)
    stats.offHandHit = hit(CR_HIT_MELEE, GetOffhandHitModifier)
    stats.spellHit = hit(CR_HIT_SPELL, GetSpellHitModifier)
    stats.rangedHit = hit(CR_HIT_RANGED, GetRangedHitModifier)
    stats.expertise, stats.offHandExpertise, stats.rangedExpertise = read(GetExpertise)
    stats.crit, stats.rangedCrit, stats.spellCrit =
        read(GetCritChance), read(GetRangedCritChance), read(GetSpellCritChance)
    stats.dodge, stats.parry = read(GetDodgeChance), read(GetParryChance)
    stats.block, stats.blockValue = read(GetBlockChance), read(GetShieldBlock)
    stats.attackPower, stats.rangedPower = power(UnitAttackPower), power(UnitRangedAttackPower)
    stats.healing = read(GetSpellBonusHealing)
    stats.spellPenetration = read(GetSpellPenetration)
    stats.haste, stats.spellHaste = read(GetMeleeHaste), read(UnitSpellHaste, "player")
    local baseRanged, ammo = read(GetRangedHaste)
    if baseRanged and ammo then stats.rangedHaste = baseRanged + ammo end
    local baseRegen, combatRegen = read(GetManaRegen)
    if stats.mana and stats.mana > 0 then
        if combatRegen then stats.mp5 = combatRegen * 5 end
        if baseRegen then s.baseMP5 = baseRegen * 5 end
    end
    local minimum, complete = nil, true
    for index, school in ipairs({"holy", "fire", "nature", "frost", "shadow", "arcane"}) do
        local bonus = read(GetSpellBonusDamage, index + 1)
        stats[school .. "Damage"] = bonus
        if bonus == nil then complete = false
        elseif not minimum or bonus < minimum then minimum = bonus end
        local baseRes, _, effectiveRes = read(UnitResistance, "player", index)
        stats[school .. "Resistance"], s.baseResistance[school] = effectiveRes, baseRes
    end
    -- The general damage line in Camelot uses the minimum over schools.
    if complete then stats.spellDamage = minimum end
    ratings(s)
    local _, instance = read(GetInstanceInfo)
    s.activity = activityByInstance[instance]
end

-- Skill IDs from Camelot PaperDollFrameStats. A localized name can also
-- resolve a profession. Missing skills never require expanding UI headers.
local skills = {
    Swords=43, Axes=44, Bows=45, Guns=46, Maces=54, ["Two-Handed Swords"]=55,
    Staves=136, ["Two-Handed Maces"]=160, ["Two-Handed Axes"]=172, Daggers=173,
    Thrown=176, Crossbows=226, Wands=228, Polearms=229, ["Fist Weapons"]=162,
    Cloth=415, Leather=414, Mail=413, Plate=293, Shields=433,
}
local professions = {
    Alchemy=171, Blacksmithing=164, Enchanting=333, Engineering=202,
    Herbalism=182, Leatherworking=165, Mining=186, Skinning=393, Tailoring=197,
}
local function learned(s)
    local function scan(ids, known)
        if not C_SkillInfo or not C_SkillInfo.GetSkillLineInfoByID then return end
        for name, id in pairs(ids) do
            local info = read(C_SkillInfo.GetSkillLineInfoByID, id)
            if info then
                local rank = field(info, "rank")
                local localized = field(info, "name")
                if rank then
                    local value = rank > 0
                    if ids == professions then value = rank end
                    known[name] = value
                    if localized then known[localized] = value end
                end
            end
        end
    end
    scan(skills, s.proficiencies)
    scan(professions, s.professions)
    s.dualWield = read(C_SpellBook and C_SpellBook.IsSpellKnown, 674)
    if read(IsDualWielding) then s.dualWield = true end
end

local function activeTalents(s)
    if not C_Traits then return end
    local group = read(C_SpecializationInfo and C_SpecializationInfo.GetActiveSpecGroup)
    local config = read(C_ClassTalents and C_ClassTalents.GetActiveConfigID)
    if not config and group then
        config = read(C_SpecializationInfo.GetCombatConfigIDForSpecGroup, group)
    end
    if not config then return end
    s.configID = config
    local info = read(C_Traits.GetConfigInfo, config)
    local tree = field(field(info, "treeIDs"), 1)
    if not tree then return end
    -- Currency totals can include uncommitted edits, which must not switch
    -- roles. Read ranks only from the player's actual active trait nodes.
    local bought, refunded, swapped = read(C_Traits.GetStagedChanges, config)
    if field(bought, 1) or field(refunded, 1) or field(swapped, 1) then return end
    local nodes = read(C_Traits.GetTreeNodes, tree)
    if type(nodes) == "table" then
        local ranks = {}
        for n = 1, #nodes do
            local id = field(nodes, n)
            local rank = field(read(C_Traits.GetNodeInfo, config, id), "activeRank")
            if not rank then ranks = nil; break end
            if rank > 0 then ranks[id] = rank end
        end
        s.talents = ranks
    end
    local groups = read(C_Traits.GetGroupDisplayInfoByTreeID, tree)
    local ids = {}
    for i = 1, 3 do
        ids[i] = field(field(groups, i), "groupID")
        if not ids[i] then return end
    end
    local spending = read(C_Traits.GetGroupCurrencyInfo, config, ids)
    for i = 1, 3 do
        local data = field(spending, i)
        local id = field(data, "traitNodeGroupID")
        local points = field(field(field(data, "currencyInfos"), 1), "spent")
        if not id or not points then return end
        s.treePoints[id] = points
    end
    local best, winner = 0
    for i, id in ipairs(ids) do
        local spent = s.treePoints[id]
        if not spent then return end
        if spent > best then best, winner = spent, i
        elseif spent == best then winner = nil end
    end
    -- Equal distributions and Feral Cat/Bear need the player's choice.
    if not winner then return end
    local label = field(field(groups, winner), "displayName")
    for _, name in ipairs(G.roles[s.class]) do
        if label == name then s.spec = name; return end
    end
    if s.class == "DRUID" and winner == 2 then return end
    if s.class == "DRUID" and winner == 3 then winner = 4 end
    s.spec = G.roles[s.class][winner]
end

local slotIDs = {
    HEAD=1, NECK=2, SHOULDER=3, BODY=4, CHEST=5, ROBE=5, WAIST=6, LEGS=7,
    FEET=8, WRIST=9, HAND=10, FINGER=11, TRINKET=13, CLOAK=15, WEAPON=16,
    WEAPONMAINHAND=16, ["2HWEAPON"]=16, WEAPONOFFHAND=17, SHIELD=17, HOLDABLE=17,
    RANGED=18, RANGEDRIGHT=18, RELIC=18, THROWN=18, TABARD=19,
}
-- Camelot PaperDollFrame.xml uses these inventory names. The character
-- sheet has separate icons for empty slots, including the relic variant.
local slotNames = {
    "HeadSlot", "NeckSlot", "ShoulderSlot", "ShirtSlot", "ChestSlot",
    "WaistSlot", "LegsSlot", "FeetSlot", "WristSlot", "HandsSlot",
    "Finger0Slot", "Finger1Slot", "Trinket0Slot", "Trinket1Slot", "BackSlot",
    "MainHandSlot", "SecondaryHandSlot", "RangedSlot", "TabardSlot",
}

local function texture(value)
    -- Zero and INV_Misc_QuestionMark should not mask a usable native icon.
    if type(value) == "number" and value > 0 and value ~= 134400 then return value end
    if type(value) == "string" and value ~= "" then return value end
end

function Client.slotTexture(slot)
    local icon = guarded(function()
        local name = slotNames[readable(slot)]
        if not name then return end
        local api = C_PaperDollInfo
        local id, empty, relic = read(api and api.GetInventorySlotInfoForInvSlot, slot)
        if id ~= slot or not texture(empty) then
            id, empty, relic = read(api and api.GetInventorySlotInfo or GetInventorySlotInfo, name)
        end
        if id ~= slot then return end
        if relic and read(UnitHasRelicSlot, "player") then
            return "Interface\\Paperdoll\\UI-PaperDoll-Slot-Relic.blp"
        end
        return texture(empty)
    end)
    return icon
end

function Client.portrait(target)
    local painted = guarded(function()
        if not readable(target) or not SetPortraitTexture then return end
        if readable(SetPortraitTexture(target, "player")) == false then return end
        return true
    end)
    return painted
end

local armorTypes = {"Cloth", "Leather", "Mail", "Plate"}
-- Camelot PaperDollFrameStats maps these subclass IDs to the skill lines above.
local weaponSkills = {
    [0]="Axes", [1]="Two-Handed Axes", [2]="Bows", [3]="Guns",
    [4]="Maces", [5]="Two-Handed Maces", [6]="Polearms", [7]="Swords",
    [8]="Two-Handed Swords", [10]="Staves", [13]="Fist Weapons", [15]="Daggers",
    [16]="Thrown", [18]="Crossbows", [19]="Wands",
}
local itemStats = {
    STRENGTH="strength", AGILITY="agility", STAMINA="stamina", INTELLECT="intellect",
    SPIRIT="spirit", HEALTH="health", MANA="mana", ARMOR="armor", ATTACK_POWER="attackPower",
    RANGED_ATTACK_POWER="rangedPower", SPELL_DAMAGE_DONE="spellDamage", SPELL_HEALING_DONE="healing",
    MANA_REGENERATION="mp5", HEALTH_REGEN="hp5", BLOCK_VALUE="blockValue", CRIT_RATING="critRating",
    CRIT_MELEE_RATING="critRating", CRIT_RANGED_RATING="rangedCritRating", CRIT_SPELL_RATING="spellCritRating",
    HIT_RATING="hitRating", HIT_MELEE_RATING="hitRating", HIT_SPELL_RATING="spellHitRating",
    HIT_RANGED_RATING="rangedHitRating", DEFENSE_SKILL_RATING="defenseRating",
    DODGE_RATING="dodgeRating", BLOCK_RATING="blockRating", PARRY_RATING="parryRating",
    HASTE_RATING="hasteRating", EXPERTISE_RATING="expertiseRating",
    HASTE_MELEE_RATING="hasteRating", HASTE_SPELL_RATING="spellHasteRating",
    HASTE_RANGED_RATING="rangedHasteRating",
    HOLY_RESISTANCE="holyResistance", SPELL_PENETRATION="spellPenetration",
    FIRE_RESISTANCE="fireResistance", FROST_RESISTANCE="frostResistance",
    ARCANE_RESISTANCE="arcaneResistance", NATURE_RESISTANCE="natureResistance",
    SHADOW_RESISTANCE="shadowResistance", HOLY_DAMAGE_DONE="holyDamage",
    ARCANE_DAMAGE_DONE="arcaneDamage", FIRE_DAMAGE_DONE="fireDamage",
    FROST_DAMAGE_DONE="frostDamage", NATURE_DAMAGE_DONE="natureDamage",
    SHADOW_DAMAGE_DONE="shadowDamage",
}
-- A single stat can be reported under both an ITEM_MOD_* key and the
-- corresponding character-sheet token. These aliases never stack.
local resistanceStats = {
    RESISTANCE0_NAME="armor", RESISTANCE1_NAME="holyResistance", RESISTANCE2_NAME="fireResistance",
    RESISTANCE3_NAME="natureResistance", RESISTANCE4_NAME="frostResistance",
    RESISTANCE5_NAME="shadowResistance", RESISTANCE6_NAME="arcaneResistance",
}
local function readProperties(item, link, preferLive)
    local fetch = C_Item.GetItemStats or GetItemStats
    local raw = read(fetch, link)
    if raw==nil then
        -- Some clients accept only the full item string. Keep every
        -- variant and enchant field when removing the hyperlink wrapper.
        local ref = link:match("|H(item:%d+[^|]*)|h")
        if ref then raw = read(fetch, ref) end
    end
    if type(raw) ~= "table" then
        item.unresolved,item.waitingStats = true,true
        item.issue = item.issue or "uses catalog stats. Refresh to retry the item."
        return
    end
    item.statsRead = true
    -- A hint has no catalog quantity. Only an explicit stat on this exact
    -- client item can supply it. Missing tokens remain unknown.
    -- On a different patch prefer explicit values from this exact link.
    -- Two conflicting client tokens still leave the affected stat unknown.
    local seen=preferLive and {}
    local function confirm(key,amount)
        if item.statHints and item.statHints[key] then
            item.unknown[key],item.statHints[key] = nil,nil
        end
        local previous=item.stats[key]
        if seen then previous,seen[key]=seen[key],amount end
        if previous and previous~=amount then
            item.unknown[key]=true
            item.unknown[key:match("^(.+)Rating$") or key]=true
        end
        item.stats[key]=amount
    end
    local generalPower
    for token, amount in pairs(raw) do
        token, amount = readable(token), readable(amount)
        local label = type(token) == "string" and
            (token:match("^ITEM_MOD_(.+)_SHORT$") or token:match("^ITEM_STAT_(.+)_SHORT$"))
        local key = itemStats[label] or resistanceStats[token]
        if label == "SPELL_POWER" and type(amount) == "number" then
            -- Distinct from a school-specific bonus or healing-only bonus.
            generalPower = amount
        end
        if key and type(amount) == "number" then
            confirm(key,amount)
            if label and label:match("_MELEE_RATING$") then item.attackTypeSpecific = true end
        end
    end
    if generalPower then
        for _, stat in ipairs({"spellDamage", "healing"}) do
            confirm(stat,generalPower)
        end
    end
end

local function cached(id)
    return C_Item and read(C_Item.IsItemDataCachedByID, id) == true
end

local function itemRecord(input, slot, catalog, where, copy, preferLive)
    local supplied = type(input) == "string" and input:match("item:%d+[^|]*")
    local id = tonumber(input) or (supplied and tonumber(supplied:match("item:(%d+)")))
    if not id or id < 1 or id % 1 ~= 0 then return nil, "Invalid item ID" end
    if not cached(id) then return nil, "Uncached item" end
    local name, link, quality, itemLevel, level, _, _, _, equip, icon, _, class, sub, _, _, setID =
        read(C_Item.GetItemInfo, supplied or id)
    if not link then return nil, "Uncached item" end
    local kind = equip and equip:match("^INVTYPE_(.+)$")
    local target = slotIDs[kind] or slot
    if not target then return nil, "Not equipment" end
    local exact = supplied or link:match("item:%d+[^|]*") or ("item:" .. id)
    local enchant = tonumber(exact:match("^item:%d+:(%d+)"))
    local baseKey = catalog and catalog.byId and catalog.byId[id]
    local base = baseKey and catalog.items[baseKey]
    local record = base and G.copy(base) or {}
    record.id, record.name, record.quality, record.icon = id, name, quality, texture(icon)
    record.link = link
    record.slot, record.level = target, level or record.level
    if type(itemLevel)=="number" and itemLevel>0 then
        record.itemLevel,record.reportedLevel=itemLevel,nil
    end
    record.owned, record.copy = where, copy
    record.key = copy and "owned:" .. copy or exact
    -- Enchant/gems/suffixes and bonus lists identify variants. Character
    -- level, specialization and link version alone do not change the item.
    local variant,suffix,complex = false
    local index = 0
    for part in exact:gmatch(":([^:]*)") do
        index = index + 1
        if (index >= 3 and index <= 7 or index >= 13) and part ~= "" and part ~= "0" then
            variant = true
            if index==7 and part:match("^%-?[1-9]%d*$") and #part<=8 then suffix=part
            else complex=true end
        end
    end
    record.variant=variant
    if variant then record.situations,record.interval,record.weaponMean=nil,nil,nil end
    -- A bare random-property ID is portable if the client returns that
    -- same property. Never share the unique copy or player fields.
    if suffix and not complex then
        local linked=link:match("item:%d+:[^:|]*:[^:|]*:[^:|]*:[^:|]*:[^:|]*:([%-0-9]+)")
        if linked==suffix then record.suffix=suffix end
    end
    if variant or enchant and enchant > 0 then
        -- Preserve restrictions and acquisition evidence, but never substitute
        -- the plain catalog item's properties for a different variant.
        record.stats, record.effects, record.unknown = {}, {}, {}
        record.conditionals, record.stackGroups = nil, nil
    else record.catalogKey = baseKey end
    record.stats, record.effects, record.unknown = record.stats or {}, record.effects or {}, record.unknown or {}
    if not record.sources or #record.sources == 0 then
        record.sources = catalog and catalog.sourcesById and catalog.sourcesById[id] or {}
    end
    if class == 4 and target ~= 15 then record.armorType = armorTypes[sub] or record.armorType end
    record.twoHand, record.eitherHand = kind == "2HWEAPON", kind == "WEAPON"
    record.requiresDualWield, record.shield = kind == "WEAPONOFFHAND", kind == "SHIELD"
    record.requiresWeapon = class == 2
    if class == 2 then record.proficiency = weaponSkills[sub] or record.proficiency end
    local usable = read(C_PlayerInfo and C_PlayerInfo.CanUseItem, id)
    if where ~= "equipped" then
        record.usable = usable
        if usable == nil and not base then record.eligibilityUnknown = true end
    end
    local unique, _, count, category = read(C_Item.GetItemUniquenessByID, id)
    if category and category > 0 and count and count > 0 then
        record.unique, record.uniqueLimit = "group:" .. category, count
    elseif unique then
        record.unique = record.unique or "unique:" .. id
    end
    if setID and setID > 0 then
        local sets = catalog and catalog.sets
        local key = tostring(setID)
        if sets and sets["set:" .. key] then key = "set:" .. key end
        if record.set and record.set ~= key and sets and sets[key] then
            record.unresolved,record.issue = true,"set bonus unverified."
        end
        record.set = record.set or key
        record.setName = read(C_Item.GetItemSetInfo, setID)
    end
    local statsLink = record.link
    if enchant and enchant > 0 then
        local key = "enchant:" .. enchant
        local items = catalog and catalog.items
        local effect = items and (items[key .. ":" .. target] or items[key])
        record.enchant = key
        if effect and effect.kind == "enchant" and (effect.slot == target
            or effect.slot == 16 and target == 17 and record.requiresDualWield) then
            -- Query this same variant with only its permanent enchant field
            -- cleared. Preserve the original link for identity and display.
            local bare = exact:gsub("^(item:%d+):%d+", "%1:0")
            local _, result = read(C_Item.GetItemInfo, bare)
            local returned = result and result:match("item:%d+[^|]*")
            -- Empty and zero both mean no enchant. Every other field,
            -- including the item ID and suffix, must still match exactly.
            if returned and returned:find("^item:%d+::") then
                returned = returned:gsub("^(item:%d+):", "%1:0")
            end
            if returned == bare then
                statsLink = result
                record.enchant = effect.key
                if base and not variant then
                    -- Only the enchant changed. Keep verified facts for the
                    -- base piece alongside the separate enchant contribution.
                    record.stats = G.copy(base.stats or {})
                    record.effects = G.copy(base.effects or {})
                    record.unknown = G.copy(base.unknown or {})
                    record.conditionals = G.copy(base.conditionals)
                    record.stackGroups = G.copy(base.stackGroups)
                end
            else
                record.includesEnchant, record.unresolved = true, true
                if effect.speedMeaning=="permanentOnFoot" and effect.stats then
                    record.listedSpeed=effect.stats.speed
                end
            end
        else
            record.includesEnchant, record.unresolved = true, true
        end
        if record.includesEnchant then
            record.issue = "enchant #"..enchant.." unverified."
            -- The exact enchant ID can still identify a printed bonus for
            -- removal. Do not copy any flat stats from a different variant.
            if base and not variant and base.speedMeaning=="permanentOnFoot" and base.stats and base.stats.speed then
                record.listedSpeed=math.max(record.listedSpeed or 0,base.stats.speed)
            end
        end
    end
    if variant or record.includesEnchant then record.statHints=nil end
    readProperties(record, statsLink, preferLive)
    return record
end

function Client.item(input, slot, catalog)
    return guarded(function(build, version, value)
        local revision,unreviewed=Client.catalogBuild(build,version,catalog)
        return itemRecord(readable(value),slot,revision and catalog or nil,nil,nil,unreviewed)
    end, input)
end

-- Both lookups are local. An icon may already exist before the item
-- name and link arrive through the controller's bounded request queue.
local function instantIcon(id)
    local icon = texture(read(C_Item and C_Item.GetItemIconByID, id))
    if icon then return icon end
    local found, _, _, _, fallback = read(C_Item and C_Item.GetItemInfoInstant, id)
    if found == id then return texture(fallback) end
end

local function metadata(_, _, item)
    if not readable(item) then return end
    local name, icon, link = field(item, "name"), texture(field(item, "icon")), field(item, "link")
    local spell = field(item, "spellID")
    if field(item, "kind") == "enchant" and spell then
        -- A spell ID can also identify an unrelated item. Stay in C_Spell.
        local label = read(C_Spell and C_Spell.GetSpellName, spell)
        local primary, original = read(C_Spell and C_Spell.GetSpellTexture, spell)
        local art = texture(primary) or texture(original)
        if not label or not art then
            local info = read(C_Spell and C_Spell.GetSpellInfo, spell)
            label = label or field(info, "name")
            art = art or texture(field(info, "iconID")) or texture(field(info, "originalIconID"))
        end
        local hyperlink = read(C_Spell and C_Spell.GetSpellLink, spell)
        if not hyperlink and type(link) == "string" and tonumber(link:match("spell:(%d+)")) == spell then
            hyperlink = link
        end
        return label or name, art or icon, hyperlink
    end
    local id = field(item, "id")
    if not id then return end
    if field(item, "owned") and name and icon and link then return name, icon, link end
    if cached(id) then
        local label, hyperlink, _, _, _, _, _, _, _, art = read(C_Item.GetItemInfo, link or id)
        name, link, icon = label or name, link or hyperlink, texture(art) or icon
    end
    return name, icon or instantIcon(id), link
end

function Client.metadata(item)
    -- A guard failure returns nil and an explanation. A successful call
    -- can return a texture path before a name, so check the status separately.
    local safe, _, build, version = Client.safe()
    if not safe then return end
    local ok, name, icon, link = pcall(metadata,build,version,item)
    if ok then return name, icon, link end
end

-- Look up a translated label only if the player already has it cached.
-- Never request metadata to fill a name search.
function Client.localizedName(item)
    if item.kind~="enchant" and item.id then
        local label=guarded(function()
            if cached(item.id) then return read(C_Item.GetItemInfo,item.id) end
        end)
        return label
    end
end

function Client.request(id)
    return guarded(function()
        if type(readable(id)) ~= "number" or not C_Item or not C_Item.RequestLoadItemDataByID
            or read(C_Item.IsItemDataCachedByID, id) ~= false then return false end
        return (pcall(C_Item.RequestLoadItemDataByID, id))
    end)
end

function Client.source(route)
    return guarded(function()
        if route.questID then
            local title = read(C_QuestLog and C_QuestLog.GetTitleForQuestID, route.questID)
            if title and title ~= "" then return "Quest reward → " .. title end
        end
        if route.recipeID then
            local name = read(C_Spell and C_Spell.GetSpellName, route.recipeID)
            local profession = route.label:match("^(.-) →")
            if name and name ~= "" and profession then return profession .. " → " .. name end
        end
        if route.uiMapID then
            local map = read(C_Map and C_Map.GetMapInfo, route.uiMapID)
            local name = field(map, "name")
            if name then return route.label .. " · " .. name end
        end
        return route.label
    end)
end

-- Prefer the client's equipment copy ID. The fallback includes both location
-- and variant, so replacing a piece in a bag never rewrites a saved preview.
local function identity(bag, slot, input)
    local loc
    if ItemLocation and C_Item and C_Item.GetItemGUID then
        if bag then
            loc = read(ItemLocation.CreateFromBagAndSlot, ItemLocation, bag, slot)
        else
            loc = read(ItemLocation.CreateFromEquipmentSlot, ItemLocation, slot)
        end
    end
    local guid = loc and read(C_Item.GetItemGUID, loc)
    local ref = tostring(input):match("item:%d+[^|]*") or ("item:" .. input)
    local location = guid or ((bag or "equipped") .. "/" .. slot)
    return location .. "/" .. ref, ref
end

local function remember(s, catalog, bag, slot, input, where)
    local copy, exact = identity(bag, slot, input)
    local item, why = itemRecord(input, not bag and slot or nil, catalog, where, copy, s.unreviewed)
    if why == "Uncached item" then
        local id = tonumber(exact:match("item:(%d+)"))
        local _, _, _, equip, icon = read(C_Item and C_Item.GetItemInfoInstant, id)
        local target = bag and equip and slotIDs[equip:match("^INVTYPE_(.+)$")] or (not bag and slot)
        if target then
            item = {key="owned:" .. copy, id=id, slot=target, copy=copy, owned=where,
                stats={}, effects={}, unresolved=true, unidentified=true, eligibilityUnknown=true, icon=texture(icon)}
            s.uncached = s.uncached or {}
            s.uncached[id] = true
            s.warning = "Some item data is unavailable. Refresh when cached."
        end
    end
    if item then
        s.owned[item.key] = item
        if not bag then s.equipped[slot] = item end
        return item, exact
    end
end

-- The permanent effect is in the item link. Temporary weapon enchants
-- and active class imbues are separate, even when no duration is reported.
local function markTemporary(item, slot)
    if slot < 16 or slot > 18 or not C_Item or not C_Item.GetWeaponEnchantInfo then return end
    local types = Enum and Enum.ItemEnchantType
    if not types then return end
    local list = read(C_Item.GetWeaponEnchantInfo, slot - 16)
    if type(list) ~= "table" then return end
    for i = 1, #list do
        local data = field(list, i)
        local kind = field(data, "enchantType")
        if field(data, "hasEnchant") and (kind == types.Temporary or kind == types.Imbue) then
            local effect = field(data, "enchantID")
            local name = kind == types.Imbue and "Weapon imbue" or "Temporary enchant"
            item.conditionals = item.conditionals or {}
            table.insert(item.conditionals, {
                label=effect and (name .. " #" .. effect) or name,
                kind="temporary", permanent=false, verified=true,
            })
            item.unresolved,item.issue = true,"temporary enchant unverified."
        end
    end
end

local function equipment(s, catalog)
    if not GetInventoryItemLink then
        s.incompleteGear=true
        s.warning = "Equipment unavailable. Comparisons paused."
        for key in pairs(s.stats) do s.unknown[key] = true end
        return
    end
    for slot = 1, #G.slots do
        local ok, link = pcall(GetInventoryItemLink, "player", slot)
        if not ok then error(restricted, 0) end
        link = readable(link)
        if link=="" or link==0 then link=nil end
        local input = link or read(GetInventoryItemID, "player", slot)
        if input and input~=0 then
            local item = remember(s, catalog, nil, slot, input, "equipped")
            if item then
                if not item.icon then
                    item.icon = texture(read(GetInventoryItemTexture, "player", slot))
                end
                if not link then
                    item.unidentified,item.unresolved,item.issue = true,true,"exact variant unverified."
                    item.situations,item.interval,item.weaponMean=nil,nil,nil
                end
                markTemporary(item, slot)
            else
                s.incompleteGear=true
                s.warning = "Cannot identify equipped item. Comparisons paused."
                for key in pairs(s.stats) do s.unknown[key] = true end
            end
        end
    end
end

-- Only test for the absence of active auras at a clean snapshot. No aura
-- iteration, parsing, subscriptions, timers or retries. An inaccessible
-- index must never look like an empty one.
local function noAura(filter)
    local check = C_Secrets and C_Secrets.ShouldUnitAuraIndexBeSecret
    local first = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
    if not first or read(check, "player", 1, filter) ~= false then return false end
    local ok, aura = pcall(first, "player", 1, filter)
    return ok and readable(aura) == nil
end

-- Derive a candidate from the client's definition of normal run speed and
-- an independently identified permanent bonus. Do not infer stacking.
local function permanentCandidate(s, catalog)
    local bonus
    local function include(record)
        if not record or record.unresolved or record.unknown and record.unknown.speed then return false end
        for _, cond in ipairs(record.conditionals or {}) do
            -- The clean snapshot below excludes mounts and active auras.
            if cond.stat == "speed" and not (cond.verified
                and (cond.kind == "temporary" or cond.kind == "mounted")) then return false end
        end
        local amount = record.stats and record.stats.speed
        if amount then
            if bonus or record.speedMeaning ~= "permanentOnFoot" then return false end
            bonus = amount
        end
        return true
    end
    if not GetInventoryItemLink or s.warning then return end
    local counts
    for _, item in pairs(s.equipped) do
        if not include(item) then return end
        if item.enchant and not include(catalog and catalog.items[item.enchant]) then return end
        if item.set then
            counts = counts or {}
            local members = counts[item.set] or {count=0}
            local id = item.setMember or item.id
            if not id or members[id] then return end
            members[id], members.count = true, members.count + 1
            counts[item.set] = members
        end
    end
    if counts then
        for id, members in pairs(counts) do
            local tiers = catalog and catalog.sets and catalog.sets[id]
            if not tiers or #tiers == 0 then return end
            for _, tier in ipairs(tiers) do
                if members.count >= tier.count and (not tier.requiresShield
                    or s.equipped[17] and s.equipped[17].shield) and not include(tier) then return end
            end
        end
    end
    return 100 + (bonus or 0)
end

local function movement(s, catalog)
    local sample = {reason="Movement reading unavailable."}
    s.movement, s.unknown.speed = sample, true
    if not s.compatible then return end
    -- Camelot PaperDollFrame.lua defines the normal rate as 7 yards/s.
    -- The frame may not be loaded yet. The second return is ground run
    -- speed even when the first (current motion) is zero.
    local normal = readable(BASE_MOVEMENT_SPEED)
    if normal==nil then normal=7 end
    if type(normal)~="number" or not (normal>0 and normal<math.huge) then return end
    local current, run = read(GetUnitSpeed,"player")
    if type(run)~="number" or not (run>=0 and run<math.huge) then return end
    sample.observed = run / normal * 100
    local mounted,flying,swimming = read(IsMounted),read(IsFlying),read(IsSwimming)
    local taxi,vehicle,ghost = read(UnitOnTaxi,"player"),read(UnitInVehicle,"player"),read(UnitIsDeadOrGhost,"player")
    if mounted or flying or swimming or taxi or vehicle or ghost then
        sample.offFoot = true
        sample.reason = "Ground rate only. Return to normal travel on foot to preview run bonuses."
        return
    end
    if run==0 then
        sample.reason = "Ground movement is blocked. Refresh when able to run."
        return
    end
    -- Keep the live number for the sheet and relative input. Certifying
    -- permanent targets needs stronger evidence than observing a rate.
    sample.onFoot = true
    sample.reason = "Using the current ground rate. Temporary effects may apply."
    if not near(current,run) or s.activity~="General" or mounted~=false or flying~=false
        or swimming~=false or taxi~=false or vehicle~=false or ghost~=false
        or read(GetShapeshiftForm)~=0 or (IsStealthed and read(IsStealthed)~=false) then return end
    sample.reason = "Buffs or debuffs could affect speed."
    if s.unreviewed then
        sample.reason = "Live ground rate. Permanent bonuses have not been checked on this build."
        return
    end
    if s.sheetWarning then return end
    local expected = permanentCandidate(s,catalog)
    sample.reason = "Cannot isolate permanent bonuses."
    if not expected or not near(expected,sample.observed) then return end
    s.stats.speed, s.unknown.speed, sample.reason = expected, nil, nil
end

local historyLimit = 128
-- The sheet needs only a location by base ID. Reading actual variants,
-- links, stats and copy identities stays behind the explicit bag check.
local function container(s, catalog, bag, where, retained, now, idsOnly)
    local size = read(C_Container.GetContainerNumSlots, bag)
    if type(size)~="number" or size<=0 then return false end
    local getID=idsOnly and C_Container.GetContainerItemID
    for slot = 1, size do
        local id,input
        -- An API failure must not look like an empty bank slot.
        local ok,value=pcall(getID or C_Container.GetContainerItemInfo,bag,slot)
        if not ok then return false end
        value=readable(value)
        if getID then
            id=value
        else
            id = field(value, "itemID")
            input = field(value, "hyperlink") or id
            if not id and type(input)=="string" then id=tonumber(input:match("item:(%d+)")) end
        end
        if id and s.locations[id]~=where and s.locations[id]~="both" then
            s.locations[id]=s.locations[id] and "both" or where
            if idsOnly and retained and now and #retained<historyLimit
                and catalog and catalog.byId and catalog.byId[id] then
                retained[#retained+1]={id=id,time=now}
            end
        end
        if idsOnly then input=nil end
        -- Skip non-equippable items before building copy identities or asking
        -- for detailed metadata. The instant API does not populate the cache.
        if input and C_Item and C_Item.GetItemInfoInstant then
            local _, _, _, equip = read(C_Item.GetItemInfoInstant, id or input)
            if equip and not slotIDs[equip:match("^INVTYPE_(.+)$")] then input = nil end
        end
        if input then
            local item, ref = remember(s, catalog, bag, slot, input, where)
            if item and retained and now and #retained < historyLimit then
                retained[#retained+1] = {ref=ref, time=now, copy=item.copy}
            end
        end
    end
    return true
end

local function bank(s, catalog, history, idsOnly)
    local kind = Enum and Enum.BankType and Enum.BankType.Character
    local canSee = kind and C_Bank and read(C_Bank.CanViewBank, kind)
    if not canSee then return end
    local tabs = read(C_Bank.FetchPurchasedBankTabIDs, kind)
    if type(tabs) ~= "table" or #tabs == 0 then return end
    local now, retained = read(GetServerTime), {}
    local complete = true
    for i = 1, #tabs do
        local bag = field(tabs, i)
        if not bag or not container(s, catalog, bag, "bank", retained, now, idsOnly) then
            complete = false
        end
    end
    -- Only replace dated observations after a complete, permitted read.
    if complete and now and (not idsOnly or catalog and catalog.byId) then history.seen = retained end
end

local function lastSeen(s, catalog, history, needBags)
    if type(history.seen) ~= "table" then return end
    for i = 1, math.min(#history.seen, historyLimit) do
        local seen = history.seen[i]
        if type(seen)=="table" and type(seen.time)=="number" then
            local id=seen.id or type(seen.ref)=="string" and tonumber(seen.ref:match("^item:(%d+)"))
            if type(id)=="number" and not s.locations[id] then s.locations[id]=seen.time end
        end
        if needBags and type(seen) == "table" and type(seen.ref) == "string"
            and seen.ref:match("^item:%d+[%d:%-]*$") and #seen.ref <= 512
            and type(seen.time) == "number" and type(seen.copy) == "string"
            and #seen.copy <= 768 and not s.owned["owned:" .. seen.copy] then
            local item = itemRecord(seen.ref, nil, catalog, "lastSeen", seen.copy, s.unreviewed)
            if item then
                item.lastSeen = seen.time
                s.owned[item.key] = item
            end
        end
    end
end

local function inventory(s,catalog,history,needBags,badges)
    s.locations={}
    if (needBags or badges) and C_Container and (C_Container.GetContainerItemInfo
        or not needBags and C_Container.GetContainerItemID) then
        for bag=0,(NUM_BAG_SLOTS or 4) do container(s,catalog,bag,"bags",nil,nil,not needBags) end
        bank(s,catalog,history,not needBags)
    end
    lastSeen(s,catalog,history,needBags)
    return s.locations
end

function Client.locations(catalog,history)
    return guarded(function() return inventory({},catalog,history,false,true) end)
end

local function snapshot(build, version, catalog, previous, needBags, history, dirty, badges)
    local className, class = read(UnitClass, "player")
    local _, race = read(UnitRace, "player")
    local level = read(UnitLevel, "player")
    if not class or not level then return nil, "Player identity unavailable. Refresh when ready." end
    if level ~= 60 then return nil, "Gearbrew supports level 60 characters." end
    if not G.roles[class] then return nil, "Unsupported Forever class." end
    local revision,unreviewed=Client.catalogBuild(build,version,catalog)
    if previous and previous.build~=build then previous=nil end
    local s = {
        build=build, class=class, className=className, race=race, level=level, faction=read(UnitFactionGroup,"player"),
        stats={}, unknown={}, baseResistance={}, proficiencies={}, professions={}, treePoints={},
        owned={}, equipped={}, compatible=revision~=nil, unreviewed=unreviewed,
    }
    local locale=read(GetLocale)
    s.localized=locale and locale~="enUS" and locale~="enGB"
    if not s.compatible then
        s.warning = "Build "..build.." needs a Gearbrew update. Catalog and previews paused."
        catalog, previous = nil, nil
    elseif unreviewed and catalog and catalog.byId then
        s.catalogNotice = "Build "..build.." • Using "..revision.." item data. ~ Estimated changes."
    end
    sheet(s)
    if previous and dirty and not (dirty.all or dirty.PLAYER_ENTERING_WORLD or
        dirty.TRAIT_CONFIG_UPDATED or dirty.ACTIVE_TALENT_GROUP_CHANGED or dirty.PLAYER_TALENT_UPDATE
        or dirty.SKILL_LINES_CHANGED or dirty.PLAYER_EQUIPMENT_CHANGED) then
        s.proficiencies, s.professions, s.dualWield = previous.proficiencies, previous.professions, previous.dualWield
        s.configID, s.talents, s.spec, s.treePoints = previous.configID, previous.talents, previous.spec, previous.treePoints
    else
        learned(s)
        activeTalents(s)
    end
    local refreshEquipment = not previous or not dirty or dirty.all or dirty.PLAYER_EQUIPMENT_CHANGED
        or dirty.WEAPON_ENCHANT_CHANGED
        or dirty.PLAYER_ENTERING_WORLD or dirty.ITEM_DATA_LOAD_RESULT or dirty.SKILL_LINES_CHANGED
    if refreshEquipment or not GetInventoryItemLink or previous.warning then
        equipment(s, catalog)
    else
        s.equipped = previous.equipped
        for _, item in pairs(s.equipped) do s.owned[item.key] = item end
    end
    -- The link and icon may be ready before the stat table. Subscribe to
    -- the normal cache event for that exact ID, without polling.
    for _,item in pairs(s.equipped) do
        if item.waitingStats then
            s.uncached = s.uncached or {}
            s.uncached[item.id] = true
        end
    end
    -- These sheet values are still useful, but an aura may contribute.
    -- Keep the raw reading available and scope the comparison to that sheet.
    if not s.compatible or not noAura("HELPFUL") or not noAura("HARMFUL") then
        s.sheetWarning = "Live sheet only. Buffs or debuffs may affect totals."
    end
    movement(s, catalog)
    if not s.compatible then
        for key in pairs(s.stats) do s.unknown[key] = true end
    end

    history = history or {}
    s.bagsRead,s.badgesRead = not not needBags,not not badges
    local same = previous and previous.locations and previous.bagsRead==s.bagsRead
        and previous.badgesRead==s.badgesRead and dirty
        and not (dirty.all or dirty.BAG_UPDATE_DELAYED or dirty.BANKFRAME_OPENED or dirty.BANKFRAME_CLOSED
            or dirty.BANK_TABS_CHANGED or dirty.PLAYERBANKSLOTS_CHANGED or dirty.PLAYER_ENTERING_WORLD
            or dirty.PLAYER_EQUIPMENT_CHANGED or needBags and (dirty.ITEM_DATA_LOAD_RESULT or dirty.SKILL_LINES_CHANGED))
    if same then
        s.locations=previous.locations
        if needBags then
            for k,item in pairs(previous.owned) do
                if item.owned=="bags" or item.owned=="bank" or item.owned=="lastSeen" then s.owned[k]=item end
            end
        end
    else
        inventory(s,catalog,history,needBags,badges)
    end
    return s
end

function Client.snapshot(...)
    return guarded(snapshot, ...)
end
