-- Presentation only. Ordinary buttons keep the native item visuals separate
-- from Blizzard's scripts for dragging, dressing or equipping items.
local _, G = ...
local W = {}
G.Widgets = W

function W.place(w,x,y,width,height)
    w:ClearAllPoints()
    w:SetPoint("TOPLEFT",x,-y)
    w:SetSize(width,height)
    return w
end

function W.text(parent,x,y,w,h,font,align)
    local t = parent:CreateFontString(nil,"OVERLAY",font or "GameFontHighlight")
    W.place(t,x,y,w,h)
    t:SetJustifyH(align or "LEFT")
    t:SetWordWrap(false)
    return t
end

function W.fill(parent,x,y,w,h,r,g,b,a)
    local t = W.place(parent:CreateTexture(nil,"BACKGROUND"),x,y,w,h)
    t:SetColorTexture(r,g,b,a)
    return t
end

function W.art(parent,layer,x,y,w,h,atlas)
    local t = W.place(parent:CreateTexture(nil,layer),x,y,w,h)
    if atlas and t.SetAtlas and (not C_Texture or not C_Texture.GetAtlasInfo or C_Texture.GetAtlasInfo(atlas)) then
        t:SetAtlas(atlas,false)
    end
    return t
end

-- One small sheet of original ornament. Pixel coordinates follow
-- tools/art/Folio.svg. The parchment grain and lettering come from WoW.
local folio = "Interface\\AddOns\\Gearbrew\\Media\\Folio.tga"
local function crop(t,u,v,width,height)
    t:SetTexCoord(u/512,(u+width)/512,v/256,(v+height)/256)
end

local function ornament(parent,layer,x,y,w,h,u,v,tw,th)
    local t=W.art(parent,layer,x,y,w,h)
    t:SetTexture(folio)
    crop(t,u,v,tw,th)
    return t
end

function W.flourish(parent,x,y,w)
    return ornament(parent,"ARTWORK",x,y,w,14,260,226,248,28)
end

-- The full window, picker and share dialog each have an opaque base. Mirror
-- adjacent crops to keep the quest grain continuous across the wide page.
function W.page(parent)
    local w,h=parent:GetWidth(),parent:GetHeight()
    -- Picker height varies with the number of options. Reposition its
    -- existing textures when it reopens, never allocate a page per menu.
    local parts=parent.paper or {}
    parent.paper=parts
    if parts.height==h then return end
    parts.height=h
    local index=0
    local function piece(layer,x,y,width,height)
        index=index+1
        if not parts[index] then parts[index]=parent:CreateTexture(nil,layer) end
        return W.place(parts[index],x,y,width,height)
    end
    local function inset(n,depth,r,g,b)
        local t=piece("BACKGROUND",n,n,w-2*n,h-2*n)
        t:SetColorTexture(r,g,b,1)
        t:SetDrawLayer("BACKGROUND",depth)
    end
    inset(0,-8,.22,.11,.055)
    inset(2,-7,.76,.53,.26)
    inset(3,-6,.36,.19,.075)
    inset(6,-5,.94,.83,.62)
    local cols=w>600 and 3 or 1
    local mid=math.floor(h*.55)
    for i=1,cols do
        local x=6+math.floor((w-12)*(i-1)/cols)
        local right=6+math.floor((w-12)*i/cols)
        local u1,u2=38/256,250/256
        if i%2==0 then u1,u2=u2,u1 end
        for j,half in ipairs({"TopLeft","BotLeft"}) do
            local top=j==1
            local tile=piece("BACKGROUND",x,top and 6 or mid,right-x,top and mid-6 or h-mid-6)
            tile:SetDrawLayer("BACKGROUND",-4)
            tile:SetTexture("Interface\\QuestFrame\\UI-QuestGreeting-"..half)
            tile:SetTexCoord(u1,u2,top and 96/256 or 0,top and 1 or 131/256)
            tile:SetAlpha(.48)
        end
    end
    for _,x in ipairs({10,w-11}) do piece("BACKGROUND",x,10,1,h-20):SetColorTexture(.37,.18,.06,.65) end
    for _,y in ipairs({10,h-11}) do piece("BACKGROUND",10,y,w-20,1):SetColorTexture(.37,.18,.06,.65) end
    local size=cols==3 and 36 or 23
    for i=0,3 do
        local right,bottom=i%2==1,i>1
        local t=piece("BORDER",right and w-size-8 or 8,bottom and h-size-8 or 8,size,size)
        t:SetTexture(folio)
        crop(t,right and 416 or 328,bottom and 226 or 138,right and -88 or 88,bottom and -88 or 88)
    end
