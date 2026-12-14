-- Mage only: small Teleport and Portal buttons on each capital on the world map.
-- Spell IDs and zone map IDs are from memory, except Dalaran's teleport ID, which was supplied.

local CITIES = {
    { name = "Stormwind",     map = 1453, teleport = 3561,    portal = 10059 },
    { name = "Ironforge",     map = 1455, teleport = 3562,    portal = 11416 },
    { name = "Darnassus",     map = 1457, teleport = 3565,    portal = 11419 },
    { name = "Undercity",     map = 1458, teleport = 3563,    portal = 11418 },
    { name = "Orgrimmar",     map = 1454, teleport = 3567,    portal = 11417 },
    { name = "Thunder Bluff", map = 1456, teleport = 3566,    portal = 11420 },
    { name = "Dalaran",       map = nil,  teleport = 1297659 }, -- zone ID not found yet; no portal
}

-- Vanilla-style casts use a reagent: Rune of Teleportation / Rune of Portals.
local TELEPORT_REAGENT = 17031
local PORTAL_REAGENT = 17032

-- TEMP for testing on a warlock: every Teleport button casts Summon Imp (no reagent).
local TEST_WARLOCK = true
local TEST_TELEPORT_SPELL = 688

local ICON_SIZE = 24
local GAP = 2

local enabled = false
local canvas, overlay
local markers = {}
local lastMapID, lastW, lastH

-- Root options page checkbox; on by default.
local function mapButtonsEnabled()
    return DhaubtoolsDB == nil or DhaubtoolsDB.mapPortals ~= false
end

local function IsKnown(spellID)
    if IsPlayerSpell then return IsPlayerSpell(spellID) end
    return IsSpellKnown and IsSpellKnown(spellID) or false
end

local function SpellName(spellID)
    return C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spellID)
end

local function SpellTexture(spellID)
    return C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(spellID)
end

local function ReagentCount(itemID)
    if C_Item and C_Item.GetItemCount then return C_Item.GetItemCount(itemID) end
    return GetItemCount(itemID)
end

-- Centre of a zone map, normalised to the map being shown. Returns nil if it is not on that map.
local function NormalizedCenter(zoneMapID, shownMapID)
    local a, b, c, d = C_Map.GetMapRectOnMap(zoneMapID, shownMapID)
    if not a then return nil end
    -- This client returns plain numbers (x1, y1, x2, y2); older builds return two vectors.
    if type(a) == "number" then
        if a == c or b == d then return nil end -- zero-size rect: not on this map
        return (a + c) / 2, (b + d) / 2
    end
    local x1, y1 = a:GetXY()
    local x2, y2 = b:GetXY()
    return (x1 + x2) / 2, (y1 + y2) / 2
end

local function CreateSpellButton(parent, city, spellID, kind, reagentID)
    local b = CreateFrame("Button", nil, parent, "SecureActionButtonTemplate")
    b:SetSize(ICON_SIZE, ICON_SIZE)
    b:RegisterForClicks("AnyUp", "AnyDown")
    b.spellID = spellID
    b.reagentID = reagentID
    b.spellName = SpellName(spellID)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    b.icon:SetTexture(SpellTexture(spellID))
    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(kind .. ": " .. city.name)
        GameTooltip:AddLine(self.spellName or "", 0.8, 0.8, 0.8)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

