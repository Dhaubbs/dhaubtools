local ADDON, SOC = ...
_G.SOC = SOC

local defaults = {
    showPrice    = true,
    showCooking  = true,
    skillUpOnly  = false,  -- true = only list recipes that can still give a skill-up
    showVerdict  = true,
    showBorder   = true,   -- box around the Dhaubtools lines in item tooltips
    lookAhead    = 75,     -- recipes needing up to this many skill points above yours count as 'save for later'
    maxLines     = 6,      -- max recipe lines in a tooltip
    autoScan     = true,   -- rescan recipes whenever the Cooking window opens
    ahCut        = 0.05,   -- placeholder: check the real Forever AH cut
    ahMargin     = 1.5,    -- AH net must beat vendor price by this factor to say "sell on AH"
    enabled      = true,   -- master switch (right-click the minimap button)
    staleHours   = 6,      -- price data older than this is flagged in tooltips
    minimap      = { hide = false, angle = 215 },
    mailRecipient = "",    -- alt that receives "Sell on AH" items
    mailCrafters = {},     -- [profession] = "Name-Realm" toon that crafts and receives "Convert" items
    mailPostage  = 30,     -- copper per mail; spread across its stacks when amortizing
    mailIgnore   = {},     -- [itemID] = true: never mail this item
    mailSkipCat  = {},     -- [subclassID] = true: never mail this category (5 cloth, 6 leather, 7 ore, 8 cooking, 9 herb)
    skillOverride = nil,   -- for testing: /soc skill 120
}

SOC.defaults = defaults

