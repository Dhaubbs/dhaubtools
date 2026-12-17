local _, ns = ...

-- Root options page: Esc > Options > AddOns > Dhaubtools.
-- Each module adds its own subcategory under ns.category. Class options go on the Class QoL page via ns.CreateClassSection.
local landing = CreateFrame("Frame")
local landingTitle = landing:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
landingTitle:SetPoint("TOPLEFT", 16, -16)
landingTitle:SetText("Dhaubtools")

local landingText = landing:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
landingText:SetPoint("TOPLEFT", landingTitle, "BOTTOMLEFT", 0, -12)
landingText:SetWidth(520)
landingText:SetJustifyH("LEFT")
landingText:SetText("Pick a module from the list on the left.")

-- Auto-fill DELETE: Blizzard's delete confirmation asks you to type DELETE for good items.
-- On by default; the checkbox below turns it off.
local function autoDeleteEnabled()
    return DhaubtoolsDB == nil or DhaubtoolsDB.autoDelete ~= false
end

hooksecurefunc("StaticPopup_Show", function(which)
    if type(which) ~= "string" or not which:find("^DELETE_") or not autoDeleteEnabled() then
        return
    end
    local dialog = StaticPopup_FindVisible(which)
    local box = dialog and dialog.editBox
    if box and box:IsShown() then
        box:SetText("DELETE")
    end
end)


local autoDeleteCheck = CreateFrame("CheckButton", "DhaubtoolsAutoDeleteCheck", landing, "UICheckButtonTemplate")
autoDeleteCheck:SetPoint("TOPLEFT", landingText, "BOTTOMLEFT", -4, -20)
local autoDeleteLabel = landing:CreateFontString(nil, "ARTWORK", "GameFontNormal")
autoDeleteLabel:SetPoint("LEFT", autoDeleteCheck, "RIGHT", 4, 0)
autoDeleteLabel:SetText("Fill in DELETE automatically when destroying an item")
autoDeleteCheck:SetScript("OnClick", function(self)
    DhaubtoolsDB = DhaubtoolsDB or {}
    DhaubtoolsDB.autoDelete = self:GetChecked() and true or false
end)

landing:SetScript("OnShow", function()
    autoDeleteCheck:SetChecked(autoDeleteEnabled())
end)

ns.category = Settings.RegisterCanvasLayoutCategory(landing, "Dhaubtools")
Settings.RegisterAddOnCategory(ns.category)

-- Class QoL: class-specific options. Each class's section shows only for that class.
local classPanel = CreateFrame("Frame")
local classTitle = classPanel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
classTitle:SetPoint("TOPLEFT", 16, -16)
classTitle:SetText("Class QoL")

local classText = classPanel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
classText:SetPoint("TOPLEFT", classTitle, "BOTTOMLEFT", 0, -12)
classText:SetWidth(520)
classText:SetJustifyH("LEFT")
classText:SetText("Options for specific classes. Only the options for your class do anything.")

local _, playerClass = UnitClass("player")
local classesWithOptions = { SHAMAN = true, WARLOCK = true, MAGE = true }

-- Container for one class's options on this page. Hidden unless the player is that class.
function ns.CreateClassSection(token)
    local section = CreateFrame("Frame", nil, classPanel)
    section:SetPoint("TOPLEFT", classText, "BOTTOMLEFT", 0, -12)
    section:SetPoint("BOTTOMRIGHT", classPanel)
    section:SetShown(playerClass == token)
    return section
end

local comingSoon = classPanel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
comingSoon:SetPoint("TOPLEFT", classText, "BOTTOMLEFT", 0, -20)
comingSoon:SetText("Coming soon!")
comingSoon:SetShown(not classesWithOptions[playerClass])

-- Mage world-map Teleport/Portal buttons (WorldMapPortals.lua). On by default.
local function mapButtonsEnabled()
    return DhaubtoolsDB == nil or DhaubtoolsDB.mapPortals ~= false
end

local mageSection = ns.CreateClassSection("MAGE")
local mapButtonsCheck = CreateFrame("CheckButton", "DhaubtoolsMapButtonsCheck", mageSection, "UICheckButtonTemplate")
mapButtonsCheck:SetPoint("TOPLEFT", -4, -8)
local mapButtonsLabel = mageSection:CreateFontString(nil, "ARTWORK", "GameFontNormal")
mapButtonsLabel:SetPoint("LEFT", mapButtonsCheck, "RIGHT", 4, 0)
mapButtonsLabel:SetText("Show Teleport and Portal buttons on the world map (mage)")
mapButtonsCheck:SetScript("OnClick", function(self)
    DhaubtoolsDB = DhaubtoolsDB or {}
    DhaubtoolsDB.mapPortals = self:GetChecked() and true or false
end)

-- Warlock pet button (WarlockPets.lua). On by default.
local function petButtonEnabled()
    return DhaubtoolsDB == nil or DhaubtoolsDB.petButton ~= false
end

