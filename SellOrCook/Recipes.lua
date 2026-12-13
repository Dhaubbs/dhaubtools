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

-- Ore/cloth -> bar/bolt conversions (Classic Era item IDs). inQty/outQty per craft.
-- Dark Iron smelting also needs a forge (Blackrock Depths); not checked here.
SOC.Conversions = {
    [2770]  = { out = 2840,  name = "Copper Bar",         prof = "Mining",    skill = 1,   inQty = 1, outQty = 1 },
    [2771]  = { out = 3576,  name = "Tin Bar",           prof = "Mining",    skill = 65,  inQty = 1, outQty = 1 },
    [2772]  = { out = 3575,  name = "Iron Bar",          prof = "Mining",    skill = 125, inQty = 1, outQty = 1 },
    [2775]  = { out = 2842,  name = "Silver Bar",        prof = "Mining",    skill = 75,  inQty = 1, outQty = 1 },
    [2776]  = { out = 3577,  name = "Gold Bar",          prof = "Mining",    skill = 155, inQty = 1, outQty = 1 },
    [3858]  = { out = 3860,  name = "Mithril Bar",       prof = "Mining",    skill = 175, inQty = 1, outQty = 1 },
    [7911]  = { out = 6037,  name = "Truesilver Bar",    prof = "Mining",    skill = 230, inQty = 1, outQty = 1 },
    [10620] = { out = 12359, name = "Thorium Bar",       prof = "Mining",    skill = 250, inQty = 1, outQty = 1 },
    [11370] = { out = 11371, name = "Dark Iron Bar",     prof = "Mining",    skill = 230, inQty = 8, outQty = 1 },
    [2589]  = { out = 2996,  name = "Bolt of Linen Cloth",    prof = "Tailoring", skill = 1,   inQty = 2, outQty = 1 },
    [2592]  = { out = 2997,  name = "Bolt of Woolen Cloth",   prof = "Tailoring", skill = 75,  inQty = 3, outQty = 1 },
    [4306]  = { out = 4305,  name = "Bolt of Silk Cloth",     prof = "Tailoring", skill = 125, inQty = 4, outQty = 1 },
    [4338]  = { out = 4339,  name = "Bolt of Mageweave",      prof = "Tailoring", skill = 175, inQty = 5, outQty = 1 },
    [14047] = { out = 14048, name = "Bolt of Runecloth",      prof = "Tailoring", skill = 250, inQty = 5, outQty = 1 },
}

-- Professions recorded per toon (Classic names; the same names the Profession API returns).
SOC.ProfessionNames = { "Alchemy", "Blacksmithing", "Cooking", "Enchanting", "Engineering", "First Aid",
    "Fishing", "Herbalism", "Leatherworking", "Mining", "Skinning", "Tailoring" }

