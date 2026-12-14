-- Mage only: small Teleport and Portal buttons on each capital on the world map.
-- Spell IDs are from memory, except Dalaran's teleport ID, which was supplied.
-- views: measured centre of each capital (normalized) on the map views it appears on.
-- Capitals show on Azeroth, their continent, and the zone maps listed here (not on other zones).
local AZEROTH_MAP, KALIMDOR_MAP, EK_MAP = 947, 1414, 1415

local CITIES = {
    { name = "Stormwind",     teleport = 3561,    portal = 10059, views = { [AZEROTH_MAP] = { 0.722, 0.642 }, [EK_MAP] = { 0.420, 0.710 }, [1429] = { 0.232, 0.367 } } }, -- 1429 Elwynn
    { name = "Ironforge",     teleport = 3562,    portal = 11416, views = { [AZEROTH_MAP] = { 0.745, 0.502 }, [EK_MAP] = { 0.460, 0.531 }, [1426] = { 0.563, 0.347 } } }, -- 1426 Dun Morogh
    { name = "Darnassus",     teleport = 3565,    portal = 11419, views = { [AZEROTH_MAP] = { 0.145, 0.157 }, [KALIMDOR_MAP] = { 0.385, 0.117 }, [1438] = { 0.273, 0.548 } } }, -- 1438 Teldrassil
    { name = "Undercity",     teleport = 3563,    portal = 11418, views = { [AZEROTH_MAP] = { 0.726, 0.266 }, [EK_MAP] = { 0.426, 0.242 }, [1420] = { 0.615, 0.716 } } }, -- 1420 Tirisfal
    { name = "Orgrimmar",     teleport = 3567,    portal = 11417, views = { [AZEROTH_MAP] = { 0.288, 0.450 }, [KALIMDOR_MAP] = { 0.443, 0.570 }, [1411] = { 0.452, 0.104 }, [1413] = { 0.694, 0.040 } } }, -- 1411 Durotar, 1413 Barrens
    { name = "Thunder Bluff", teleport = 3566,    portal = 11420, views = { [AZEROTH_MAP] = { 0.194, 0.533 }, [KALIMDOR_MAP] = { 0.562, 0.465 }, [1412] = { 0.410, 0.310 }, [1413] = { 0.261, 0.441 } } }, -- 1412 Mulgore, 1413 Barrens
    { name = "Dalaran",      teleport = 1297659, noNudge = true, views = { [AZEROTH_MAP] = { 0.745, 0.316 }, [EK_MAP] = { 0.462, 0.288 }, [1416] = { 0.168, 0.664 }, [1421] = { 0.828, 0.454 } } }, -- 1416 Alterac, 1421 Silverpine
}

-- Vanilla-style casts use a reagent: Rune of Teleportation / Rune of Portals.
local TELEPORT_REAGENT = 17031
local PORTAL_REAGENT = 17032

-- TEMP for testing on a warlock: every Teleport button casts Summon Imp (no reagent).
local TEST_WARLOCK = true
local TEST_TELEPORT_SPELL = 688

local ICON_SIZE = 30
local GAP = 2
local BORDER = 3 -- ring width in px
local CIRCLE_MASK = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"

-- Arcane purple (top) to arcane blue (bottom).
local function SetArcaneGradient(tex)
    local r1, g1, b1 = 0.55, 0.25, 0.95
    local r2, g2, b2 = 0.20, 0.50, 1.00
    if CreateColor and tex.SetGradient then
        tex:SetGradient("VERTICAL", CreateColor(r1, g1, b1, 1), CreateColor(r2, g2, b2, 1))
    elseif tex.SetGradientAlpha then
        tex:SetGradientAlpha("VERTICAL", r1, g1, b1, 1, r2, g2, b2, 1)
    end
end

local enabled = false
local canvas, overlay
local markers = {}
local lastMapID, lastW, lastH
-- TEMP drag mode (/dhtdrag): drag a capital to move it on the map being shown.
local dragMode, dragCity, dragMap = false, nil, nil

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

-- Capital position on the map being shown, normalized. Returns nil if the capital is not shown there.
local function LocalPosition(city, shownMapID)
    local p = city.views[shownMapID]
    if not p then return nil end
    return p[1], p[2]