local warlockSection = ns.CreateClassSection("WARLOCK")
local petButtonCheck = CreateFrame("CheckButton", "DhaubtoolsPetButtonCheck", warlockSection, "UICheckButtonTemplate")
petButtonCheck:SetPoint("TOPLEFT", -4, -8)
local petButtonLabel = warlockSection:CreateFontString(nil, "ARTWORK", "GameFontNormal")
petButtonLabel:SetPoint("LEFT", petButtonCheck, "RIGHT", 4, 0)
petButtonLabel:SetText("Show the warlock pet button (warlock)")
petButtonCheck:SetScript("OnClick", function(self)
    DhaubtoolsDB = DhaubtoolsDB or {}
    DhaubtoolsDB.petButton = self:GetChecked() and true or false
    if ns.refreshPetButton then ns.refreshPetButton() end
end)

-- Summoning helper (SummonHelper.lua). On by default.
local function summonHelperEnabled()
    return DhaubtoolsDB == nil or DhaubtoolsDB.summonHelper ~= false
end

local summonHelperCheck = CreateFrame("CheckButton", "DhaubtoolsSummonHelperCheck", warlockSection, "UICheckButtonTemplate")
summonHelperCheck:SetPoint("TOPLEFT", petButtonCheck, "BOTTOMLEFT", 0, -8)
local summonHelperLabel = warlockSection:CreateFontString(nil, "ARTWORK", "GameFontNormal")
summonHelperLabel:SetPoint("LEFT", summonHelperCheck, "RIGHT", 4, 0)
summonHelperLabel:SetText("Show the summoning helper in dungeons (warlock)")
summonHelperCheck:SetScript("OnClick", function(self)
    DhaubtoolsDB = DhaubtoolsDB or {}
    DhaubtoolsDB.summonHelper = self:GetChecked() and true or false
    if ns.refreshSummonHelper then ns.refreshSummonHelper() end
end)

local function syncClassChecks()
    mapButtonsCheck:SetChecked(mapButtonsEnabled())
    petButtonCheck:SetChecked(petButtonEnabled())
    summonHelperCheck:SetChecked(summonHelperEnabled())
end
syncClassChecks()
classPanel:SetScript("OnShow", syncClassChecks)

ns.classCategory = Settings.RegisterCanvasLayoutSubcategory(ns.category, classPanel, "Class QoL")

local function printHelp()
    print("|cff33ff99Dhaubtools|r commands:")
    print("  /dht - open the options (Esc > Options > AddOns > Dhaubtools)")
    print("  /dht help - show this list")
    print("  /dht totems - open Class QoL (Totem Timers for shamans)")
    print("  /dht mail - open the Sell or Cook mail helper")
    print("  /dht price | cooking | skillup | verdict | autoscan - toggle a Sell or Cook display option")
    print("  /dht scan | recipes | status | debug - Sell or Cook checks")
    print("  /dht skill <n> | lookahead <n> | lines <n> | id <item> - Sell or Cook settings and lookups")
    print("  /dht mapdebug - mage map teleport icon diagnostics (open the map first)")
    print("  The Cleanup button in the bag header opens Quest Item Removal")
end

SLASH_DHAUBTOOLS1 = "/dht"
SlashCmdList["DHAUBTOOLS"] = function(msg)
    local cmd = (msg or ""):match("^%s*(%S*)"):lower()
    if cmd == "" then
        Settings.OpenToCategory(ns.category:GetID())
    elseif cmd == "help" then
        printHelp()
    elseif cmd == "totems" then
        Settings.OpenToCategory(ns.classCategory:GetID())
    elseif cmd == "mapdebug" then
        if ns.MapPortalsDebug then ns.MapPortalsDebug() else print("|cff33ff99DHT|r WorldMapPortals not loaded") end
    else
        SOC.RunCommand(msg)
    end
end

-- Login summary: one line, listing only what needs attention.
local function printLoginSummary()
    local problems = {}
    local leftoverCount = ns.CountLeftoverItems and ns.CountLeftoverItems() or 0
    if leftoverCount > 0 then
        problems[#problems + 1] = leftoverCount .. " leftover quest item(s) in bags"
    end
    if SOC and SOC.PriceStatus and SOC.db and SOC.db.enabled ~= false then
        local n, age = SOC.PriceStatus()
        local staleHours = SOC.db.staleHours or 0
        if n == 0 then
            problems[#problems + 1] = "no Sell or Cook price data (run the companion app)"
        elseif age and staleHours > 0 and age > staleHours * 60 then
            local when = age >= 120 and (math.floor(age / 60) .. " h") or (age .. " min")
            problems[#problems + 1] = "Sell or Cook price data is " .. when .. " old"
        end
    end
    local text = "|cff33ff99Dhaubtools|r loaded"
    if #problems > 0 then
        text = text .. ". Needs attention: " .. table.concat(problems, "; ") .. "."
    end
    print(text)
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:SetScript("OnEvent", function(_, _, isInitialLogin, isReloadingUi)
    if isInitialLogin or isReloadingUi then
        -- Short delay so the quest log has loaded; before that, quest items could look leftover
        C_Timer.After(3, printLoginSummary)
    end
end)
