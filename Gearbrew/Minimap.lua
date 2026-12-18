-- A native launcher. No inventory, catalog or character reads on startup,
-- hover or drag. The game moves the button until it is dropped on the rim.
local _,G = ...
local M = {}
G.Minimap = M

local button,map,settings
local defaultAngle = 145
local dragging

local function place()
    if dragging then return end
    local angle = settings.minimapAngle
    if type(angle)~="number" or not (angle>=0 and angle<360) then angle=defaultAngle end
    local width,height = map:GetSize()
    local radius = math.min(width or 0,height or 0)/2 - 2
    if radius<=0 then return end
    local rad = math.rad(angle)
    local dx = radius*math.cos(rad)
    button:ClearAllPoints()
    button:SetPoint("CENTER",map,"CENTER",dx,radius*math.sin(rad))
end

local function finishDrag(self)
    if not dragging then return end
    self:StopMovingOrSizing()
    self:SetUserPlaced(false)
    dragging = false
    -- The button inherits the map's scale. Both centers share UI units.
    local x,y = self:GetCenter()
    local cx,cy = map:GetCenter()
    if x and y and cx and cy and (x~=cx or y~=cy) then
        settings.minimapAngle = math.deg(math.atan2(y-cy,x-cx)) % 360
    end
    place()
end

local function paint(b)
    local icon = b:CreateTexture(nil,"ARTWORK")
    icon:SetSize(32,32)
    icon:SetPoint("CENTER")
    icon:SetTexture("Interface\\AddOns\\Gearbrew\\Media\\Gearbrew.tga")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight","ADD")
end

function M.visible()
    if button then return button:IsShown() end
end

function M.toggle(reset)
    if not button then return end
    finishDrag(button)
    if reset then settings.minimapAngle=nil end
    settings.minimapHidden = not reset and button:IsShown() or nil
    button:SetShown(not settings.minimapHidden)
    if reset then place() end
end

function M.attach(db,toggleWindow)
    if button then return end
    local container = MinimapCluster and MinimapCluster.MinimapContainer
    map = Minimap or (container and container.Minimap)
    if not map then return end
    settings = db
    settings.minimapNameHidden = nil -- retired scroll preference
    button = CreateFrame("Button","GearbrewMinimapButton",map)
    button:SetSize(28,28)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(map:GetFrameLevel()+12)
    button:EnableMouse(true)
    button:SetMovable(true)
    button:RegisterForClicks("LeftButtonUp")
    button:RegisterForDrag("LeftButton")
    paint(button)
    local moved
    button:SetScript("OnMouseDown",function() moved=false end)
    button:SetScript("OnClick",function(self,key)
        G.Widgets.leave(self)
        if not moved and key=="LeftButton" then toggleWindow() end
    end)
    button:SetScript("OnDragStart",function(self)
        G.Widgets.leave(self)
        dragging,moved = true,true
        self:StartMoving()
    end)
    button:SetScript("OnDragStop",finishDrag)
    button:SetScript("OnHide",function(self)
        G.Widgets.leave(self)
        finishDrag(self)
    end)
    button:SetScript("OnEnter",function(self)
        if dragging then return end
        GameTooltip:SetOwner(self,"ANCHOR_BOTTOM")
        GameTooltip:SetText("Gearbrew",1,.82,0)
        GameTooltip:AddLine("Left-click to "..(G.state and G.state.open and "close" or "open").." Gearbrew.",1,1,1)
        GameTooltip:AddLine("Drag to move around the minimap.",1,1,1)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave",G.Widgets.leave)
    button:SetScript("OnShow",place)
    map:HookScript("OnSizeChanged",place)
    place()
    button:SetShown(settings.minimapHidden~=true)
end
