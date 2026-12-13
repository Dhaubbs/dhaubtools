local _, ns = ...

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

local function printHelp()
    print("|cff33ff99Dhaubtools|r commands:")
    print("  /dht - open the options (Esc > Options > AddOns > Dhaubtools)")
    print("  /dht help - show this list")
    print("  /dht totems - open Totem Timers options")
    print("  /dht mail - open the Sell or Cook mail helper")
    print("  /dht price | cooking | skillup | verdict | autoscan - toggle a Sell or Cook display option")
    print("  /dht scan | recipes | status | debug - Sell or Cook checks")
    print("  /dht skill <n> | lookahead <n> | lines <n> | id <item> - Sell or Cook settings and lookups")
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
        ns.OpenTotemOptions()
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
