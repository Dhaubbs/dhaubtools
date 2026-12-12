local addonName = ...

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")

frame:SetScript("OnEvent", function(self, event, loadedName)
    if event == "ADDON_LOADED" and loadedName == addonName then
        print("|cff33ff99Dhaubtools|r loaded")
        self:UnregisterEvent("ADDON_LOADED")
    end
end)