end

function W.ink(...)
    local t=W.text(...)
    t:SetTextColor(.18,.085,.035)
    t:SetShadowOffset(0,0)
    return t
end

function W.difference(t,delta)
    if delta>0 then t:SetTextColor(.015,.265,.12)
    elseif delta<0 then t:SetTextColor(.53,.04,.025)
    else t:SetTextColor(.27,.15,.07) end
end

-- Keep the end caps at their original proportion when a recycled control
-- changes between a half and full row. Only the center strip stretches.
local function strip(b,v)
    if not b.trim then
        b.trim={}
        for i=1,3 do
            local t=b:CreateTexture(nil,"BACKGROUND")
            t:SetTexture(folio)
            b.trim[i]=t
        end
    end
    local w=b:GetWidth()
    if b.trimWidth~=w then
        b.trimWidth=w
        W.place(b.trim[1],0,0,10,24)
        W.place(b.trim[2],10,0,w-20,24)
        W.place(b.trim[3],w-10,0,10,24)
    end
    if b.trimY~=v then
        b.trimY=v
        crop(b.trim[1],260,v,20,44)
        crop(b.trim[2],280,v,208,44)
        crop(b.trim[3],488,v,20,44)
    end
end

function W.edit(parent,x,y,w,limit)
    local e=W.place(CreateFrame("EditBox",nil,parent),x,y,w,24)
    strip(e,92)
    e:SetAutoFocus(false)
    e:SetMaxLetters(limit)
    e:SetFontObject(GameFontHighlight)
    e:SetShadowOffset(0,0)
    e:SetTextColor(.20,.095,.03)
    e:SetTextInsets(8,8,1,1)
    e:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    return e
end

