-- Q1 shared behavioral contract across every role and both factions. These are
-- synthetic baselines, not evidence of talent conversions in the game.
local G = ...
local trees, classes = 0,0
local c = {index={stat={crit={"silk","plate","denied"}}, slot={},effect={}},
    items={
        silk={key="silk",slot=5,armorType="Cloth",stats={crit=1},sources={{kind="Dungeon",label="Boss"}}},
        plate={key="plate",slot=5,armorType="Plate",stats={crit=3}},
        denied={key="denied",slot=5,level=61,stats={crit=9}},
    }}
-- Independent searches from C3. None of these examples establishes a minimum.
local examples={
    DRUID={"spellHit","attackPower","dodge","mp5"},
    HUNTER={"pet","rangedHit","stamina"},
    MAGE={"intellect","fireDamage","conditionalCrit"},
    PALADIN={"healing","block","speed"},
    PRIEST={"absorb","mana","shadowDamage"},
    ROGUE={"poison","hit","speed"},
    SHAMAN={"natureDamage","attackPower","mp5"},
    WARLOCK={"periodic","pet","spellCrit"},
    WARRIOR={"strength","attackPower","blockValue"},
}
local function exercise(s,prop,role)
    local p, item=G.blank(role), {key="example",slot=2,stats={},effects={}}
    local fixture={items={example=item},index={stat={},effect={}}}
    if G.stats[prop] then
        p.query.stat=prop
        s.stats[prop]=0
        item.stats[prop]=1
        fixture.index.stat[prop]={"example"}
    else
        assert(G.effects[prop])
        p.query.effect=prop
        item.effects[prop]=true
        fixture.index.effect[prop]={"example"}
    end
    local rows=G.page(s,p,fixture)
    assert(#rows==1 and rows[1].item==item and not next(p.goals))
    if G.stats[prop] then assert(rows[1].result.totals[prop]==1)
    else assert(rows[1].result.effects[prop]) end
end
local roles = 0
for class, names in pairs(G.roles) do
    classes = classes+1
    trees = trees+#names-(class=="DRUID" and 1 or 0)
    for index,role in ipairs(names) do
        roles = roles+1
        local shortcuts,presets=G.choices(class, role)
        assert(#shortcuts>=3 and #presets>=3)
        for _,k in ipairs(shortcuts) do assert(G.stats[k]) end
        for _,example in ipairs(presets) do
            assert(G.readPlan(example.plan,class))
            assert(not next(example.plan.goals))
        end
        for _, faction in ipairs({"Alliance","Horde"}) do
            local s = {level=60,class=class,spec=role,faction=faction,stats={crit=19,armor=300},
                       equipped={},owned={}}
            exercise(s,examples[class][index],role)
            for _,activity in ipairs(G.activities) do
                local p=G.blank(role)
                p.activity=activity
                p.query.stat="crit"
                p.goals.crit={mode="min",value=20}
                p.primary="crit"
                local rows = G.page(s,p,c)
                local canPlate=class=="PALADIN" or class=="WARRIOR"
                assert(#rows==(canPlate and 2 or 1))
                assert(rows[#rows].item.key=="silk")
                s.equipped[5]={key="mixed",slot=5,stats={armor=50}}
                p.preview[5]="silk"
                local st={s=s,p=p}
                local db=G.database()
                assert(not G.editBuild(st,db,"save","experiment"))
                p.goals.crit.value=99
                assert(not G.editBuild(st,db,"load","experiment"))
                local result=G.evaluate(s,st.p,c,{})
                assert(result.full and result.totals.crit==20 and result.delta.armor==-50)
                assert(st.p.activity==activity and s.equipped[5].key=="mixed")
                s.equipped={}
            end
        end
    end
end
assert(classes==9 and trees==27 and roles==28)

-- C1–C5, Q1. Search the release snapshot with role examples, including
-- uncertain contributions and prerequisites. A clue is not a net change.
assert(loadfile("Gearbrew_Catalog/Data.lua"))()
local real=GearbrewCatalog
for key in pairs(real.index.stat) do assert(G.stats[key],"Missing stat control "..key) end
for key in pairs(real.index.effect) do assert(G.effects[key],"Missing effect control "..key) end
for class, names in pairs(G.roles) do
    for n,role in ipairs(names) do
        local first,presets=G.choices(class,role)
        local sample=examples[class][n]
        for _,side in ipairs({"Alliance","Horde"}) do
            local s={level=60,class=class,spec=role,faction=side,stats={},owned={},equipped={}}
            local p=G.blank(role)
            if G.stats[sample] then p.query.stat=sample else p.query.effect=sample end
            local function check(p)
                local rows,cursor
                repeat
                    rows,cursor=G.page(s,p,real,cursor)
                until #rows>0 or not cursor
                assert(#rows>0,class.." "..role.." "..(p.query.stat or p.query.effect))
                for _,row in ipairs(rows) do
                    assert(G.eligible(s,row.item)~=false and row.source)
                end
            end
            check(p)
            check(presets[n].plan)
            if n==1 then
                for _,entry in ipairs(presets) do check(entry.plan) end
            end
        end
    end
end
