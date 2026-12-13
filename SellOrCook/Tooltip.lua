local ADDON, SOC = ...

-- Net values can be negative (postage above the item's value) or fractional (AH cut).
-- The coin API only takes a whole, non-negative copper amount, so the sign is written separately.
local function Coin(copper)
    copper = copper or 0
    local sign = copper < -0.5 and "-" or ""
    copper = math.floor(math.abs(copper) + 0.5)
    local fn = GetCoinTextureString or (C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString)
    return sign .. (fn and fn(copper) or (copper .. "c"))
end

local function VendorPrice(itemID)
    local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local _, _, _, _, _, _, _, _, _, _, sellPrice = getInfo(itemID)
    return sellPrice or 0
end

local function AgeText(t)
    local secs = time() - t
    if secs < 3600 then return math.floor(secs / 60) .. "m" end
    if secs < 86400 then return math.floor(secs / 3600) .. "h" end
    return math.floor(secs / 86400) .. "d"
end

-- Stack size of the item under the cursor, or nil if we can't tell (chat links, AH rows, etc.).
local function StackCount(tooltip, itemID)
    local ok, count = pcall(function()
        local owner = tooltip.GetOwner and tooltip:GetOwner()
        if not owner then return nil end
        local bag, slot
        if owner.GetBagID then bag = owner:GetBagID() end
        if bag == nil and owner.GetParent and owner:GetParent() and owner:GetParent().GetID then
            bag = owner:GetParent():GetID()
        end
        slot = owner.GetID and owner:GetID()
        if bag == nil or not slot or slot == 0 then return nil end
        local getInfo = (C_Container and C_Container.GetContainerItemInfo) or GetContainerItemInfo
        if not getInfo then return nil end
        local info = getInfo(bag, slot)
        if type(info) == "table" and info.itemID == itemID then return info.stackCount end
        return nil
    end)
    if ok then return count end
end

-- Thin box around just the Dhaubtools lines (first..last) in an item tooltip, so it's clear which addon is talking.
-- Anchored to the line FontStrings, so the game does the layout. Hidden when first/last are nil or the option is off.
local BORDER_COLOR = { 0.3, 0.7, 1 }
local function SetBorder(tooltip, first, last)
    local b = tooltip.socBorder
    local name = tooltip:GetName()
    local topFS = first and last and name and _G[name .. "TextLeft" .. first]
    local botFS = topFS and _G[name .. "TextLeft" .. last]
    if not (botFS and SOC.db and SOC.db.showBorder) then
        if b then b:Hide() end
        return
    end
    if not b then
        b = CreateFrame("Frame", nil, tooltip, "BackdropTemplate")
        b:EnableMouse(false)
        b:SetFrameLevel(tooltip:GetFrameLevel() + 20)
        b:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 2 })
        b:SetBackdropBorderColor(unpack(BORDER_COLOR))
        tooltip.socBorder = b
    end
    b:ClearAllPoints()
    b:SetPoint("LEFT", tooltip, "LEFT", 4, 0)
    b:SetPoint("RIGHT", tooltip, "RIGHT", -4, 0)
    b:SetPoint("TOP", topFS, "TOP", 0, 4)
    b:SetPoint("BOTTOM", botFS, "BOTTOM", 0, -4)
    b:Show()
end

