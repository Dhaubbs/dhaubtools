-- Warlock only: when you enter a party dungeon, a small window lists the party members who are
-- outside the dungeon with you and alive. Clicking a name casts your summon on them. A member with
-- a pending summon gets an icon. The window only appears when someone is listed. Close it to hide
-- it until you leave the dungeon; minimize it to its title bar. Drag the title bar to move it.
-- Nothing polls: the list is built on dungeon entry and when a member joins or leaves the group.

local _, ns = ...

local SUMMON_SPELL = "Ritual of Summoning"
local MAX_ROWS = 4                  -- party members other than you
local WIDTH, HEADER = 180, 26
local ROW_HEIGHT = 24
local ENTRY_DELAY = 3               -- seconds; party positions are not reliable right after loading

local frame, content, minButton
local rows = {}
local summonIndex, summonTexture    -- spellbook index and icon of the summon; nil if not known
local dismissed = false             -- closed by the player; stays closed until they leave the dungeon
local minimized = false
local lastCount = 0
local checkQueued = false           -- a delayed check after entering a zone is already scheduled
local checkDeferred = false         -- a check was skipped in combat and runs when combat ends
local testMode = false              -- TEMP DEBUG: fake row for solo testing
local roster = {}                   -- party member GUIDs at the last check; a new GUID means someone joined

-- Options page checkbox; on by default.
local function helperEnabled()
    return DhaubtoolsDB == nil or DhaubtoolsDB.summonHelper ~= false
end

-- Read-only spellbook scan for the summon.
local function ScanSummon()
    summonIndex, summonTexture = nil, nil
    local bank = (Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player) or BOOKTYPE_SPELL
    for line = 1, C_SpellBook.GetNumSpellBookSkillLines() do
        local info = C_SpellBook.GetSpellBookSkillLineInfo(line)
        for i = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
            if C_SpellBook.GetSpellBookItemName(i, bank) == SUMMON_SPELL then
                summonIndex = i
                summonTexture = C_Spell.GetSpellTexture(SUMMON_SPELL)
                return
            end
        end
    end
end

-- A party of five (not a raid) inside a dungeon instance.
local function InPartyDungeon()
    local inInstance, kind = IsInInstance()
    return inInstance and kind == "party" and IsInGroup() and not IsInRaid()
end

local function HasPending(unit)
    return C_IncomingSummon and C_IncomingSummon.HasIncomingSummon
        and C_IncomingSummon.HasIncomingSummon(unit) or false
end

-- True if the unit is in the same dungeon as you. Visible means it is in the dungeon and near you.
-- Out of range but in the dungeon is detected by the instance id from UnitPosition, which
-- only matches when the unit is in your instance.
local function InMyDungeon(unit)
    if UnitIsVisible(unit) then return true end
    if not UnitPosition then return false end
    local _, _, _, mine = UnitPosition("player")
    local _, _, _, theirs = UnitPosition(unit)
    return mine ~= nil and theirs == mine
end

-- Connected, alive party members who are outside the dungeon with you.
local function MembersOutsideDungeon()
    local list = {}
    for i = 1, MAX_ROWS do
        local unit = "party" .. i
        if UnitExists(unit) and UnitIsConnected(unit) and not UnitIsDeadOrGhost(unit)
            and not InMyDungeon(unit) then
            list[#list + 1] = unit
        end
    end
    return list
end

local function SetRowPending(row)
    row.pending:SetShown(row.unit ~= nil and HasPending(row.unit))
end

local function Layout(count)
    lastCount = count
    content:SetShown(not minimized)
    content:SetHeight(count * ROW_HEIGHT)
    minButton:SetText(minimized and "+" or "-")
    frame:SetHeight(minimized and (HEADER + 4) or (HEADER + count * ROW_HEIGHT + 6))
end

local function SavePosition()
    local point, _, relPoint, x, y = frame:GetPoint()
    DhaubtoolsDB = DhaubtoolsDB or {}
    DhaubtoolsDB.summonPos = { point = point, relPoint = relPoint, x = x, y = y }
end

local function ShowRowTooltip(row)
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:SetText(row.unit and UnitName(row.unit) or "")
    if row.unit and HasPending(row.unit) then
        GameTooltip:AddLine("Summon pending", 0.4, 1, 0.4)
    end
    GameTooltip:AddLine("Click to cast " .. SUMMON_SPELL .. " on them", 0.7, 0.7, 0.7)
    GameTooltip:Show()
end

local function Build()
    -- Same frame style as the Sell or Cook mail window: a Blizzard frame if available, else a backdrop.
    local ok, f = pcall(CreateFrame, "Frame", "DhaubtoolsSummonHelper", UIParent, "BasicFrameTemplateWithInset")
    if not ok or not f then
        f = CreateFrame("Frame", "DhaubtoolsSummonHelper", UIParent, "BackdropTemplate")
        f:SetBackdrop({
            bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
            edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
            tile = true, tileSize = 32, edgeSize = 32, insets = { left = 8, right = 8, top = 8, bottom = 8 },
        })
    end
    frame = f
    frame:SetWidth(WIDTH)
    frame:SetFrameStrata("MEDIUM")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    local pos = DhaubtoolsDB and DhaubtoolsDB.summonPos
    if pos then
        frame:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
    else
        frame:SetPoint("CENTER", UIParent, "CENTER", -300, 0)
    end

    local title = frame.TitleText or (frame.TitleContainer and frame.TitleContainer.TitleText)
    if not title then
        title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        title:SetPoint("TOP", 0, -8)
    end
    title:SetText("Summon helper")

    -- Drag by the title bar. It stops short of the close button on the right.
    local header = CreateFrame("Frame", nil, frame)
    header:SetPoint("TOPLEFT", 0, 0)
    header:SetPoint("TOPRIGHT", -56, 0)
    header:SetHeight(HEADER)
    header:EnableMouse(true)
    header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart", function() frame:StartMoving() end)
    header:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
        SavePosition()
    end)

    -- Close hides the window until the player leaves the dungeon.
    if frame.CloseButton then
        frame.CloseButton:SetScript("OnClick", function()
            dismissed = true
            frame:Hide()
        end)
    end

    minButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    minButton:SetSize(22, 20)
    minButton:SetPoint("TOPRIGHT", -28, -4)
    minButton:SetScript("OnClick", function()
        minimized = not minimized
        Layout(lastCount)
    end)

    content = CreateFrame("Frame", nil, frame)
    content:SetPoint("TOPLEFT", 6, -HEADER)
    content:SetPoint("TOPRIGHT", -6, -HEADER)

    for i = 1, MAX_ROWS do
        local row = CreateFrame("Button", nil, content, "SecureActionButtonTemplate")
        row:SetSize(WIDTH - 12, ROW_HEIGHT - 2)
        row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_HEIGHT)
        row:RegisterForClicks("AnyUp")  -- one event per click; AnyDown too would cast twice
        row:SetAttribute("type", "macro")
        row:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")

        row.name = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        row.name:SetPoint("LEFT", 6, 0)

        row.pending = row:CreateTexture(nil, "OVERLAY")
        row.pending:SetSize(16, 16)
        row.pending:SetPoint("RIGHT", -4, 0)
        row.pending:SetTexCoord(0.07, 0.93, 0.07, 0.93)

        row:HookScript("OnClick", function(self) print("[DHT debug] click", self.unit, self:GetAttribute("macrotext")) end) -- TEMP DEBUG
        row:SetScript("OnEnter", ShowRowTooltip)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        row:Hide()
        rows[i] = row
    end
