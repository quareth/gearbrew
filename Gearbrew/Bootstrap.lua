local addon, G = ...
local events = CreateFrame("Frame")
local function secret(v)
    return issecretvalue and issecretvalue(v)
end

local function comparison(tip,parent)
    local pair=parent and parent.shoppingTooltips
    return pair and (tip==pair[1] or tip==pair[2])
end

-- Shopping tooltips can have their own ID or hyperlink but no GetItem()
-- result. Never borrow the inspected item's identity from the main frame.
local function identity(tip,data)
    if secret(data) or type(data)~="table" or secret(data.id) or secret(data.hyperlink)
        or secret(data.guid) then return end
    local id,link=data.id,data.hyperlink
    if (not link or link=="") and tip.GetItem then
        local ok,_,value=pcall(tip.GetItem,tip)
        if not ok or secret(value) then return end
        link=value
    end
    if not id and (not link or link=="") and data.guid and C_Item and C_Item.GetItemLinkByGUID then
        local ok,value=pcall(C_Item.GetItemLinkByGUID,data.guid)
        if not ok or secret(value) then return end
        link=value
    end
    if link and type(link)~="string" then return end
    local linked=link and tonumber(link:match("^item:(%d+)") or link:match("|Hitem:(%d+)"))
    if linked and id and linked~=id then return end
    id=id or linked
    if type(id)=="number" and id>0 and id<100000000 and id%1==0 then return id,link end
end

-- One section per native tooltip. WoW clears and reuses each frame when
-- switching items or rebuilding a comparison after an item data update.
local hooked
local function installHint()
    if hooked or not TooltipDataProcessor or not TooltipDataProcessor.AddTooltipPostCall or
        not Enum or not Enum.TooltipDataType then return end
    local shown={}
    local function clear(tip) shown[tip]=false end
    local function mark(tip)
        if not tip.HookScript then return end
        if shown[tip]==nil then tip:HookScript("OnTooltipCleared",clear) end
        shown[tip]=true
    end
    local function hint(tip, data)
        local st = G.state
        if not st or not st.open or not st.s or st.pending or st.paused or not tip or shown[tip] then return end
        local comparing=tip==ShoppingTooltip1 or tip==ShoppingTooltip2 or tip==ItemRefShoppingTooltip1
            or tip==ItemRefShoppingTooltip2 or comparison(tip,GameTooltip) or comparison(tip,ItemRefTooltip)
        if not comparing and tip~=GameTooltip and tip~=ItemRefTooltip then return end
        local owner=G.Widgets.itemOwner
        if tip==GameTooltip and owner and tip:IsOwned(owner) then
            -- The first SetHyperlink is followed by the row's own notes.
            -- On a later native rebuild, reattach them without showing the
            -- frame again or triggering a second comparison.
            mark(tip)
            if G.Widgets.redrawItem and owner.lines and G.Client.safe() then
                local id=identity(tip,data)
                if id and owner.wishKey=="item:"..id then G.Widgets.redrawItem(tip,owner) end
            end
            return
        end
        if not G.Client.safe() then return end
        local id,link=identity(tip,data)
        if not id then return end
        local key="item:"..id
        local cached=st.hints and not comparing and st.hintsById and st.hintsById[id]
        local exact=cached and link and link==cached.link
        if not comparing and not exact and not (st.c.byId and st.c.byId[id]) and not st.wishlist.marked[key]
            and not (st.targetItems and st.targetItems[key]) and not (st.savedItems and st.savedItems[key]) then return end
        mark(tip)
        G.Widgets.itemHeading(tip,st,key,true)
        if exact then tip:AddLine(cached.text,1,1,1,true) end
    end
    hooked = pcall(TooltipDataProcessor.AddTooltipPostCall, Enum.TooltipDataType.Item, hint)
end

local function watch(open)
    events:UnregisterAllEvents()
    if not open then return end
    events:RegisterEvent("PLAYER_REGEN_DISABLED")
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    events:RegisterEvent("ITEM_DATA_LOAD_RESULT")
    for _, event in ipairs(G.Client.events) do
        if event:match("^UNIT_") then
            pcall(events.RegisterUnitEvent, events, event, "player")
        else
            pcall(events.RegisterEvent, events, event)
        end
    end
    installHint()
end

local function catalog()
    if not GearbrewCatalog then
        local load = C_AddOns and C_AddOns.LoadAddOn or LoadAddOn
        if load then pcall(load,"Gearbrew_Catalog") end
    end
    local c = GearbrewCatalog
    if type(c) ~= "table" or c.build ~= "1.60.1.71427" or type(c.index) ~= "table" or
        type(c.items) ~= "table" or type(c.index.all) ~= "table" then return end
    -- One client build per session. Use the reviewed numeric corrections
    -- once, leaving the acquisition snapshot and its provenance untouched.
    if not c.clientBuild then
        local safe,_,build,version=G.Client.safe()
        if not safe then return end
        local revision=G.Client.catalogBuild(build,version)
        if not revision then return end
        if revision=="71542" and c.apply71542 then
            c:apply71542()
            c.dataBuild="71542"
        else
            c.dataBuild="71427"
        end
        c.clientBuild=build
        c.apply71542=nil
    end
    return c
end

local function toggleWindow()
    G.action(G.state and G.state.open and "close" or "open")
end

local function slash(text)
    if secret(text) then return end
    if text:match("^%s*minimap%s*$") then return G.Minimap.toggle() end
    if text:match("^%s*minimap%s+reset%s*$") then return G.Minimap.toggle(true) end
    if text:match("^%s*reset%s*$") then
        if not G.state or not G.state.open then G.action("open") end
        G.UI.center()
        return
    end
    local link = text:match("|Hitem:%d+[^|]*|h.-|h") or text:match("^%s*(%d+)%s*$")
    if link then G.action("open",link) else toggleWindow() end
end

events:SetScript("OnEvent",function(_,event,a,b)
    if event == "ADDON_LOADED" then
        if secret(a) or a ~= addon then return end
        events:UnregisterAllEvents()
        local storage = G.start(GearbrewDB, {watch=watch, catalog=catalog, after=C_Timer.NewTimer})
        if not storage.readOnly then GearbrewDB = storage end
        SLASH_GEARBREW1, SLASH_GEARBREW2 = "/gearbrew", "/gc"
        SlashCmdList.GEARBREW = slash
        G.Minimap.attach(storage,toggleWindow)
    elseif event == "ITEM_DATA_LOAD_RESULT" then
        if not secret(a) and not secret(b) then G.event(event,a,b) end
    else
        G.event(event)
    end
end)
events:RegisterEvent("ADDON_LOADED")
