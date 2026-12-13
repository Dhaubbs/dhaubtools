-- EllesmereUI hides the pet's power bar on the pet frame and gives no way to show it again.
-- When EllesmereUI is loaded, add a thin bar along the bottom of the pet frame. It is our own
-- StatusBar, so it does not depend on Blizzard's PetFrameManaBar, which Ellesmere hides.

local BAR_HEIGHT = 4
local BAR_GAP = 1

local bar

local function EllesmereActive()
    return (C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("EllesmereUI"))
        or _G.EllesmereUI ~= nil
end

local function Update()
    if not bar then return end
    if not UnitExists("pet") then
        bar:Hide()
        return
    end
    local powerType, token = UnitPowerType("pet")
    bar:SetMinMaxValues(0, UnitPowerMax("pet", powerType))
    bar:SetValue(UnitPower("pet", powerType))
    local color = PowerBarColor and PowerBarColor[token]
    if color then bar:SetStatusBarColor(color.r, color.g, color.b) end
    bar:Show()
end

local function Build()
    if bar or not PetFrame then return end
    bar = CreateFrame("StatusBar", "DhaubtoolsPetManaBar", PetFrame)
    bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    bar:SetPoint("TOPLEFT", PetFrame, "BOTTOMLEFT", 6, -BAR_GAP)
    bar:SetPoint("TOPRIGHT", PetFrame, "BOTTOMRIGHT", -6, -BAR_GAP)
    bar:SetHeight(BAR_HEIGHT)

    local back = bar:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints()
    back:SetColorTexture(0, 0, 0, 0.6)
    Update()
end

local driver = CreateFrame("Frame")
driver:RegisterEvent("PLAYER_ENTERING_WORLD")
driver:RegisterEvent("UNIT_PET")
driver:RegisterUnitEvent("UNIT_POWER_FREQUENT", "pet")
driver:RegisterUnitEvent("UNIT_MAXPOWER", "pet")
driver:RegisterUnitEvent("UNIT_DISPLAYPOWER", "pet")
driver:SetScript("OnEvent", function(_, event)
    if not EllesmereActive() then return end
    if event == "PLAYER_ENTERING_WORLD" then Build() end
    Update()
end)
