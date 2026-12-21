local _, G = ...

function G.copy(value)
    if type(value) ~= "table" then return value end
    local out = {}
    for k, v in pairs(value) do out[k] = G.copy(v) end
    return out
end

function G.resolve(c, s, key)
    return (s.owned and s.owned[key]) or (s.inspected and s.inspected[key])
        or (c.items and c.items[key]) or (s.shared and s.shared[key])
end

-- A shared outfit can deliberately leave a slot bare. nil restores live gear.
G.emptySlot = "empty"
G.slots = {"Head", "Neck", "Shoulders", "Shirt", "Chest", "Waist", "Legs", "Feet",
    "Wrists", "Hands", "Ring 1", "Ring 2", "Trinket 1", "Trinket 2", "Back",
    "Main hand", "Off hand", "Ranged", "Tabard"}
-- WoW armor subclass IDs 1–4. A cloak may report Cloth in the API, but
-- it has no armor proficiency requirement. Remember a filter across slots.
G.armorTypes = {"Cloth","Leather","Mail","Plate"}
G.armorRank = {}
for rank, name in ipairs(G.armorTypes) do G.armorRank[name]=rank end
local armorSlots = {[1]=true,[3]=true,[5]=true,[6]=true,[7]=true,[8]=true,[9]=true,[10]=true}
function G.armorSlot(slot)
    return slot==nil or armorSlots[slot]==true
end
function G.activeArmor(q)
    if q.armorType and G.armorSlot(q.slot) then return q.armorType end
end
G.activities = {"General", "Raid", "Dungeon", "Solo", "Battlegrounds"}
G.sources = {"Dungeon", "Raid", "Quest", "Craft", "Vendor", "Reputation", "PvP", "World", "Trade"}
G.effects = {
    permanentSpeed="Permanent run speed", sprint="Speed burst", mounted="Mounted speed", slowReduction="Slow reduction",
    absorb="Absorption", reflect="Reflection", lifeSteal="Life stealing",
    reactive="Reactive damage", areaDamage="Area damage", manaRestore="Mana restoration",
    extraAttacks="Extra attacks", pet="Pet effects", periodic="Periodic damage",
    poison="Poison", selfHeal="Self-healing", conditionalCrit="Conditional crit",
}
G.stats, G.statKeys = {}, {}
-- Slider endpoints are UI defaults. The precise input can go beyond them.
local function stat(key, label, limit, percent)
    G.statKeys[#G.statKeys+1] = key
    G.stats[key] = {label=label, unit=percent and "%" or "", step=percent and 0.1 or 1, max=limit}
end
stat("crit", "Melee crit", 100, true)
stat("hit", "Melee hit", 30, true)
stat("offHandHit", "Off-hand hit", 30, true)
stat("speed", "Run speed", 160, true)
G.speedAssumption = "Speed estimate counts the strongest listed gear bonus. Stacking is unverified."
stat("rangedHit", "Ranged hit", 30, true)
stat("rangedCrit", "Ranged crit", 100, true)
stat("spellHit", "Spell hit", 30, true)
stat("spellCrit", "Spell crit", 100, true)
stat("haste", "Melee haste", 100, true)
stat("rangedHaste", "Ranged haste", 100, true)
stat("spellHaste", "Spell haste", 100, true)
stat("expertise", "Expertise", 30, true)
stat("offHandExpertise", "Off-hand expertise", 30, true)
stat("rangedExpertise", "Ranged expertise", 30, true)
stat("attackPower", "Attack power", 2500)
stat("rangedPower", "Ranged attack power", 2500)
stat("spellDamage", "Spell damage", 1500)
stat("healing", "Healing", 2000)
stat("spellPenetration", "Spell penetration", 300)
stat("mp5", "Mana per 5 sec", 300)
stat("hp5", "Health per 5 sec", 300)
stat("health", "Health", 15000)
stat("mana", "Mana", 15000)
stat("defense", "Defense skill", 600)
stat("armor", "Armor", 20000)
stat("blockValue", "Block value", 1000)
stat("block", "Block chance", 100, true)
stat("dodge", "Dodge", 100, true)
stat("parry", "Parry", 100, true)
for _, key in ipairs({"strength", "agility", "stamina", "intellect", "spirit"}) do
    stat(key, key:gsub("^%l", string.upper), 800)
end
for _, school in ipairs({"Arcane", "Fire", "Frost", "Nature", "Shadow", "Holy"}) do
    local prefix = school:gsub("^%u", string.lower)
    stat(prefix.."Damage", school.." damage", 1500)
    stat(prefix.."Resistance", school.." resistance", 400)
end
for _, key in ipairs({"crit","hit","rangedHit","rangedCrit","spellHit","spellCrit","haste",
    "rangedHaste","spellHaste","offHandHit","offHandExpertise","rangedExpertise",
    "expertise","dodge","block","parry","defense"}) do
    stat(key.."Rating", G.stats[key].label.." rating", 500)
end
