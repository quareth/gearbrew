-- GB1 exchanges an outfit and a plan. Never serialize Lua, inventory keys,
-- hyperlinks, character data, computed stats or untrusted item properties.
local _, G = ...
G.shareLimit = 4096
local invalid = "Invalid build code. Copy the entire code from Gearbrew."
local function checksum(s)
    local a,b = 1,0
    for i=1,#s do
        a = (a+s:byte(i))%65521
        b = (b+a)%65521
    end
    return string.format("%04x%04x",b,a)
end

local function split(s,sep,limit)
    local t,start = {},1
    while #t<limit do
        local i = s:find(sep,start,true)
        if not i then t[#t+1]=s:sub(start) return t end
        t[#t+1]=s:sub(start,i-1)
        start=i+1
    end
end

local function names(t)
    local list={}
    for key in pairs(t) do list[#list+1]=key end
    table.sort(list)
    return table.concat(list,",")
end

local function readNames(input)
    local set={}
    if input=="" then return set end
    for key in (input..","):gmatch("([^,]*),") do
        if key=="" or set[key] then return end
        set[key]=true
    end
    return set
end

local function encodeName(name)
    return (name:gsub(".",function(ch) return string.format("%02x",ch:byte()) end))
end

-- Reject truncated UTF-8, surrogate code points, overlong encodings and
-- formatting escapes before putting someone else's name in a FontString.
local function decodeName(hex)
    if #hex>160 or #hex%2~=0 or hex:find("[^%x]") then return end
    local name=hex:gsub("%x%x",function(pair) return string.char(tonumber(pair,16)) end)
    if G.buildName(name)~=name then return end
    local i=1
    while i<=#name do
        local a,b=name:byte(i,i+1)
        local n=a<128 and 0 or a<194 and -1 or a<224 and 1 or a<240 and 2 or a<245 and 3 or -1
        if n<0 or i+n>#name then return end
        if a==224 and b<160 or a==237 and b>=160 or a==240 and b<144 or a==244 and b>=144 then return end
        for j=i+1,i+n do
            local byte=name:byte(j)
            if byte<128 or byte>191 then return end
        end
        i=i+n+1
    end
    return name
end

local function portable(item,c)
    if not item then return "0" end
    if not item.id or item.variant and not item.suffix or item.unidentified then return end
    local token=tostring(item.id)
    if not token:match("^[1-9]%d*$") or #token>8 then return end
    if item.suffix then token=token.."~"..item.suffix end
    if item.enchant then
        local effect=c.items[item.enchant]
        local enchant=item.enchant:match("^enchant:(%d+)$") or item.enchant:match("^enchant:(%d+):%d+$")
        if not enchant or not effect or effect.kind~="enchant" then return end
        token=token.."."..enchant
    end
    return token
end

function G.exportBuild(s,p,c,r,name)
    if not s or s.compatible==false or not r or s.incompleteGear then
        return nil,"Refresh and resolve any unavailable gear before exporting."
    end
    if not name or name=="" then name=p.role or "Shared build" end
    name=G.buildName(name)
    if not name or not decodeName(encodeName(name)) then
        return nil,"Choose a build name without formatting (1–80 bytes)."
    end
    local gear,goals={},{}
    for slot,title in ipairs(G.slots) do
        local item=r.equipment[slot]
        local token=portable(item,c)
        if not token then
            return nil,title.." cannot be shared. Check the item variant or enchant and refresh."
        end
        gear[slot]=(p.locks[slot] and "L" or "")..token
    end
    for _,key in ipairs(G.statKeys) do
        local g=p.goals[key]
        if g then
            if g.mode=="min" and g.value>1e9 then return nil,"Target too large to share." end
            goals[#goals+1]=key.."="..(g.mode=="max" and "M" or string.format("%.17g",g.value))
        end
    end
    local q=p.query
    local effect=(q.effect or "")..(q.situation and "~"..q.situation or "")
    local filter=table.concat({q.stat or "",q.slot or "",effect,q.sort or "default",
        q.allGoals and "1" or "0"},",")
    -- Preserve the five-field GB1 encoding for plans without a material.
    if q.armorType then filter=filter..","..q.armorType end
    local body=table.concat({"GB1",s.class,(p.role or ""):gsub(" ","_"),encodeName(name),p.activity,
        table.concat(gear,","),p.primary or "",table.concat(goals,","),names(p.required),filter,
        q.sources and names(q.sources) or "*"},":")
    if #body+9>G.shareLimit then return nil,"Build exceeds the share code limit." end
    return body..":"..checksum(body)
end

local function readPlan(f,class)
    local p=G.blank(f[3]~="" and f[3]:gsub("_"," ") or nil)
    p.activity,p.primary=f[5],f[7]~="" and f[7] or nil
    if f[8]~="" then
        local goals=split(f[8],",",#G.statKeys)
        if not goals then return end
        for _,entry in ipairs(goals) do
            local key,v=entry:match("^(%w+)=(.+)$")
            if not G.stats[key] or p.goals[key] then return end
            if v=="M" then p.goals[key]={mode="max"}
            else
                local n=#v<=24 and tonumber(v)
                if not n or n<0 or n>1e9 or string.format("%.17g",n)~=v then return end
                p.goals[key]={mode="min",value=n}
            end
        end
    end
    p.required=readNames(f[9])
    local q=split(f[10],",",6)
    if not q or #q<5 or not q[5]:match("^[01]$") then return end
    p.query.armorType=q[6]
    if q[1]~="" then p.query.stat=q[1] end
    if q[2]~="" then
        if not q[2]:match("^%d%d?$") then return end
        p.query.slot=tonumber(q[2])
    end
    local effect,situation=q[3]:match("^([^~]*)~(.*)$")
    p.query.situation=situation
    effect=effect or q[3]
    if effect~="" then p.query.effect=effect end
    p.query.sort,p.query.allGoals=q[4],q[5]=="1"
    if f[11]~="*" then
        p.query.sources=readNames(f[11])
        if not p.query.sources then return end
    end
    return G.readPlan(p,class)
end

-- Outside the catalog, ask the receiving client about the item and optional
-- random property, including equip permissions. This never grants ownership.
function G.sharedItems(s,p,c)
    local missing={}
    s.shared=s.shared or {}
    for slot,choice in pairs(p.preview) do
        local key=type(choice)=="table" and choice.key or choice
        local digits,extra=key:match("^shared:([1-9]%d*)(.*)$")
        -- A local outfit may contain a worn variant, a linked item, or a
        -- copy no longer in the bags. Recheck its exact reference locally.
        -- The GB1 parser never accepts these personal keys over the wire.
        local ref=G.localItemRef(key)
        if ref and not G.resolve(c,s,key) then
            local id=tonumber(ref:match("^item:(%d+)"))
            if not G.Client.item then return nil,"Cannot verify "..G.slots[slot].."." end
            local item,why=G.Client.item(ref,nil,c)
            if not item and why=="Uncached item" then missing[id]=true
            elseif not item or item.id~=id then return nil,"Cannot verify "..G.slots[slot].." #"..id.."."
            else
                item.key=key
                s.shared[key]=item
            end
        elseif digits and #digits<=8 and not s.shared[key] then
            local suffix=extra:match("^~(%-?[1-9]%d*)$")
            if extra~="" and (not suffix or #suffix>8) then return nil,invalid end
            local id=tonumber(digits)
            local ref=suffix and ("item:"..digits..":0:::::"..suffix) or id
            if not G.Client.item then return nil,"Item #"..digits.." is unavailable." end
            local item,why=G.Client.item(ref,nil,c)
            if not item and why=="Uncached item" then missing[id]=true
            elseif not item or item.id~=id or item.suffix~=suffix or item.variant and not suffix or item.enchant then
                return nil,"Cannot verify "..G.slots[slot].." #"..digits.."."
            else
                item.key=key
                s.shared[key]=item
            end
        end
    end
    return missing
end

function G.importBuild(s,current,c,code)
    if type(code)~="string" or #code>G.shareLimit then return nil,invalid end
    code=code:match("^%s*(.-)%s*$")
    if not code:match("^GB1:") then return nil,"Expected a GB1 build code. Check the addon version." end
    local body,hash=code:sub(1,-10),code:sub(-8)
    if code:sub(-9,-9)~=":" or checksum(body)~=hash then return nil,invalid end
    local f=split(body,":",11)
    if not f or #f~=11 or not G.roles[f[2]] then return nil,invalid end
    if f[2]~=s.class then return nil,"This build is for "..f[2].." characters." end
    if s.compatible==false or not c.byId then return nil,"Check the game build and enable Gearbrew_Catalog." end
    local name=decodeName(f[4])
    local p=readPlan(f,s.class)
    local gear=split(f[6],",",#G.slots)
    if not p or not name or not gear or #gear~=#G.slots then return nil,invalid end
    -- Only the recipient can opt into bag and bank reads.
    p.query.ownedOnly=current.query.ownedOnly
    for slot,token in ipairs(gear) do
        local locked,base,extra=token:match("^(L?)(%d+)(.*)$")
        if not base or #base>8 or #base>1 and base:sub(1,1)=="0" then return nil,invalid end
        local id=tonumber(base)
        local key=id==0 and G.emptySlot or c.byId[id] or "shared:"..base
        if extra:sub(1,1)=="~" then
            local suffix,tail=extra:match("^~(%-?[1-9]%d*)(.*)$")
            if id==0 or not suffix or #suffix>8 then return nil,invalid end
            key,extra="shared:"..base.."~"..suffix,tail
        end
        if extra~="" then
            local enchant=extra:match("^%.([1-9]%d*)$")
            if not enchant or #enchant>8 or id==0 then return nil,invalid end
            local effect="enchant:"..enchant
            if c.items[effect..":"..slot] then effect=effect..":"..slot end
            if not c.items[effect] then return nil,"Unknown enchant on "..G.slots[slot].."." end
            p.preview[slot]={key=key,enchant=effect}
        else p.preview[slot]=key end
        if locked=="L" then p.locks[slot]=true end
    end
    -- Stage all reads away from the active plan. A bad or incomplete code
    -- must never leave a partially imported outfit or changed lock behind.
    local staged=setmetatable({shared={}},{__index=s})
    local missing,why=G.sharedItems(staged,p,c)
    if not missing then return nil,why end
    if next(missing) then return nil,"Loading item data…",missing end
    -- Let the normal two-hand rule displace the shield, so restoring the
    -- main hand in Equipment brings the shield back in the same click.
    local hand=p.preview[16]
    local main=G.resolve(c,staged,type(hand)=="table" and hand.key or hand)
    if main and main.twoHand and p.preview[17]==G.emptySlot and not p.locks[17] and not current.locks[17] then
        p.preview[17]=nil
    end
    for slot in pairs(current.locks) do
        local identity=G.lockIdentity(s,current,slot)
        if current.lockKeys[slot]~=identity or identity~=G.lockIdentity(staged,p,slot) then
            local old=not current.preview[slot] and s.equipped[slot]
            local token=old and portable(old,c)
            if current.lockKeys[slot]~=identity or not token or token~=gear[slot]:gsub("^L","") then
                return nil,"Unlock "..G.slots[slot].." to import this outfit."
            end
            p.preview[slot]=nil
        end
        p.locks[slot]=true
    end
    for slot in pairs(p.locks) do p.lockKeys[slot]=G.lockIdentity(staged,p,slot) end
    local result,reason=G.evaluate(staged,p,c,{},nil,true)
    if not result then return nil,reason end
    s.shared=staged.shared
    return p,name
end
