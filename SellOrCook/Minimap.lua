local ADDON, SOC = ...

local ICON = "Interface\\AddOns\\Dhaubtools\\SellOrCook\\Media\\icon.tga"
local atan2 = math.atan2 or function(y, x) return math.atan(y, x) end

local btn = CreateFrame("Button", "SellOrCookMinimapButton", Minimap)
btn:SetSize(31, 31)
btn:SetFrameStrata("MEDIUM")
btn:SetFrameLevel(8)
btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
btn:RegisterForDrag("LeftButton")
btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

local bg = btn:CreateTexture(nil, "BACKGROUND")
bg:SetSize(20, 20)
bg:SetPoint("TOPLEFT", 7, -5)
bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")

local icon = btn:CreateTexture(nil, "ARTWORK")
icon:SetSize(19, 19)
icon:SetPoint("TOPLEFT", 6, -5)
icon:SetTexture(ICON)

local border = btn:CreateTexture(nil, "OVERLAY")
border:SetSize(53, 53)
border:SetPoint("TOPLEFT")
border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

local function UpdatePosition()
    local angle = math.rad((SOC.db and SOC.db.minimap and SOC.db.minimap.angle) or 215)
    local radius = (Minimap:GetWidth() / 2) + 10
    btn:ClearAllPoints()
    btn:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

function SOC.UpdateMinimapButton()
    if not SOC.db then return end
    if SOC.db.minimap.hide then
        btn:Hide()
    else
        UpdatePosition()
        btn:Show()
    end
    icon:SetDesaturated(not SOC.db.enabled)   -- grey icon = tooltips switched off
end

-- Drag around the minimap edge
btn:SetScript("OnDragStart", function(self)
    self:SetScript("OnUpdate", function()
        local mx, my = Minimap:GetCenter()
        local cx, cy = GetCursorPosition()
        local scale = Minimap:GetEffectiveScale()
        cx, cy = cx / scale, cy / scale
        SOC.db.minimap.angle = math.deg(atan2(cy - my, cx - mx)) % 360
        UpdatePosition()
    end)
end)
btn:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)

btn:SetScript("OnClick", function(_, button)
    if button == "RightButton" then
        SOC.db.enabled = not SOC.db.enabled
        SOC.Print("Tooltips " .. (SOC.db.enabled and "ON" or "OFF"))
        SOC.UpdateMinimapButton()
        if SOC.OptionsRefresh then SOC.OptionsRefresh() end
    else
        SOC.OpenOptions()
    end
end)

btn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine("Sell or Cook")
    local n, age = SOC.PriceStatus()
    if n == 0 then
        GameTooltip:AddLine("No price data yet (run the companion)", 1, 0.5, 0.3)
    else
        local when = age and (age >= 120 and math.floor(age / 60) .. " h" or age .. " min") or "unknown age"
        GameTooltip:AddLine(("%d prices, snapshot %s old"):format(n, when), 0.7, 0.7, 0.7)
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Left-click: options", 1, 1, 1)
    GameTooltip:AddLine("Right-click: tooltips on/off", 1, 1, 1)
    GameTooltip:AddLine("Drag: move", 1, 1, 1)
    GameTooltip:Show()
end)
btn:SetScript("OnLeave", function() GameTooltip:Hide() end)

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function() SOC.UpdateMinimapButton() end)
btn:Hide()   -- shown at login once saved settings are loaded
