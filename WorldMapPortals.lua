-- Mage only: one icon per capital on the world map. Click casts Teleport, Shift+click casts Portal.
-- Spell IDs are from memory, except Dalaran's teleport ID, which was supplied.
-- views: measured centre of each capital (normalized) on the map views it appears on.
-- Capitals show on Azeroth, their continent, and the zone maps listed here (not on other zones).
local _, ns = ...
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
local SafeReposition -- defined with the diagnostics below

-- Root options page checkbox; on by default.
local function mapButtonsEnabled()
    return DhaubtoolsDB == nil or DhaubtoolsDB.mapPortals ~= false
end

local function SpellName(spellID)
    return C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spellID)
end

-- Known spells by name -> spellID, read from the spellbook. Mage teleports/portals can sit
-- inside Teleport/Portal flyouts, and Forever may use its own spell IDs (see Dalaran), so
-- matching only the classic IDs is not enough.
local SPELL_BANK = (Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player) or BOOKTYPE_SPELL
local ITEM_TYPE = Enum and Enum.SpellBookItemType or {}
local knownByName = {}

local function AddKnown(spellID)
    local name = spellID and spellID ~= 0 and SpellName(spellID)
    if name then knownByName[name] = spellID end
end

local function ScanFlyout(flyoutID)
    if not (GetFlyoutInfo and GetFlyoutSlotInfo) then return end
    local _, _, numSlots = GetFlyoutInfo(flyoutID)
    for slot = 1, numSlots or 0 do
        local spellID, overrideID, isKnown = GetFlyoutSlotInfo(flyoutID, slot)
        if isKnown then
            AddKnown(spellID)
            if overrideID and overrideID ~= spellID then AddKnown(overrideID) end
        end
    end
end

local function ScanSpellbook()
    wipe(knownByName)
    if not (C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines) then return end
    for line = 1, C_SpellBook.GetNumSpellBookSkillLines() do
        local skill = C_SpellBook.GetSpellBookSkillLineInfo(line)
        if skill then
            for i = skill.itemIndexOffset + 1, skill.itemIndexOffset + skill.numSpellBookItems do
                local info = C_SpellBook.GetSpellBookItemInfo and C_SpellBook.GetSpellBookItemInfo(i, SPELL_BANK)
                if info then
                    if info.itemType == ITEM_TYPE.Flyout then
                        ScanFlyout(info.actionID)
                    elseif info.itemType == ITEM_TYPE.Spell then -- skips FutureSpell (not learned yet)
                        AddKnown(info.spellID or info.actionID)
                    end
                end
            end
        end
    end
end

-- Returns the spellID the player actually knows for this teleport/portal, or nil.
local function Resolve(spellID, fallbackName)
    if not spellID then return nil end
    if IsPlayerSpell and IsPlayerSpell(spellID) then return spellID end
    if IsSpellKnown and IsSpellKnown(spellID) then return spellID end
    local name = SpellName(spellID)
    return (name and knownByName[name]) or knownByName[fallbackName]
end

local function KnownTeleport(city) return Resolve(city.teleport, "Teleport: " .. city.name) end
local function KnownPortal(city) return Resolve(city.portal, "Portal: " .. city.name) end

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