end

local function CreateSpellButton(parent, city, spellID, kind, reagentID)
    local b = CreateFrame("Button", nil, parent, "SecureActionButtonTemplate")
    b:SetSize(ICON_SIZE, ICON_SIZE)
    b:RegisterForClicks("AnyUp", "AnyDown")
    b.spellID = spellID
    b.reagentID = reagentID
    b.spellName = SpellName(spellID)
    -- Circular arcane ring with the spell icon inset inside it.
    local ring = b:CreateTexture(nil, "BACKGROUND")
    ring:SetAllPoints()
    ring:SetColorTexture(1, 1, 1, 1)
    SetArcaneGradient(ring)
    local ringMask = b:CreateMaskTexture()
    ringMask:SetTexture(CIRCLE_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    ringMask:SetAllPoints()
    ring:AddMaskTexture(ringMask)

    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", BORDER, -BORDER)
    b.icon:SetPoint("BOTTOMRIGHT", -BORDER, BORDER)
    b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    b.icon:SetTexture(SpellTexture(spellID))
    local iconMask = b:CreateMaskTexture()
    iconMask:SetTexture(CIRCLE_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    iconMask:SetPoint("TOPLEFT", BORDER, -BORDER)
    iconMask:SetPoint("BOTTOMRIGHT", -BORDER, BORDER)
    b.icon:AddMaskTexture(iconMask)

    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    local hlMask = b:CreateMaskTexture()
    hlMask:SetTexture(CIRCLE_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    hlMask:SetAllPoints()
    b:GetHighlightTexture():AddMaskTexture(hlMask)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(kind .. ": " .. city.name)
        GameTooltip:AddLine(self.spellName or "", 0.8, 0.8, 0.8)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnDragStart", function()
        if dragMode then dragCity, dragMap = city, WorldMapFrame:GetMapID() end
    end)
    b:SetScript("OnDragStop", function()
        if not dragCity then return end
        local v = dragCity.views[dragMap]
        print("|cff33ff99DHT pos|r " .. dragCity.name .. " map=" .. dragMap .. " x=" .. string.format("%.3f", v[1]) .. " y=" .. string.format("%.3f", v[2]))
        dragCity, dragMap = nil, nil
        lastMapID = nil -- re-anchor with the nudge applied
    end)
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

-- Horizontal icon offset in px per view. Azeroth was tuned to -5; the continents to +11.
local NUDGE_PX = { [AZEROTH_MAP] = -5, [KALIMDOR_MAP] = 11, [EK_MAP] = 11 }

local function NudgeFor(city, mapID)
    return city.noNudge and 0 or (NUDGE_PX[mapID] or 0)
end

-- Runs while the map is shown. Only re-anchors when the map or canvas size changes.
local function Reposition()
    local mapID = WorldMapFrame:GetMapID()
    local w, h = canvas:GetWidth(), canvas:GetHeight()
    if dragCity then
        -- Icon follows the cursor; the stored raw value leaves out the nudge.
        local nx, ny = WorldMapFrame:GetNormalizedCursorPosition()
        if nx and dragMap == mapID then
            dragCity.views[mapID] = { nx - NudgeFor(dragCity, mapID) / w, ny }
            for _, m in ipairs(markers) do
                if m.city == dragCity then
                    m.frame:ClearAllPoints()
                    m.frame:SetPoint("CENTER", overlay, "TOPLEFT", nx * w, -ny * h)
                end
            end
        end
        return
    end
    if mapID == lastMapID and w == lastW and h == lastH then return end
    lastMapID, lastW, lastH = mapID, w, h
    for _, m in ipairs(markers) do
        local ok, nx, ny = pcall(LocalPosition, m.city, mapID)
        if ok and nx and m.hasAny then
            m.frame:ClearAllPoints()
            local dx = NudgeFor(m.city, mapID)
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
        overlay:SetFrameStrata("DIALOG") -- the map's own art sits above a HIGH-strata overlay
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

SLASH_DHTDRAG1 = "/dhtdrag"
SlashCmdList.DHTDRAG = function()
    dragMode = not dragMode
    print("|cff33ff99DHT|r icon drag " .. (dragMode and "ON" or "OFF"))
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
