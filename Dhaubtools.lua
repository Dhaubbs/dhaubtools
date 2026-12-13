local addonName, ns = ...

-- Root options page: Esc > Options > AddOns > Dhaubtools.
-- Each module adds its own subcategory under ns.category.
local landing = CreateFrame("Frame")
local landingTitle = landing:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
landingTitle:SetPoint("TOPLEFT", 16, -16)
landingTitle:SetText("Dhaubtools")

local landingText = landing:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
landingText:SetPoint("TOPLEFT", landingTitle, "BOTTOMLEFT", 0, -12)
landingText:SetWidth(520)
landingText:SetJustifyH("LEFT")
landingText:SetText("Pick a module from the list on the left.")

ns.category = Settings.RegisterCanvasLayoutCategory(landing, "Dhaubtools")
Settings.RegisterAddOnCategory(ns.category)

SLASH_DHAUBTOOLS1 = "/dht"
SlashCmdList["DHAUBTOOLS"] = function()
    Settings.OpenToCategory(ns.category:GetID())
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")

frame:SetScript("OnEvent", function(self, event, loadedName)
    if event == "ADDON_LOADED" and loadedName == addonName then
        print("|cff33ff99Dhaubtools|r loaded")
        self:UnregisterEvent("ADDON_LOADED")
    end
end)