local function CreateCityButton(parent, city)
    local b = CreateFrame("Button", nil, parent, "SecureActionButtonTemplate")
    b:SetSize(ICON_SIZE, ICON_SIZE)
    b:RegisterForClicks("AnyUp", "AnyDown")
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
    b.icon:SetTexture(SpellTexture(city.teleport))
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
    b:SetScript("OnEnter", function()
        GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
        GameTooltip:SetText(city.name)
        GameTooltip:AddLine("Click: Teleport", 0.8, 0.8, 0.8)
        if KnownPortal(city) then
            GameTooltip:AddLine("Shift+click: Portal", 0.8, 0.8, 0.8)
        end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

local function BuildMarkers()
    for _, city in ipairs(CITIES) do
        local m = { city = city }
        m.frame = CreateFrame("Frame", nil, overlay)
        m.frame:SetSize(ICON_SIZE * 2 + GAP, ICON_SIZE) -- icon sits where the old Teleport button was, so positions still match
        m.button = CreateCityButton(m.frame, city)
        m.button:SetPoint("LEFT", m.frame, "LEFT", 0, 0)
        markers[#markers + 1] = m
    end
end

-- Shows only the spells the player knows. Secure attributes can't change in combat,
-- so this is skipped then and re-run on PLAYER_REGEN_ENABLED.
local function UpdateButtons()
    if InCombatLockdown() then return end
    ScanSpellbook()
    for _, m in ipairs(markers) do
        local b, city = m.button, m.city
        local tele = KnownTeleport(city)
        local port = KnownPortal(city)
        b:SetAttribute("type1", tele and "spell" or nil)
        b:SetAttribute("spell1", tele and SpellName(tele) or nil)
        b:SetAttribute("shift-type1", port and "spell" or nil)
        b:SetAttribute("shift-spell1", port and SpellName(port) or nil)
        local tex = (tele or port) and SpellTexture(tele or port)
        if tex then b.icon:SetTexture(tex) end
        m.hasAny = (tele or port) ~= nil
        b:SetShown(m.hasAny)
    end
    lastMapID = nil -- force a reposition on the next frame
end

-- Greys the icon when the Teleport reagent is missing (the default click). Safe in combat.
local function UpdateReagents()
    for _, m in ipairs(markers) do
        m.button.icon:SetDesaturated(ReagentCount(TELEPORT_REAGENT) == 0)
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
        overlay:SetScript("OnUpdate", function() SafeReposition() end)
    end
    overlay:SetShown(mapButtonsEnabled())
    UpdateButtons()
    UpdateReagents()
end

-- ===== Diagnostics: /dht mapdebug =====
-- Builds a plain-text report of every stage (load, enable, setup, spell detection, positioning),
-- shows it in a copy box and saves it to DhaubtoolsDB.mapDebug (written to
-- WTF/Account/<account>/SavedVariables/Dhaubtools.lua on /reload or logout).
local lastError, setupRuns, repositionErrors = nil, 0, 0

local function ErrWithStack(e)
    return tostring(e) .. "\n" .. (debugstack and debugstack(2, 8, 0) or "")
end

local function SafeSetup()
    setupRuns = setupRuns + 1
    local ok, err = xpcall(Setup, ErrWithStack)
    if not ok then
        lastError = "Setup: " .. err
        geterrorhandler()(err)
    end
end

function SafeReposition()
    local ok, err = xpcall(Reposition, ErrWithStack)
    if not ok then
        repositionErrors = repositionErrors + 1
        if repositionErrors == 1 then
            lastError = "Reposition: " .. err
            geterrorhandler()(err)
        end
    end
end

local function S(v) if v == nil then return "nil" end return tostring(v) end

-- Calls f safely; returns its first results, or "ERR:<msg>" if it throws, or "n/a" if f is missing.
local function Try(f, ...)
    if type(f) ~= "function" then return "n/a" end
    local ok, a, b, c, d, e = pcall(f, ...)
    if not ok then return "ERR:" .. tostring(a) end
    return a, b, c, d, e
end

local function BuildReport()
    local out = {}
    local function L(...)
        local parts = {}
        for i = 1, select("#", ...) do parts[#parts + 1] = S((select(i, ...))) end
        out[#out + 1] = table.concat(parts, " ")
    end
    local verdicts = {}
    local function V(msg) verdicts[#verdicts + 1] = msg end

    L("== DHT WorldMapPortals diagnostics ==")
    L("Paste this whole report to the coding assistant. Read the VERDICT section first.")
    L("build:", Try(GetBuildInfo))
    L("class:", select(2, UnitClass("player")), "enabled:", enabled, "WorldMapFrame:", WorldMapFrame ~= nil,
        "setupRuns:", setupRuns, "combat:", InCombatLockdown())
    L("toggle(mapPortals):", mapButtonsEnabled(), "canvas:", canvas ~= nil, "overlay:", overlay ~= nil, "markers:", #markers)
    if WorldMapFrame then
        L("map shown:", WorldMapFrame:IsShown(), "mapID:", Try(WorldMapFrame.GetMapID, WorldMapFrame),
            "GetCanvas:", type(WorldMapFrame.GetCanvas), "ScrollContainer:", WorldMapFrame.ScrollContainer ~= nil)
    end
    if canvas then
        L("canvas size:", canvas:GetWidth(), canvas:GetHeight(), "strata:", canvas:GetFrameStrata(), "level:", canvas:GetFrameLevel())
    end
    if overlay then
        L("overlay shown:", overlay:IsShown(), "visible:", overlay:IsVisible(), "size:", overlay:GetWidth(), overlay:GetHeight(),
            "strata:", overlay:GetFrameStrata(), "level:", overlay:GetFrameLevel(), "OnUpdate:", overlay:GetScript("OnUpdate") ~= nil)
    end
    L("lastMapID:", lastMapID, "lastW/H:", lastW, lastH, "repositionErrors:", repositionErrors)

    L("-- API --")
    L("IsPlayerSpell:", type(IsPlayerSpell), "IsSpellKnown:", type(IsSpellKnown), "C_Spell.GetSpellName:", type(C_Spell and C_Spell.GetSpellName))
    L("C_SpellBook:", C_SpellBook ~= nil, "GetNumSpellBookSkillLines:", type(C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines),
        "GetSpellBookItemInfo:", type(C_SpellBook and C_SpellBook.GetSpellBookItemInfo),
        "IsSpellInSpellBook:", type(C_SpellBook and C_SpellBook.IsSpellInSpellBook))
    L("GetFlyoutInfo:", type(GetFlyoutInfo), "GetFlyoutSlotInfo:", type(GetFlyoutSlotInfo), "SPELL_BANK:", SPELL_BANK)
    local types = {}
    for k, v in pairs(ITEM_TYPE) do types[#types + 1] = k .. "=" .. S(v) end
    L("Enum.SpellBookItemType:", #types > 0 and table.concat(types, ",") or "MISSING")

    local scanOK, scanErr = pcall(ScanSpellbook)
    local nKnown = 0
    for _ in pairs(knownByName) do nKnown = nKnown + 1 end
    L("ScanSpellbook ok:", scanOK, scanOK and "" or scanErr, "known spells:", nKnown)

    L("-- Cities (current mapID decides which show) --")
    local mapID = WorldMapFrame and Try(WorldMapFrame.GetMapID, WorldMapFrame)
    local anyResolved, anyFrameShown = false, false
    for i, city in ipairs(CITIES) do
        local tele = Try(KnownTeleport, city)
        local port = Try(KnownPortal, city)
        if type(tele) == "number" or type(port) == "number" then anyResolved = true end
        L(string.format("[%s] tID=%s name=%s IPS=%s ISK=%s inBook=%s | pID=%s name=%s IPS=%s ISK=%s | resolved tele=%s port=%s | onThisMap=%s",
            city.name, S(city.teleport), S(SpellName(city.teleport)), S(Try(IsPlayerSpell, city.teleport)), S(Try(IsSpellKnown, city.teleport)),
            S(C_SpellBook and Try(C_SpellBook.IsSpellInSpellBook, city.teleport, SPELL_BANK, true)),
            S(city.portal), S(city.portal and SpellName(city.portal)), S(city.portal and Try(IsPlayerSpell, city.portal)),
            S(city.portal and Try(IsSpellKnown, city.portal)), S(tele), S(port), S(city.views[mapID] ~= nil)))
        local m = markers[i]
        if m then
            local p, rel, rp, x, y = m.frame:GetPoint(1)
            if m.frame:IsShown() then anyFrameShown = true end
            L(string.format("    marker hasAny=%s frameShown=%s frameVisible=%s btnShown=%s point=%s,%s,%s type1=%s spell1=%s shift-spell1=%s",
                S(m.hasAny), S(m.frame:IsShown()), S(m.frame:IsVisible()), S(m.button:IsShown()), S(p), S(x), S(y),
                S(m.button:GetAttribute("type1")), S(m.button:GetAttribute("spell1")), S(m.button:GetAttribute("shift-spell1"))))
        end
    end

    L("-- Spellbook entries matching Teleport/Portal, and all flyouts --")
    if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines then
        for line = 1, (tonumber((Try(C_SpellBook.GetNumSpellBookSkillLines))) or 0) do
            local skill = Try(C_SpellBook.GetSpellBookSkillLineInfo, line)
            if type(skill) == "table" then
                L("skillLine", line, skill.name, "offset", skill.itemIndexOffset, "count", skill.numSpellBookItems)
                for idx = skill.itemIndexOffset + 1, skill.itemIndexOffset + skill.numSpellBookItems do
                    local name = Try(C_SpellBook.GetSpellBookItemName, idx, SPELL_BANK)
                    local info = Try(C_SpellBook.GetSpellBookItemInfo, idx, SPELL_BANK)
                    local isFlyout = type(info) == "table" and info.itemType == ITEM_TYPE.Flyout
                    local nameStr = S(name)
                    if isFlyout or nameStr:find("Teleport") or nameStr:find("Portal") then
                        if type(info) == "table" then
                            L("  idx", idx, "name", nameStr, "itemType", info.itemType, "actionID", info.actionID, "spellID", info.spellID,
                                "passive", info.isPassive, "offSpec", info.isOffSpec)
                        else
                            L("  idx", idx, "name", nameStr, "info(raw)", info)
                        end
                        if isFlyout then
                            local fname, fdesc, numSlots, fknown = Try(GetFlyoutInfo, info.actionID)
                            L("    flyout", info.actionID, "name", fname, "slots", numSlots, "known", fknown)
                            for slot = 1, (type(numSlots) == "number" and numSlots or 0) do
                                local sid, oid, sknown, sname = Try(GetFlyoutSlotInfo, info.actionID, slot)
                                L("      slot", slot, "spellID", sid, "overrideID", oid, "isKnown", sknown, "name", sname)
                            end
                        end
                    end
                end
            else
                L("skillLine", line, "info:", skill)
            end
        end
    else
        L("C_SpellBook missing")
    end
    -- Legacy (classic-era) spellbook API, in case this client exposes the mage spells only there.
    if GetNumSpellTabs and GetSpellTabInfo and GetSpellBookItemName then
        L("-- Legacy spellbook API --")
        for tab = 1, (tonumber((Try(GetNumSpellTabs))) or 0) do
            local tname, _, offset, num = Try(GetSpellTabInfo, tab)
            L("tab", tab, tname, "offset", offset, "num", num)
            if type(offset) == "number" and type(num) == "number" then
                for idx = offset + 1, offset + num do
                    local name = S(Try(GetSpellBookItemName, idx, BOOKTYPE_SPELL or "spell"))
                    if name:find("Teleport") or name:find("Portal") then
                        L("  idx", idx, "name", name, "info", Try(GetSpellBookItemInfo, idx, BOOKTYPE_SPELL or "spell"))
                    end
                end
            end
        end
    end

    L("lastError:", lastError or "none")

    -- Verdict: first failing stage, in order.
    if select(2, UnitClass("player")) ~= "MAGE" then V("Not a mage: module is mage only (driver checks class == MAGE).") end
    if not enabled then V("Module not enabled: PLAYER_ENTERING_WORLD class check failed or WorldMapFrame was nil.") end
    if enabled and setupRuns == 0 then V("Map never opened since load (open the map, then rerun /dht mapdebug).") end
    if setupRuns > 0 and not overlay then V("Setup ran but no overlay: canvas not found (GetCanvas/ScrollContainer.Child). See lastError.") end
    if not mapButtonsEnabled() then V("Map buttons option is OFF in /dht options.") end
    if not scanOK then V("ScanSpellbook threw: " .. S(scanErr)) end
    if overlay and not anyResolved then
        V("Spell detection failed: no capital resolved. Compare city IDs/names above with the spellbook dump; fix CITIES IDs or Resolve().")
    end
    if anyResolved and overlay and not anyFrameShown then
        V("Spells resolved but no marker shown on this map: check mapID vs CITIES views (onThisMap) and Reposition.")
    end
    if anyFrameShown and overlay and not overlay:IsVisible() then V("Markers shown but overlay not visible (toggle or parent hidden).") end
    if anyFrameShown and overlay and overlay:IsVisible() then
        V("Markers are shown and visible: if you still can't see them, it's draw order (strata/level) or position (point x,y vs canvas size).")
    end
    if lastError then V("A Lua error was caught; see lastError.") end
    L("-- VERDICT --")
    if #verdicts == 0 then V("No failing stage detected.") end
    for _, v in ipairs(verdicts) do L("* " .. v) end
    return table.concat(out, "\n")
end

local copyFrame
local function ShowCopyBox(text)
    if not copyFrame then
        local f = CreateFrame("Frame", "DhaubtoolsMapDebugFrame", UIParent)
        f:SetSize(760, 480)
        f:SetPoint("CENTER")
        f:SetFrameStrata("FULLSCREEN_DIALOG")
        f:EnableMouse(true)
        f:SetMovable(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", f.StartMoving)
        f:SetScript("OnDragStop", f.StopMovingOrSizing)
        local bg = f:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(0, 0, 0, 0.9)
        local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        title:SetPoint("TOPLEFT", 10, -8)
        title:SetText("DHT map diagnostics - Ctrl+A then Ctrl+C to copy")
        local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", 0, 0)
        local sf = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
        sf:SetPoint("TOPLEFT", 10, -30)
        sf:SetPoint("BOTTOMRIGHT", -30, 10)
        local eb = CreateFrame("EditBox", nil, sf)
        eb:SetMultiLine(true)
        eb:SetAutoFocus(false)
        eb:SetFontObject(ChatFontNormal)
        eb:SetWidth(710)
        eb:SetHeight(440)
        eb:SetScript("OnEscapePressed", function() f:Hide() end)
        sf:SetScrollChild(eb)
        f.eb = eb
        tinsert(UISpecialFrames, "DhaubtoolsMapDebugFrame")
        copyFrame = f
    end
    copyFrame.eb:SetText(text)
    copyFrame:Show()
    copyFrame.eb:SetFocus()
    copyFrame.eb:HighlightText()
end

function ns.MapPortalsDebug()
    local ok, report = xpcall(BuildReport, ErrWithStack)
    if not ok then report = "BuildReport failed: " .. S(report) end
    if DhaubtoolsDB then DhaubtoolsDB.mapDebug = report end
    local verdict = report:match("%-%- VERDICT %-%-\n([^\n]*)")
    print("|cff33ff99DHT|r map debug: " .. (verdict or "see box") .. " (saved to SavedVariables on /reload)")
    ShowCopyBox(report)
end

local driver = CreateFrame("Frame")
driver:RegisterEvent("PLAYER_ENTERING_WORLD")
driver:RegisterEvent("SPELLS_CHANGED")
driver:RegisterEvent("PLAYER_REGEN_ENABLED")
driver:RegisterEvent("BAG_UPDATE_DELAYED")
driver:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_ENTERING_WORLD" and not enabled then
        local _, class = UnitClass("player")
        if class == "MAGE" and WorldMapFrame then
            enabled = true
            WorldMapFrame:HookScript("OnShow", SafeSetup)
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
