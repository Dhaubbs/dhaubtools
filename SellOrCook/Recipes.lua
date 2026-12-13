local ADDON, SOC = ...

-- Static recipe list lives in RecipeData.lua (SOC.RecipeText). Parsed here at load.
-- Recipe: { name, o, y, g, gr, src, reagents = { {name=, qty=}, ... } }
SOC.Recipes = {}
SOC.UsesByName = {}   -- lowercased reagent name -> { {recipe=, qty=}, ... }

local function norm(s)
    s = (s or ""):lower()
    s = s:gsub("^%s+", ""):gsub("%s+$", "")
    return s
end
SOC.NormName = norm

function SOC.BuildIndex()
    wipe(SOC.Recipes)
    wipe(SOC.UsesByName)
    for line in (SOC.RecipeText or ""):gmatch("[^\r\n]+") do
        local thr, name, reag, src = line:match("^([^|]*)|([^|]*)|([^|]*)|([^|]*)$")
        if thr then
            local o, y, g, gr = thr:match("^(%d+) (%d+) (%d+) (%d+)$")
            if o then
                local r = { name = name, o = tonumber(o), y = tonumber(y), g = tonumber(g),
                            gr = tonumber(gr), src = src, reagents = {} }
                for part in reag:gmatch("[^;]+") do
                    local q, rn = part:match("^(%d+)x (.+)$")
                    if q then
                        q = tonumber(q)
                        r.reagents[#r.reagents + 1] = { name = rn, qty = q }
                        local key = norm(rn)
                        local list = SOC.UsesByName[key]
                        if not list then list = {}; SOC.UsesByName[key] = list end
                        list[#list + 1] = { recipe = r, qty = q }
                    end
                end
                SOC.Recipes[#SOC.Recipes + 1] = r
            end
        end
    end
end

-- GetItemInfoInstant lives in different places across client versions.
function SOC.ItemInstant(item)
    local fn = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if not fn then return end
    return fn(item)
end

function SOC.ItemName(itemID)
    local name
    if C_Item and C_Item.GetItemNameByID then name = C_Item.GetItemNameByID(itemID) end
    if not name then
        local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
        name = getInfo(itemID)
    end
    return name
end

-- Recipes that use this item (matched by item name), or nil.
function SOC.GetUses(itemID)
    local name = SOC.ItemName(itemID)
    return name and SOC.UsesByName[norm(name)] or nil
end

function SOC.IsRawFood(itemID)
    return SOC.GetUses(itemID) ~= nil
end

-- Trade Goods (class 7) subclasses we price even if no cooking recipe uses them.
local TRADE_GOODS = 7
SOC.WatchedSubclasses = {
    [5] = "Cloth",
    [6] = "Leather",
    [7] = "Ore/Bars",
    [8] = "Cooking",
    [9] = "Herb",
}

-- Watched = a cooking reagent, OR a Trade Goods item in one of the categories above.
function SOC.IsWatched(itemID)
    if not itemID then return false end
    if SOC.GetUses(itemID) then return true end
    local _, _, _, _, _, classID, subclassID = SOC.ItemInstant(itemID)
    return classID == TRADE_GOODS and SOC.WatchedSubclasses[subclassID] ~= nil
end

-- "orange" | "yellow" | "green" | "trivial" at the given skill.
function SOC.Difficulty(recipe, skill)
    if skill < recipe.y then return "orange"
    elseif skill < recipe.g then return "yellow"
    elseif skill < recipe.gr then return "green" end
    return "trivial"
end

-- How many built-in recipes match your scanned (learned) recipe names.
function SOC.CountKnownMatches()
    local known = SOC.db and SOC.db.known
    if not known then return 0 end
    local n = 0
    for _, r in ipairs(SOC.Recipes) do
        if known[r.name] then n = n + 1 end
    end
    return n
end

SOC.SourceLabels = {
    T = "trainer", V = "vendor", Q = "quest", D = "drop",
    F = "Merchant's Favor", ["?"] = "source unknown",
}

SOC.Colors = {
    orange  = { 1.00, 0.50, 0.25 },
    yellow  = { 1.00, 1.00, 0.00 },
    green   = { 0.25, 0.75, 0.25 },
    trivial = { 0.50, 0.50, 0.50 },
    locked  = { 0.60, 0.60, 0.85 },
}

-- Vendor sell price (copper, per item) or 0 if the item isn't cached yet.
function SOC.VendorPrice(itemID)
    local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local _, _, _, _, _, _, _, _, _, _, sellPrice = getInfo(itemID)
    return sellPrice or 0
end

SOC.VerdictStyle = {
    cook   = { "Keep for cooking",         0.3, 1.0, 0.3 },
    later  = { "Save for later (cooking)", 0.6, 0.9, 0.4 },
    ah     = { "Sell on AH",               1.0, 0.84, 0 },
    vendor = { "Vendor",                   0.8, 0.3, 0.3 },
}

-- The one place that decides keep / sell / vendor, used by tooltips and the mail window.
-- Returns "cook" | "later" | "ah" | "vendor", then the price record (or nil).
function SOC.Evaluate(itemID, skill)
    local db = SOC.db
    skill = skill or SOC.GetCookingSkill() or 0
    local keepNow, keepSoon = false, false
    for _, use in ipairs(SOC.GetUses(itemID) or {}) do
        local rec = use.recipe
        if SOC.Difficulty(rec, skill) ~= "trivial" then
            if skill >= rec.o then keepNow = true
            elseif rec.o <= skill + db.lookAhead then keepSoon = true end
        end
    end
    local price = SOCPriceData and SOCPriceData[itemID]
    if keepNow then return "cook", price end
    if keepSoon then return "later", price end
    if price and price.p * (1 - db.ahCut) >= SOC.VendorPrice(itemID) * db.ahMargin then return "ah", price end
    return "vendor", price
end