end

-- Stores the current party GUIDs and returns true if anyone is in the party who was not there last time.
local function RosterChanged()
    local now, joined = {}, false
    for i = 1, MAX_ROWS do
        local guid = UnitExists("party" .. i) and UnitGUID("party" .. i)
        if guid then
            now[guid] = true
            if not roster[guid] then joined = true end
        end
    end
    roster = now
    return joined
end

-- Builds the list and shows the window only when someone is listed.
local function Check()
    checkDeferred = false
    if not summonIndex or not helperEnabled() or (not testMode and not InPartyDungeon()) then
        dismissed = false
        RosterChanged()
        if frame then frame:Hide() end
        return
    end

    -- Secure attributes cannot change in combat. Run the check again when combat ends.
    -- The roster is not stored yet, so a join during combat still counts after combat ends.
    if InCombatLockdown() then
        checkDeferred = true
        return
    end

    -- A new party member reopens the window even if the player closed it.
    if RosterChanged() then dismissed = false end

    local list = testMode and { "player" } or MembersOutsideDungeon() -- TEMP DEBUG
    if #list == 0 or dismissed then
        if frame then frame:Hide() end
        return
    end

    if not frame then Build() end
    for i, row in ipairs(rows) do
        local unit = list[i]
        row.unit = unit
        row:SetShown(unit ~= nil)
        if unit then
            local _, class = UnitClass(unit)
            local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
            row:SetAttribute("macrotext", testMode and "/cast Summon Imp" or "/cast [@" .. unit .. "] " .. SUMMON_SPELL) -- TEMP DEBUG
            row.name:SetText(UnitName(unit))
            if color then row.name:SetTextColor(color.r, color.g, color.b) end
        end
        row.pending:SetTexture(summonTexture)
        SetRowPending(row)
    end
    Layout(#list)
    frame:Show()
end

-- Entering a zone queues one check after a short delay.
local function QueueCheck()
    if checkQueued then return end
    checkQueued = true
    C_Timer.After(ENTRY_DELAY, function()
        checkQueued = false
        ScanSummon()
        Check()
    end)
end

ns.refreshSummonHelper = Check
ns.summonTest = function() testMode = not testMode; dismissed = false; Check() end -- TEMP DEBUG

local driver = CreateFrame("Frame")
driver:RegisterEvent("PLAYER_ENTERING_WORLD")
driver:RegisterEvent("ZONE_CHANGED_NEW_AREA")
driver:RegisterEvent("SPELLS_CHANGED")
driver:RegisterEvent("INCOMING_SUMMON_CHANGED")
driver:RegisterEvent("GROUP_ROSTER_UPDATE")
driver:RegisterEvent("PLAYER_REGEN_ENABLED")
driver:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" or event == "GROUP_ROSTER_UPDATE" then
        QueueCheck()
    elseif event == "SPELLS_CHANGED" then
        ScanSummon()
    elseif event == "INCOMING_SUMMON_CHANGED" then
        -- Only the pending icons change here, so the window is not rebuilt.
        if frame and frame:IsShown() then
            for _, row in ipairs(rows) do SetRowPending(row) end
        end
    elseif event == "PLAYER_REGEN_ENABLED" and checkDeferred then
        Check()
    end
end)

-- TEMPORARY DEBUG (remove after testing): prints the player's cast events.
local dbg = CreateFrame("Frame")
for _, e in ipairs({ "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED" }) do
    dbg:RegisterUnitEvent(e, "player")
end
dbg:SetScript("OnEvent", function(_, event, _, _, spellID)
    print("[DHT debug]", event, spellID, C_Spell and C_Spell.GetSpellName(spellID))
end)
