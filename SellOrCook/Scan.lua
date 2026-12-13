local ADDON, SOC = ...

local COOKING_SKILLLINE = 185

local function CookingName()
    if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(2550) end
    if GetSpellInfo then return (GetSpellInfo(2550)) end
end

-- Returns isCooking (true/false/nil), detail text for debugging
local function WindowIsCooking()
    local cookName = CookingName()
    if C_TradeSkillUI and C_TradeSkillUI.GetBaseProfessionInfo then
        local info = C_TradeSkillUI.GetBaseProfessionInfo()
        if type(info) == "table" and (info.professionID or info.professionName) then
            local ok = info.professionID == COOKING_SKILLLINE
                or (cookName and info.professionName == cookName)
            return ok, ("modern: id=%s name=%s"):format(tostring(info.professionID), tostring(info.professionName))
        end
    end
    if GetTradeSkillLine then
        local name = GetTradeSkillLine()
        if name and name ~= "UNKNOWN" then
            return (cookName ~= nil and name == cookName), "classic: " .. tostring(name)
        end
    end
    return nil, "no trade skill window detected"
end

local function MapModern(d)
    local E = Enum and Enum.TradeskillRelativeDifficulty
    if E then
        if d == E.Optimal then return "orange"
        elseif d == E.Medium then return "yellow"
        elseif d == E.Easy then return "green"
        elseif d == E.Trivial then return "trivial" end
    end
    return "yellow"
end

local CLASSIC_DIFF = { optimal = "orange", medium = "yellow", easy = "green", trivial = "trivial" }

local function ScanModern()
    local results = {}
    for _, id in ipairs(C_TradeSkillUI.GetAllRecipeIDs() or {}) do
        local info = C_TradeSkillUI.GetRecipeInfo(id)
        if info and info.learned ~= false then
            local reagents = {}
            local schem = C_TradeSkillUI.GetRecipeSchematic(id, false)
            for _, slot in ipairs(schem and schem.reagentSlotSchematics or {}) do
                for _, rg in ipairs(slot.reagents or {}) do
                    if rg.itemID then reagents[rg.itemID] = slot.quantityRequired or 1 end
                end
            end
            if next(reagents) then
                results[#results + 1] = { name = info.name, diff = MapModern(info.relativeDifficulty), reagents = reagents }
            end
        end
    end
    return results
end

local function ScanClassic()
    local results = {}
    for i = 1, GetNumTradeSkills() do
        local name, typ = GetTradeSkillInfo(i)
        if name and typ and typ ~= "header" and typ ~= "subheader" then
            local reagents = {}
            for j = 1, GetTradeSkillNumReagents(i) do
                local link = GetTradeSkillReagentItemLink(i, j)
                local id = link and tonumber(link:match("item:(%d+)"))
                local _, _, count = GetTradeSkillReagentInfo(i, j)
                if id then reagents[id] = count or 1 end
            end
            if next(reagents) then
                results[#results + 1] = { name = name, diff = CLASSIC_DIFF[typ] or "yellow", reagents = reagents }
            end
        end
    end
    return results
end

-- Returns ok, count-or-reason, apiName, matchedBuiltIn
function SOC.Scan()
    local isCooking, detail = WindowIsCooking()
    if not isCooking then
        return false, "Open your Cooking window first (" .. detail .. ")"
    end
    local api, fn
    if C_TradeSkillUI and C_TradeSkillUI.GetAllRecipeIDs and C_TradeSkillUI.GetRecipeSchematic then
        api, fn = "modern", ScanModern
    elseif GetNumTradeSkills then
        api, fn = "classic", ScanClassic
    else
        return false, "No known trade skill API found"
    end
    local ok, results = pcall(fn)
    if not ok then return false, "scan error: " .. tostring(results) end
    if #results == 0 then return false, "scan found 0 recipes (API: " .. api .. ", " .. detail .. ")" end

    local known = {}
    for _, r in ipairs(results) do known[r.name] = true end
    SOC.db.known = known
    SOC.db.knownCount = #results
    return true, #results, api, SOC.CountKnownMatches()
end

-- Auto-rescan whenever the Cooking window opens or updates (debounced).
local pending = false
local function Queue()
    if pending or not SOC.db or not SOC.db.autoScan then return end
    pending = true
    C_Timer.After(1, function()
        pending = false
        local isCooking = WindowIsCooking()
        if not isCooking then return end
        local ok, n, api, matched = SOC.Scan()
        if ok and n ~= SOC.lastScanCount then
            SOC.lastScanCount = n
            SOC.Print(("Scanned %d learned recipes (%s API), %d matched the built-in list."):format(n, api, matched))
        end
    end)
end

local f = CreateFrame("Frame")
for _, ev in ipairs({ "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_UPDATE" }) do
    pcall(f.RegisterEvent, f, ev)   -- unknown events error on some clients
end
f:SetScript("OnEvent", Queue)
