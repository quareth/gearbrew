-- A static portrait and the nineteen Camelot equipment positions. Slot faces
-- reflect the evaluator's exact arrangement, including a displaced off hand.
local _, G = ...
local W = G.Widgets
local Sheet = {}
G.Sheet = Sheet
local left = {1,2,3,15,5,4,19,9}
local right = {10,6,7,8,11,12,13,14}
local slots, panel, portrait, role, level, count, goals, heading, wishlist = {}
local emptyTextures = {}
local scenery = {}

-- DressUpTexturePath is the same local race backdrop used by the paper doll.
-- Missing art leaves the base panel fully usable.
local function backdrop(race)
    if not race or not DressUpTexturePath or race==scenery.race then return end
    local prefix = DressUpTexturePath(race)
    if not prefix then return end
    for i,t in ipairs(scenery) do t:SetTexture(prefix..i) end
    scenery.race = race
end

-- Camelot Char-Paperdoll-Parts is a 256 x 128 sheet. These are its inward
-- facing left, right and weapon sockets. Keep the 36 px click targets.
local function socket(b,x,y,w,h,u,v,tw,th)
    local plate = W.art(b,"BACKGROUND",x,y,w,h)
    plate:SetTexture("Interface\\CharacterFrame\\Char-Paperdoll-Parts")
    plate:SetTexCoord(u/256,(u+tw)/256,v/128,(v+th)/128)
end

local function slotButton(slot,x,y,enter)
    local b = W.place(CreateFrame("Button",nil,panel),x,y,36,36)
    slots[slot] = b
    b.slot = slot
    if slot>=16 and slot<=18 then socket(b,-2,-2,40,49,172,1,42,53)
    elseif x<124 then socket(b,-8,-2,46,40,53,76,49,44)
    else socket(b,-2,-2,46,40,1,76,50,44) end
    b.focus = W.art(b,"OVERLAY",-2,-2,40,40)
    b.focus:SetTexture("Interface\\Common\\WhiteIconFrame")
    b.focus:SetVertexColor(1,.79,.22)
    b.focus:Hide()
    W.art(b,"BORDER",-2,-2,40,40,"UI-Character-Info-GearSlot")
    W.icon(b,1,1,34)
    b.mark = W.text(b,20,19,15,16,"GameFontNormal","CENTER")
    b.markBG = W.fill(b,20,20,15,15,.03,.02,.01,.95)
    b.markBG:SetDrawLayer("OVERLAY",1)
    b.mark:SetDrawLayer("OVERLAY",2)
    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square","ADD")
    b:RegisterForClicks("LeftButtonUp","RightButtonUp")
    b:SetScript("OnClick",W.click)
    b:SetScript("OnEnter",enter)
    b:SetScript("OnLeave",W.leave)
end

local function build(parent,enter)
    panel = W.place(CreateFrame("Frame",nil,parent),252,90,248,454)
    W.fill(panel,0,0,248,454,.46,.22,.038,.035)
    for i=1,4 do
        local x,y = (i-1)%2,math.floor((i-1)/2)
        local t = W.art(panel,"BORDER",x*178,30+y*237,x==0 and 178 or 70,y==0 and 237 or 145)
        t:SetTexCoord(x==0 and .25 or 0,x==0 and 1 or .295,0,y==0 and 1 or .61)
        t:SetDesaturated(true)
        t:SetVertexColor(.75,.49,.28)
        t:SetAlpha(.13)
        scenery[i] = t
    end
    W.fill(panel,8,29,232,1,.32,.14,.05,.6)
    heading=W.ink(panel,7,1,234,27,"QuestTitleFont","CENTER")
    -- The portrait is always the player, not an appearance projection.
    portrait = W.medallion(panel,76,62,96)
    role = W.ink(panel,46,182,156,24,"Fancy16Font","CENTER")
    level = W.ink(panel,46,205,156,20,"GameFontHighlight","CENTER")
    W.flourish(panel,60,232,128)
    count = W.ink(panel,46,251,156,22,"GameFontHighlight","CENTER")
    W.ink(panel,46,277,156,20,"GameFontNormalSmall","CENTER"):SetText("+ Preview    L Locked")
    goals=W.button(panel,62,301,124,"Goals…")
    wishlist=W.button(panel,62,330,124,"Wishlist")
    for i=1,8 do
        slotButton(left[i],8,36+(i-1)*41,enter)
        slotButton(right[i],204,36+(i-1)*41,enter)
    end
    for i=16,18 do slotButton(i,65+(i-16)*41,367,enter) end
    W.ink(panel,2,415,244,24,"GameFontHighlightSmall","CENTER"):SetText("Browse a slot  •  Right-click to lock")