-- Professions that conversions need a crafter for, sorted.
function SOC.ConvertProfessions()
    local seen, list = {}, {}
    for _, c in pairs(SOC.Conversions) do
        if not seen[c.prof] then seen[c.prof] = true; list[#list + 1] = c.prof end
    end
    table.sort(list)
    return list
end

-- Skill rank in a profession (nil if not learned).
function SOC.ProfessionRank(name)
    if GetProfessions and GetProfessionInfo then
        local ok, rank = pcall(function()
            local ids = { GetProfessions() }
            for i = 1, 6 do
                if ids[i] then
                    local pname, _, level = GetProfessionInfo(ids[i])
                    if pname == name then return level end
                end
            end
        end)
        if ok and rank then return rank end
    end
    if GetNumSkillLines and GetSkillLineInfo then
        for i = 1, GetNumSkillLines() do
            local pname, isHeader, _, rank = GetSkillLineInfo(i)
            if not isHeader and pname == name then return rank end
        end
    end
    return nil
end

-- Items of this id in your bags (the batch size the mail model uses by default).
function SOC.BagCount(itemID)
    return (GetItemCount and GetItemCount(itemID)) or 0
end

-- Postage per item when mailing qty of it: one mail holds up to MAX_ATTACH stacks, so a small
-- batch pays a full mail for few items, while a full mail is spread across all of them.
function SOC.PostagePerItem(itemID, qty)
    local postage = SOC.db.mailPostage or 0
    if postage <= 0 then return 0 end
    local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local maxStack = select(8, getInfo(itemID)) or 1
    qty = math.max(qty or SOC.BagCount(itemID), 1)
    local perMail = (ATTACHMENTS_MAX_SEND or 12) * maxStack
    return postage * math.ceil(qty / perMail) / qty
end

-- Toons that have this profession recorded, sorted by name.
function SOC.ToonsWith(prof)
    local list = {}
    for key, t in pairs(SOC.db.toons or {}) do
        if t.profs and t.profs[prof] then list[#list + 1] = key end
    end
    table.sort(list)
    return list
end

-- The toon ("Name-Realm") assigned to craft this profession's conversions, or nil.
function SOC.CrafterFor(prof)
    return SOC.db.mailCrafters[prof]
end

-- Advance the crafter for a profession through its toons with that profession, then none.
function SOC.CycleCrafter(prof)
    local m = SOC.db.mailCrafters
    local cur = m[prof]
    local choices = SOC.ToonsWith(prof)
    if cur then
        local found = false
        for _, k in ipairs(choices) do if k == cur then found = true end end
        if not found then choices[#choices + 1] = cur end
    end
    local idx = 0
    for i, k in ipairs(choices) do if k == cur then idx = i end end
    idx = idx + 1
    if idx > #choices then idx = 0 end
    m[prof] = idx > 0 and choices[idx] or nil
end

-- Conversion for an item: returns conversion, net AH value per input item after the AH cut and mailing
-- (input mailed to the crafter, output mailed back to the alt), and the converted item's price record.
-- qty is how many of the input are mailed together; it defaults to your bag count.
-- The crafter does the work, so the current character's profession is not checked here.
function SOC.ConversionFor(itemID, qty)
    local c = SOC.Conversions[itemID]
    if not c then return nil end
    local out = SOCPriceData and SOCPriceData[c.out]
    if not out then return nil end
    qty = qty or SOC.BagCount(itemID)
    local perOut = c.outQty / c.inQty
    local net = out.p * (1 - SOC.db.ahCut) * perOut
        - SOC.PostagePerItem(itemID, qty) - SOC.PostagePerItem(c.out, qty * perOut) * perOut
    return c, net, out
end

SOC.VerdictStyle = {
    cook   = { "Keep for cooking",         0.3, 1.0, 0.3 },
    later  = { "Save for later (cooking)", 0.6, 0.9, 0.4 },
    ah     = { "Sell on AH",               1.0, 0.84, 0 },
    convert = { "Convert and sell on AH",  1.0, 0.84, 0 },
    vendor = { "Vendor",                   0.8, 0.3, 0.3 },
}

-- The one place that decides keep / sell / vendor, used by tooltips and the mail window.
-- Returns "cook" | "later" | "convert" | "ah" | "vendor", the price record (or nil), and the conversion (if convert).
function SOC.Evaluate(itemID, skill, qty)
    local db = SOC.db
    skill = skill or SOC.GetCookingSkill() or 0
    qty = qty or SOC.BagCount(itemID)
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
    local ahNet = price and (price.p * (1 - db.ahCut) - SOC.PostagePerItem(itemID, qty))
    local vendor = SOC.VendorPrice(itemID)
    local conv, convNet = SOC.ConversionFor(itemID, qty)
    -- convert needs a toon assigned to that profession, otherwise there is nowhere to mail the input
    if conv and SOC.CrafterFor(conv.prof) and convNet > math.max(ahNet or 0, vendor) then
        return "convert", price, conv
    end
    if ahNet and ahNet >= vendor * db.ahMargin then return "ah", price end
    return "vendor", price
end