local function maskIcon(parent,face,path)
    if not parent.CreateMaskTexture or not face.AddMaskTexture then return end
    local mask = parent:CreateMaskTexture()
    mask:SetTexture(path,"CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(face)
    face:AddMaskTexture(mask)
end

function W.medallion(parent,x,y,size)
    local face = W.art(parent,"ARTWORK",x,y,size,size)
    maskIcon(parent,face,"Interface\\CharacterFrame\\TempPortraitAlphaMask")
    if size==96 then
        face.ring=ornament(parent,"OVERLAY",x-24,y-24,144,144,0,0,256,256)
    else
        local pad = math.floor(size*.12+.5)
        face.ring = W.art(parent,"OVERLAY",x-pad,y-pad,size+pad*2,size+pad*2)
        face.ring:SetTexture("Interface\\Common\\RingBorder")
    end
    return face
end

function W.click(self,key)
    if self.run then self.run(key) end
end

function W.leave(w)
    if W.itemOwner==w then W.itemOwner,W.redrawItem=nil,nil end
    if GameTooltip and GameTooltip:IsOwned(w) then GameTooltip:Hide() end
end

-- Keep personal notes together on the left, even on wide comparison tips.
function W.itemHeading(tip,state,key,attached)
    if attached then tip:AddLine(" ") end
    tip:AddLine("Gearbrew",1,.82,0)
    local list=state.wishlist
    if not key or not list or list.readOnly then
        tip:AddLine("Wishlist unavailable",.78,.78,.78)
    elseif list.marked[key] then
        tip:AddLine("On wishlist",.48,1,.56)
    else
        tip:AddLine("Not on wishlist",.78,.78,.78)
    end
    if state.targetItems and state.targetItems[key] then
        tip:AddLine("In target build",.46,.87,1)
    end
    local saved=state.savedItems and state.savedItems[key]
    if saved then
        local more=saved.count>1 and " +"..(saved.count-1).." more" or ""
        tip:AddLine("Saved build • "..saved.label..more,1,.89,.61,true)
    end
end

local function paint(b,over,down)
    local active=b.selected
    if b.trim then
        local opacity=active and 1 or not b.wasEnabled and .41 or over and 1 or
            b.tab and .23 or b.primary and 1 or .79
        for _,t in ipairs(b.trim) do
            t:SetAlpha(opacity)
            if down then t:SetVertexColor(.83,.74,.62)
            else t:SetVertexColor(1,1,1) end
        end
    else
        b.wash:SetShown(over or false)
    end
    if active then b.title:SetTextColor(1,.92,.72)
    elseif not b.wasEnabled then b.title:SetTextColor(.41,.30,.20)
    elseif b.primary or over then b.title:SetTextColor(.48,.065,.022)
    else b.title:SetTextColor(.20,.085,.025) end
end

local function enter(b)
    b.hovered=true
    if b.wasEnabled then paint(b,true) end
    if not b.tooltipText then return end
    GameTooltip:SetOwner(b,"ANCHOR_RIGHT")
    GameTooltip:AddLine(b.tooltipText,1,.82,0,true)
    GameTooltip:Show()
end

local function leave(b)
    if not b.hovered then return end
    b.hovered=nil
    W.leave(b)
    paint(b,false)
end

local function down(b) paint(b,true,true) end
local function up(b) paint(b,b:IsMouseOver()) end

function W.enable(b,on,selected)
    on=not not on
    -- An active tab can still be clicked to dismiss its side panel.
    selected=b.tab and (selected or not on)
    if b.wasEnabled==on and b.wasPrimary==b.primary and b.selected==selected then return end
    b.selected=selected
    b.wasEnabled,b.wasPrimary=on,b.primary
    if on then b:Enable() else b:Disable() end
    if b.trim then strip(b,selected and 46 or 0) end
    paint(b,false)
end

function W.caption(b,title)
    local w=b:GetWidth()
    if b.caption==title and b.captionWidth==w then return end
    b.caption,b.captionWidth=title,w
    if b.trim then strip(b,b.trimY) end
    local t=b.title
    t:SetWidth(w-18)
    t:SetText(title)
    -- Morpheus for controls, the client body font for searchable names.
    -- Use a compact label if a long action would lose its last word.
    t:SetFontObject(_G[b.labelFont] or GameFontHighlight)
    if t:IsTruncated() and b.labelFont~="GameFontHighlight" then
        t:SetFontObject(GameFontHighlight)
    end
    t:SetShadowOffset(0,0)
    b.tooltipText=t:IsTruncated() and title or nil
    paint(b,false)
end

function W.button(parent,x,y,w,title,fn,style)
    local b=W.place(CreateFrame("Button",nil,parent),x,y,w,24)
    b.tab,b.primary=style=="tab",style=="primary"
    if style=="option" then
        W.fill(b,8,23,w-16,1,.38,.16,.03,.22)
        b.wash=W.fill(b,0,0,w,24,.44,.17,.025,.14)
        b.labelFont="GameFontHighlight"
    else
        strip(b,0)
        b.labelFont=b.tab and "Fancy16Font" or "Fancy14Font"
    end
    b.title=W.ink(b,9,0,w-18,24,b.labelFont,"CENTER")
    b:SetScript("OnEnter",enter)
    b:SetScript("OnMouseDown",down)
    b:SetScript("OnMouseUp",up)
    b:SetScript("OnLeave",leave)
    b:SetScript("OnHide",leave)
    b:SetScript("OnClick",W.click)
    W.enable(b,true)
    W.caption(b,title)
    b.run=fn
    return b
end

function W.closeButton(parent,fn)
    local b=W.place(CreateFrame("Button",nil,parent),parent:GetWidth()-48,14,34,34)
    b.seal=ornament(b,"ARTWORK",0,0,34,34,260,140,64,64)
    b:SetScript("OnClick",fn)
    b:SetScript("OnEnter",function(self) self.seal:SetVertexColor(1,.84,.62) end)
    b:SetScript("OnLeave",function(self) self.seal:SetVertexColor(1,1,1) end)
    return b
end

-- Keep the authentic quality color on the rim. Use deeper ink of the
-- same hue for names so even white and green items read on pale paper.
local qualityInk={
    [0]={.32,.24,.17}, [1]={.18,.085,.035}, [2]={.055,.265,.094},
    [3]={.035,.18,.39}, [4]={.305,.09,.38}, [5]={.46,.14,.012},
    [6]={.38,.22,.04}, [7]={.38,.22,.04}, [8]={.01,.26,.27},
}

-- Never tint the artwork. The same quality frame is used by slot buttons,
-- search rows and both contributors of a suggested pair.
function W.icon(parent,x,y,size)
    parent.icon = W.art(parent,"ARTWORK",x,y,size,size)
    parent.icon:SetTexCoord(.055,.945,.055,.945)
    maskIcon(parent,parent.icon,"Interface\\Common\\common-iconmask")
    parent.rim = W.art(parent,"OVERLAY",x-1,y-1,size+2,size+2)
    parent.rim:SetTexture("Interface\\Common\\WhiteIconFrame")
end

-- A small edge mark keeps ownership visible without printing inventory
-- details alongside the acquisition clue.
function W.ownershipMark(parent)
    local edge=W.art(parent,"OVERLAY",25,24,11,11)
    local dot=W.art(parent,"OVERLAY",27,26,7,7)
    for i,part in ipairs({edge,dot}) do
        part:SetDrawLayer("OVERLAY",i)
        maskIcon(parent,part,"Interface\\CharacterFrame\\TempPortraitAlphaMask")
    end
    edge:SetColorTexture(.12,.10,.045,1)
    dot:SetColorTexture(.27,.96,.36,1)
    parent.ownedEdge,parent.ownedDot=edge,dot
end

-- Use the client's star artwork so the button works with every locale's
-- font. It has its own click target, independent of the item underneath.
function W.wishButton(parent,enter,activate)
    local b=CreateFrame("Button",nil,parent)
    b.glyph=W.art(b,"ARTWORK",5,9,18,18)
    b.glyph:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
    if b.glyph.SetSpriteSheetCell and RAID_TARGET_TEXTURE_ROWS and RAID_TARGET_TEXTURE_COLUMNS then
        b.glyph:SetSpriteSheetCell(1,RAID_TARGET_TEXTURE_ROWS,RAID_TARGET_TEXTURE_COLUMNS)
    else
        b.glyph:SetTexCoord(0,.25,0,.25)
    end
    b:RegisterForClicks("LeftButtonUp")
    b:SetScript("OnEnter",enter)
    b:SetScript("OnLeave",W.leave)
    b:SetScript("OnHide",W.leave)
    b:SetScript("OnClick",activate)
    b:Hide()
    return b
end

function W.wishState(b,key,marked,width)
    b.key,b.marked=key,marked
    if not key then b:Hide() return end
    W.place(b,width-29,0,28,37)
    b.glyph:SetDesaturated(not marked)
    if marked then b.glyph:SetVertexColor(1,1,1)
    else b.glyph:SetVertexColor(.47,.29,.14) end
    b.glyph:SetAlpha(marked and 1 or .42)
    b:Show()
end

function W.setIcon(w,item,texture)
    w.wishKey=item and G.Wishlist.key(item)
    local color = item and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[item.quality]
    local shown = item~=nil or texture~=nil
    w.icon:SetTexture(texture or (item and 134400))
    w.icon:SetShown(shown)
    w.rim:SetShown(shown)
    if color then w.rim:SetVertexColor(color.r,color.g,color.b)
    else w.rim:SetVertexColor(.63,.55,.41) end
    if w.title then
        local ink=item and qualityInk[item.quality] or qualityInk[1]
        w.title:SetTextColor(ink[1],ink[2],ink[3])
    end
end