local function copy(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = x end
    return t
end

function SOC.ResetDefaults()
    local db = SOC.db
    for k, v in pairs(defaults) do
        if not k:find("^mail") then db[k] = copy(v) end   -- keep mail settings
    end
    db.skillOverride = nil
end

-- Number of priced items and snapshot age in minutes (nil if unknown).
function SOC.PriceStatus()
    local n = 0
    if SOCPriceData then
        for k in pairs(SOCPriceData) do if type(k) == "number" then n = n + 1 end end
    end
    local age = SOCPriceData and SOCPriceData.updated and math.floor((time() - SOCPriceData.updated) / 60) or nil
    return n, age
end

local function print_(msg) print("|cff33ccffSellOrCook|r " .. msg) end
SOC.Print = print_

-- Remember this toon's professions and ranks in SellOrCookDB.toons, so mail routing can pick a crafter.
-- Skipped while no skill lines are loaded, and never overwrites a known list with an empty one.
-- "Name-Realm" of this character, the key used in SellOrCookDB.toons and mailCrafters.
function SOC.SelfKey()
    return (UnitName("player") or "") .. "-" .. (GetRealmName() or "")
end

function SOC.RecordToon()
    local db = SOC.db
    if not db or not UnitName then return end
    local profs = {}
    for _, name in ipairs(SOC.ProfessionNames) do
        local rank = SOC.ProfessionRank(name)
        if rank then profs[name] = rank end
    end
    if next(profs) == nil then return end
    local key = SOC.SelfKey()
    local _, class = UnitClass("player")
    db.toons = db.toons or {}
    db.toons[key] = { class = class, profs = profs, seen = time() }
end

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:RegisterEvent("SKILL_LINES_CHANGED")
f:SetScript("OnEvent", function(_, event, name)
    if event ~= "ADDON_LOADED" then
        if SOC.db then SOC.RecordToon() end
        return
    end
    if name ~= ADDON then return end
    SellOrCookDB = SellOrCookDB or {}
    for k, v in pairs(defaults) do
        if SellOrCookDB[k] == nil then SellOrCookDB[k] = copy(v) end
    end
    SOC.db = SellOrCookDB
    if type(SOC.db.minimap) ~= "table" then SOC.db.minimap = copy(defaults.minimap) end
    SOC.db.toons = SOC.db.toons or {}
    SOC.BuildIndex()
end)

-- Current cooking skill, or nil if it can't be determined.
function SOC.GetCookingSkill()
    local db = SOC.db
    if db and db.skillOverride then return db.skillOverride end

    -- Modern-client path
    if GetProfessions and GetProfessionInfo then
        local ok, skill = pcall(function()
            local _, _, _, _, cooking = GetProfessions()
            if cooking then
                local _, _, level = GetProfessionInfo(cooking)
                return level
            end
        end)
        if ok and skill then return skill end
    end

    -- Classic-style fallback
    if GetNumSkillLines and GetSkillLineInfo then
        local cookName
        if C_Spell and C_Spell.GetSpellName then cookName = C_Spell.GetSpellName(2550)
        elseif GetSpellInfo then cookName = GetSpellInfo(2550) end
        if cookName then
            for i = 1, GetNumSkillLines() do
                local name, isHeader, _, rank = GetSkillLineInfo(i)
                if not isHeader and name == cookName then return rank end
            end
        end
    end
    return nil
end

SLASH_SOC1 = "/soc"
SlashCmdList["SOC"] = function(msg)
    local db = SOC.db
    local cmd, arg = msg:match("^(%S*)%s*(.-)$")
    cmd = cmd:lower()
    if cmd == "mail" then
        SOC.OpenMail()
        return
    end
    if cmd == "" or cmd == "options" or cmd == "config" or cmd == "settings" then
        SOC.OpenOptions()
        return
    end
    local function toggle(key, label)
        db[key] = not db[key]
        print_(label .. ": " .. (db[key] and "ON" or "OFF"))
    end
    if cmd == "price" then toggle("showPrice", "Price line")
    elseif cmd == "cooking" then toggle("showCooking", "Cooking recipes")
    elseif cmd == "skillup" then toggle("skillUpOnly", "Skill-up recipes only")
    elseif cmd == "verdict" then toggle("showVerdict", "Verdict line")
    elseif cmd == "skill" then
        local n = tonumber(arg)
        db.skillOverride = n
        print_(n and ("Cooking skill override: " .. n) or "Cooking skill override cleared")
    elseif cmd == "scan" then
        local ok, a, b, m = SOC.Scan()
        if ok then SOC.lastScanCount = a; print_(("Scanned %d learned recipes (%s API), %d matched the built-in list."):format(a, b, m))
        else print_("|cffff4444Scan failed:|r " .. tostring(a)) end
    elseif cmd == "autoscan" then toggle("autoScan", "Auto-scan on Cooking window")
    elseif cmd == "recipes" then
        print_(#SOC.Recipes .. " built-in recipes loaded.")
        if db.known then
            print_(("%d learned recipes scanned, %d matched the built-in list."):format(db.knownCount or 0, SOC.CountKnownMatches()))
        else
            print_("No scan yet: open your Cooking window to mark which recipes you know.")
        end
    elseif cmd == "lookahead" then
        local n = tonumber(arg)
        if n then db.lookAhead = n end
        print_("Look-ahead: recipes up to " .. db.lookAhead .. " skill above yours count as 'save for later'")
    elseif cmd == "lines" then
        local n = tonumber(arg)
        if n then db.maxLines = n end
        print_("Max recipe lines: " .. db.maxLines)
    elseif cmd == "id" then
        local id = tonumber(arg) or tonumber(arg:match("item:(%d+)"))
        if not id then print_("Usage: /soc id <itemID or shift-clicked link>")
        else
            local _, typ, sub, _, _, classID, subclassID = SOC.ItemInstant(id)
            print_(("item %d \"%s\": class=%s subclass=%s (%s / %s) watched=%s cookingRecipes=%d"):format(
                id, tostring(SOC.ItemName(id)), tostring(classID), tostring(subclassID), tostring(typ), tostring(sub),
                tostring(SOC.IsWatched(id)), #(SOC.GetUses(id) or {})))
        end
    elseif cmd == "debug" then
        SOC.debug = not SOC.debug
        print_("Debug: " .. (SOC.debug and "ON (hover any item)" or "OFF"))
    elseif cmd == "status" then
        local s = SOC.GetCookingSkill()
        print_("Cooking skill detected: " .. tostring(s))
        print_("price=" .. tostring(db.showPrice) .. " cooking=" .. tostring(db.showCooking)
            .. " skillUpOnly=" .. tostring(db.skillUpOnly) .. " verdict=" .. tostring(db.showVerdict))
        print_("Recipes: " .. #SOC.Recipes .. " built in, " .. tostring(db.knownCount or "no") .. " learned scanned")
        print_("Hook mode: " .. tostring(SOC.hookMode))
        local n = 0
        if SOCPriceData then for k in pairs(SOCPriceData) do if type(k) == "number" then n = n + 1 end end end
        if n == 0 then
            print_("Price data: none yet (run the companion app)")
        else
            local age = SOCPriceData.updated and math.floor((time() - SOCPriceData.updated) / 60) or nil
            print_(("Price data: %d items%s"):format(n, age and (", snapshot " .. age .. " min old") or ""))
        end
    else
        print_("Type /soc to open the options panel. Other commands: price | cooking | skillup | verdict | scan | autoscan | recipes | lookahead <n> | lines <n> | skill <n> | id <item> | debug | status")
    end
end
