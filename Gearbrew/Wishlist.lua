local _,G = ...
local Wishlist={}
G.Wishlist=Wishlist

-- A wish identifies something to acquire. The same item can appear as a
-- catalog entry, a link and several physical copies with different enchants.
local function valid(key)
    if type(key)~="string" or #key>24 then return false end
    local id=key:match("^item:([1-9]%d*)$") or key:match("^enchant:([1-9]%d*)$")
    if not id then
        local slot
        id,slot=key:match("^enchant:([1-9]%d*):([1-9]%d?)$")
        if not slot or not G.slots[tonumber(slot)] then return false end
    end
    return #id<=8
end

function Wishlist.key(item)
    if item.kind=="enchant" then
        if valid(item.key) and item.key:match("^enchant:") then return item.key end
    elseif type(item.id)=="number" and item.id>0 and item.id<100000000 and item.id%1==0 then
        return "item:"..item.id
    end
end

-- Store only the ordered keys per character. The membership index is
-- transient, so painting a star never walks the wishlist or catalog.
function Wishlist.open(db)
    local list={order={},marked={}}
    if db.readOnly or db.wishlist~=nil and type(db.wishlist)~="table" then
        list.readOnly=true
        return list
    end
    for _,key in ipairs(db.wishlist or {}) do
        if valid(key) and not list.marked[key] then
            list.order[#list.order+1]=key
            list.marked[key]=true
        end
    end
    db.wishlist=list.order
    return list
end

function Wishlist.toggle(list,key)
    if list.readOnly or not valid(key) then return end
    local order=list.order
    if list.marked[key] then
        for i=#order,1,-1 do
            if order[i]==key then table.remove(order,i) break end
        end
        list.marked[key]=nil
    else
        order[#order+1]=key
        list.marked[key]=true
    end
    return true
end

-- Resolve only the page the player opened. A missing entry can still be
-- removed. Client-only items are hypothetical, never evidence of ownership.
function Wishlist.resolve(s,c,key)
    local id=tonumber(key:match("^item:(%d+)$"))
    local item=G.resolve(c,s,id and c.byId and c.byId[id] or key)
    if item then return item end
    if not id then
        return {key=key,kind="enchant",name="Enchant #"..key:match("%d+")}, "This enchant is unavailable."
    end
    if G.Client.item then
        item=G.Client.item(id,nil,c)
        if item and item.id==id then
            item.key=key
            s.shared=s.shared or {}
            s.shared[key]=item
            return item
        end
    end
    return {key=key,id=id}, "Item data unavailable. Refresh when cached."
end