local function AddLines(tooltip, itemID)
    local db = SOC.db
    if not db or not db.enabled or not itemID or not SOC.IsWatched(itemID) then return end

    local skill = SOC.GetCookingSkill() or 0
    local price = SOCPriceData and SOCPriceData[itemID]

    tooltip:AddLine(" ")
    local first = tooltip:NumLines() + 1   -- first line after the spacer is ours

    -- Price (second-lowest listing): per item / per stack
    if db.showPrice then
        if price then
            local count = StackCount(tooltip, itemID)
            local text = Coin(price.p)
            if count and count > 1 then
                text = text .. " / " .. Coin(price.p * count)
            end
            tooltip:AddDoubleLine("AH price:", text, 0.6, 0.8, 1, 1, 1, 1)
            if SOCPriceData.updated then
                local stale = db.staleHours and db.staleHours > 0
                    and (time() - SOCPriceData.updated) > db.staleHours * 3600
                if stale then
                    tooltip:AddLine("  data age " .. AgeText(SOCPriceData.updated) .. " (stale: run the companion)", 1, 0.45, 0.2)
                else
                    tooltip:AddLine("  data age " .. AgeText(SOCPriceData.updated), 0.5, 0.5, 0.5)
                end
            end
        else
            tooltip:AddLine("AH price: no data", 0.6, 0.8, 1)
        end
    end

    -- Conversion (ore -> bar, cloth -> bolt): the converted item's AH price and what you'd net
    local c = SOC.Conversions[itemID]
    if c then
        local outPrice = SOCPriceData and SOCPriceData[c.out]
        if outPrice then
            local _, net = SOC.ConversionFor(itemID)
            tooltip:AddDoubleLine("Converts to " .. c.name .. ":", Coin(outPrice.p) .. " ea", 0.6, 0.8, 1, 1, 1, 1)
            tooltip:AddLine(("  %d in -> %d out"):format(c.inQty, c.outQty), 0.5, 0.5, 0.5)
            if net then
                tooltip:AddDoubleLine("  Net per item after cut and mail:", Coin(net), 0.5, 0.5, 0.5, 1, 1, 1)
            end
        else
            tooltip:AddDoubleLine("Converts to " .. c.name .. ":", "no AH data", 0.6, 0.8, 1, 0.5, 0.5, 0.5)
        end
        -- the assigned crafter does the work, so check its recorded rank (fall back to this toon)
        local crafter = SOC.CrafterFor(c.prof)
        local have
        if crafter and crafter:lower() ~= SOC.SelfKey():lower() then
            local t = SOC.db.toons and SOC.db.toons[crafter]
            have = t and t.profs and t.profs[c.prof] or 0
        else
            have = SOC.ProfessionRank(c.prof)
        end
        if not have or have < c.skill then
            local who = (crafter and crafter:lower() ~= SOC.SelfKey():lower()) and crafter:match("^[^-]+") or "you"
            tooltip:AddLine(("  Needs %s %d (%s has %d)"):format(c.prof, c.skill, who, have or 0), 1, 0.45, 0.2)
        end
    end

    -- Cooking recipes
    local uses = SOC.GetUses(itemID) or {}
    local relevant = {}
    local keepNow, keepSoon = false, false
    for _, use in ipairs(uses) do
        local r = use.recipe
        local diff = SOC.Difficulty(r, skill)
        if diff ~= "trivial" then
            if skill >= r.o then keepNow = true
            elseif r.o <= skill + db.lookAhead then keepSoon = true end
        end
        if not db.skillUpOnly or diff ~= "trivial" then
            relevant[#relevant + 1] = { recipe = r, qty = use.qty, diff = diff }
        end
    end

    if db.showCooking then
        table.sort(relevant, function(x, y)
            local xt, yt = x.diff == "trivial", y.diff == "trivial"
            if xt ~= yt then return yt end
            if x.recipe.o ~= y.recipe.o then return x.recipe.o < y.recipe.o end
            return x.recipe.name < y.recipe.name
        end)
        local shown = 0
        for _, e in ipairs(relevant) do
            if shown >= db.maxLines then break end
            local r = e.recipe
            local locked = skill < r.o
            local c = locked and SOC.Colors.locked or SOC.Colors[e.diff]
            local right = {}
            if locked then right[#right + 1] = "needs " .. r.o end
            if db.known then
                if db.known[r.name] then right[#right + 1] = "learned"
                else right[#right + 1] = SOC.SourceLabels[r.src] or "source unknown" end
            else
                right[#right + 1] = SOC.SourceLabels[r.src] or "source unknown"
            end
            tooltip:AddDoubleLine(("  %s (x%d)"):format(r.name, e.qty), table.concat(right, ", "),
                c[1], c[2], c[3], 0.6, 0.6, 0.6)
            shown = shown + 1
        end
        if #relevant > shown then
            tooltip:AddLine(("  +%d more recipes"):format(#relevant - shown), 0.5, 0.5, 0.5)
        end
        local subclassID = select(7, SOC.ItemInstant(itemID))
        if #uses == 0 and subclassID == 8 then
            tooltip:AddLine("Cooking: no known recipe uses this", 0.5, 0.5, 0.5)
        end
    end

    -- Verdict
    if db.showVerdict then
        local verdict, _, conv = SOC.Evaluate(itemID, skill)
        local style = SOC.VerdictStyle[verdict]
        local text = (verdict == "convert") and ("Convert to " .. conv.name .. ", sell on AH") or style[1]
        tooltip:AddDoubleLine("Verdict:", text, 1, 1, 1, style[2], style[3], style[4])
    end
    return first, tooltip:NumLines()
end

local function Entry(tooltip, itemID, source)
    if SOC.debug then
        SOC.Print(("tooltip hook fired (%s): itemID=%s watched=%s tooltip=%s"):format(
            source, tostring(itemID), tostring(itemID and SOC.IsWatched(itemID) or false),
            tostring(tooltip:GetName())))
    end
    local ok, first, last = pcall(AddLines, tooltip, itemID)
    if not ok then SOC.Print("|cffff4444error:|r " .. tostring(first)) end
    if ok then SetBorder(tooltip, first, last) else SetBorder(tooltip) end
end

-- Hide the border whenever a tooltip is cleared, so it never sticks to spells or other tooltips.
for _, tt in ipairs({ GameTooltip, ItemRefTooltip }) do
    if tt then tt:HookScript("OnTooltipCleared", function(self) SetBorder(self) end) end
end

if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall then
    SOC.hookMode = "TooltipDataProcessor"
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
        local id = data and (data.id or data.itemID)
        Entry(tooltip, id, "post-call")
    end)
else
    -- Older-style fallback
    SOC.hookMode = "OnTooltipSetItem"
    local function hook(tooltip)
        tooltip:HookScript("OnTooltipSetItem", function(self)
            local _, link = self:GetItem()
            if link then Entry(self, (SOC.ItemInstant(link)), "OnTooltipSetItem") end
        end)
    end
    hook(GameTooltip); hook(ItemRefTooltip)
end
