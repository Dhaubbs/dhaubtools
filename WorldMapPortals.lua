-- Mage only: small Teleport and Portal buttons on each capital on the world map.
-- Spell IDs are from memory, except Dalaran's teleport ID, which was supplied.
-- x, y: measured centre of each capital on the Azeroth world map (normalized).

local CITIES = {
    { name = "Stormwind",     x = 0.722, y = 0.642, teleport = 3561,    portal = 10059 },
    { name = "Ironforge",     x = 0.745, y = 0.502, teleport = 3562,    portal = 11416 },
    { name = "Darnassus",     x = 0.145, y = 0.157, teleport = 3565,    portal = 11419 },
    { name = "Undercity",     x = 0.726, y = 0.266, teleport = 3563,    portal = 11418 },
    { name = "Orgrimmar",     x = 0.288, y = 0.450, teleport = 3567,    portal = 11417 },
    { name = "Thunder Bluff", x = 0.194, y = 0.533, teleport = 3566,    portal = 11420 },
    { name = "Dalaran",      x = 0.745, y = 0.316, teleport = 1297659, noNudge = true }, -- in Alterac on this server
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

-- Capital position normalized to the map being shown. Returns nil if it is not on that map.
-- Positions are measured on the Azeroth map; other views are converted using the child's rect on it.
local AZEROTH_MAP = 947

local function LocalPosition(city, shownMapID)
    if not city.x then return nil end
    if shownMapID == AZEROTH_MAP then return city.x, city.y end
    local a, b, c, d = C_Map.GetMapRectOnMap(shownMapID, AZEROTH_MAP)
    if type(a) ~= "number" or a == c or b == d then return nil end
    local x = (city.x - a) / (c - a)
    local y = (city.y - b) / (d - b)
    if x < 0 or x > 1 or y < 0 or y > 1 then return nil end
    return x, y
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

local NUDGE_PX = 5

-- Runs while the map is shown. Only re-anchors when the map or canvas size changes.
local function Reposition()
    local mapID = WorldMapFrame:GetMapID()
    local w, h = canvas:GetWidth(), canvas:GetHeight()
    if mapID == lastMapID and w == lastW and h == lastH then return end
    lastMapID, lastW, lastH = mapID, w, h
    for _, m in ipairs(markers) do
        local ok, nx, ny = pcall(LocalPosition, m.city, mapID)
        if ok and nx and m.hasAny then
            m.frame:ClearAllPoints()
            local dx = m.city.noNudge and 0 or -NUDGE_PX -- measured offset: icons sat 5px right
            m.frame:SetPoint("CENTER", overlay, "TOPLEFT", nx * w + dx, -ny * h)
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