end

local portraitSnapshot
function Sheet.hide(keepEquipment)
    if not keepEquipment then portraitSnapshot=nil end
    if not panel or not panel:IsShown() then return end
    for _,b in ipairs(slots) do
        W.leave(b)
        b.lines,b.link,b.run,b.wishKey = nil,nil,nil,nil
    end
    panel:Hide()
end

function Sheet.show(parent,st,enter,describe,activate,openGoals,openWishlist)
    if not panel then build(parent,enter) end
    local s,p,r = st.s,st.p,st.result
    local fit=st.tab=="Equipment" and st.fit
    heading:SetText(st.selectedBuild or st.draft or "Equipment")
    goals:SetShown(fit~=nil and openGoals~=nil)
    wishlist:SetShown(fit~=nil and openWishlist~=nil)
    if openWishlist then
        local total=#st.wishlist.order
        W.caption(wishlist,st.panel=="wishlist" and "Back to items" or total>0 and "Wishlist • "..total or "Wishlist")
        wishlist.run=openWishlist
    end
    if openGoals then
        local n=0
        for _ in pairs(p.goals) do n=n+1 end
        for _ in pairs(p.required) do n=n+1 end
        local editing=st.panel=="goals" or st.panel=="combinations"
        W.caption(goals,editing and "Back to items" or n>0 and "Goals • "..n or "Goals…")
        goals.run=function()
            if editing then G.action("panel") else openGoals() end
        end
    end
    W.place(panel,fit and 17 or 252,fit and 60 or 90,248,454)
    backdrop(s.race)
    -- Keep the native portrait through paging and preview-only redraws.
    -- A new snapshot, pause, tab switch or close invalidates it.
    if portraitSnapshot~=s then
        portrait:SetTexCoord(0,1,0,1)
        local painted = G.Client.portrait and G.Client.portrait(portrait)
        portraitSnapshot=painted and s or nil
        if not painted and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[s.class] then
            portrait:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
            portrait:SetTexCoord(unpack(CLASS_ICON_TCOORDS[s.class]))
            painted = true
        end
        portrait:SetShown(painted or false)
        portrait.ring:SetShown(painted or false)
    end
    role:SetText(p.role or s.spec or "General")
    local class = s.className or s.class
    level:SetText("Level "..s.level.." "..class)
    local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[s.class]
    if color then level:SetTextColor(.38*color.r,.29*color.g,.31*color.b)
    else level:SetTextColor(.28,.14,.06) end
    local changes = 0
    local equipment = r and r.equipment or s.equipped
    for slot,b in ipairs(slots) do
        b.focus:SetShown(fit and fit.slot==slot or false)
        local item = equipment[slot]
        local changed = r and s.equipped[slot]~=item
        if changed then changes = changes+1 end
        local locked = p.locks[slot]
        local stale = st.staleLocks and st.staleLocks[slot]
        local mark = stale and "!" or locked and "L" or changed and "+" or ""
        b.mark:SetText(mark)
        if stale then b.mark:SetTextColor(1,.48,.32)
        elseif locked then b.mark:SetTextColor(1,.83,.33)
        elseif changed then b.mark:SetTextColor(.82,.94,1) end
        b.markBG:SetShown(mark~="")
        local icon,link,lines = describe(slot,item,changed,locked,stale)
        if not item then
            if not emptyTextures[slot] and G.Client.slotTexture then
                emptyTextures[slot] = G.Client.slotTexture(slot)
            end
            icon = emptyTextures[slot] or "Interface\\Buttons\\UI-EmptySlot"
        end
        W.setIcon(b,item,icon)
        -- Tint only empty silhouettes. Restore the original colors as soon
        -- as the player previews an item in this slot.
        if b.vacant~=(not item) then
            b.vacant=not item
            b.icon:SetDesaturated(b.vacant)
            if b.vacant then b.icon:SetVertexColor(1,.83,.57)
            else b.icon:SetVertexColor(1,1,1) end
        end
        b.link,b.lines = link,lines
        b.run = function(key) activate(b.slot,b.link,key) end
    end
    count:SetText(not r and "Showing equipped" or changes==0 and "Equipped" or
        (changes==1 and "1 slot changed" or changes.." slots changed"))
    panel:Show()
end