local function BuildMarkers()
    for _, city in ipairs(CITIES) do
        local m = { city = city, buttons = {} }
        m.frame = CreateFrame("Frame", nil, overlay)
        m.frame:SetSize(ICON_SIZE * 2 + GAP, ICON_SIZE)
        if city.teleport then
            local teleportID = TEST_WARLOCK and TEST_TELEPORT_SPELL or city.teleport
            local reagent = not TEST_WARLOCK and TELEPORT_REAGENT or nil
            m.buttons[#m.buttons + 1] = CreateSpellButton(m.frame, city, teleportID, "Teleport", reagent)
        end
        if city.portal then
            m.buttons[#m.buttons + 1] = CreateSpellButton(m.frame, city, city.portal, "Portal", PORTAL_REAGENT)
        end
        markers[#markers + 1] = m
    end
end

-- Shows only the spells the player knows. Secure attributes can't change in combat,
-- so this is skipped then and re-run on PLAYER_REGEN_ENABLED.
local function UpdateButtons()
    if InCombatLockdown() then return end
    for _, m in ipairs(markers) do
        local x = 0
        for _, b in ipairs(m.buttons) do
            local known = IsKnown(b.spellID)
            b:SetShown(known)
            if known then
                b:SetAttribute("type", "spell")
                b:SetAttribute("spell", b.spellName)
                b:ClearAllPoints()
                b:SetPoint("LEFT", m.frame, "LEFT", x, 0)
                x = x + ICON_SIZE + GAP
            end
        end
        m.hasAny = x > 0
    end
    lastMapID = nil -- force a reposition on the next frame
end

-- Greys out a button when the player has none of its reagent. Safe in combat.
local function UpdateReagents()
    for _, m in ipairs(markers) do
        for _, b in ipairs(m.buttons) do
            b.icon:SetDesaturated(b.reagentID ~= nil and ReagentCount(b.reagentID) == 0)
        end
    end
end

-- TEMP debug: remove after diagnosis. Prints whenever the displayed map changes.
local function DebugMap(mapID)
    local mi = C_Map.GetMapInfo(mapID)
    print("|cff33ff99DHT map|r mapID=" .. tostring(mapID) .. " name=" .. tostring(mi and mi.name) .. " canvas=" .. tostring(canvas:GetWidth()) .. "x" .. tostring(canvas:GetHeight()))
    for _, k in ipairs(C_Map.GetMapChildrenInfo and C_Map.GetMapChildrenInfo(mapID) or {}) do
        print("|cff33ff99DHT child|r " .. tostring(k.mapID) .. " " .. tostring(k.name))
    end
    for _, m in ipairs(markers) do
        if m.city.map then
            local ok, nx, ny = pcall(NormalizedCenter, m.city.map, mapID)
            local a, b, c, d = C_Map.GetMapRectOnMap(m.city.map, mapID)
            local zi = C_Map.GetMapInfo(m.city.map)
            print("|cff33ff99DHT map|r " .. m.city.name .. " zone=" .. tostring(m.city.map) .. " (" .. tostring(zi and zi.name) .. ") raw=" .. tostring(a) .. "," .. tostring(b) .. "," .. tostring(c) .. "," .. tostring(d) .. " x=" .. tostring(nx) .. " y=" .. tostring(ny))
        end
    end
end

-- Runs while the map is shown. Only re-anchors when the map or canvas size changes.
local function Reposition()
    local mapID = WorldMapFrame:GetMapID()
    local w, h = canvas:GetWidth(), canvas:GetHeight()
    if mapID == lastMapID and w == lastW and h == lastH then return end
    lastMapID, lastW, lastH = mapID, w, h
    DebugMap(mapID) -- TEMP
    for _, m in ipairs(markers) do
        local ok, nx, ny = pcall(NormalizedCenter, m.city.map, mapID)
        if ok and nx and m.hasAny then
            m.frame:ClearAllPoints()
            m.frame:SetPoint("CENTER", overlay, "TOPLEFT", nx * w, -ny * h)
            m.frame:Show()
        else
            m.frame:Hide()
        end
    end
end

local function Setup()
    if not overlay then
        if WorldMapFrame.GetCanvas then
            canvas = WorldMapFrame:GetCanvas()
        elseif WorldMapFrame.ScrollContainer then
            canvas = WorldMapFrame.ScrollContainer.Child
        end
        if not canvas then return end
        overlay = CreateFrame("Frame", nil, canvas)
        overlay:SetAllPoints(canvas)
        overlay:SetFrameLevel(canvas:GetFrameLevel() + 20)
        BuildMarkers()
        overlay:SetScript("OnUpdate", Reposition)
    end
    overlay:SetShown(mapButtonsEnabled())
    UpdateButtons()
    UpdateReagents()
end

-- TEMP: /dhtpos prints the cursor's normalized position on the shown world map, for placing icons.
SLASH_DHTPOS1 = "/dhtpos"
SlashCmdList.DHTPOS = function()
    if not WorldMapFrame or not WorldMapFrame.GetNormalizedCursorPosition then return end
    local x, y = WorldMapFrame:GetNormalizedCursorPosition()
    print("|cff33ff99DHT pos|r map=" .. tostring(WorldMapFrame:GetMapID()) .. " x=" .. string.format("%.3f", x or 0) .. " y=" .. string.format("%.3f", y or 0))
end

local driver = CreateFrame("Frame")
driver:RegisterEvent("PLAYER_ENTERING_WORLD")
driver:RegisterEvent("SPELLS_CHANGED")
driver:RegisterEvent("PLAYER_REGEN_ENABLED")
driver:RegisterEvent("BAG_UPDATE_DELAYED")
driver:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_ENTERING_WORLD" and not enabled then
        local _, class = UnitClass("player")
        if (class == "MAGE" or class == "WARLOCK") and WorldMapFrame then
            enabled = true
            WorldMapFrame:HookScript("OnShow", Setup)
        end
    end
    if not enabled or not overlay then return end
    if event == "BAG_UPDATE_DELAYED" then
        UpdateReagents()
    else
        UpdateButtons()
        UpdateReagents()
    end
end)
