-- Warlock only: a movable pet button. Its icon is the active pet's portrait, or a custom
-- icon when no pet is out. Hovering flies the other summonable pets out to either side;
-- clicking one summons it. Drag the button to move it.
-- Summon spells are matched by name ("Summon Imp" etc.), so no spell IDs are needed.

local _, ns = ...

local PETS = { "Imp", "Voidwalker", "Succubus", "Felhunter", "Felguard" }
local NO_PET_ICON = "Interface\\AddOns\\Dhaubtools\\Media\\warlock-nopet.tga"
local MAIN_SIZE, PET_SIZE, GAP = 40, 32, 4
local HIDE_DELAY = 0.1

local bar
local slots = {}
local hovering = 0
local flyoutOpen = false
local enabled = false

-- Checkbox on the Class QoL page; on by default.
local function petButtonEnabled()
    return DhaubtoolsDB == nil or DhaubtoolsDB.petButton ~= false
end

-- Read-only spellbook scan. Returns a table of summon spell name -> spellbook index.
local SPELL_BANK = (Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player) or BOOKTYPE_SPELL

local function KnownSummons()
    local known = {}
    for line = 1, C_SpellBook.GetNumSpellBookSkillLines() do
        local info = C_SpellBook.GetSpellBookSkillLineInfo(line)
        for i = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
            local name = C_SpellBook.GetSpellBookItemName(i, SPELL_BANK)
            if name then known[name] = i end
        end
    end
    return known
end

local function SummonTexture(spellName, index)
    if C_Spell and C_Spell.GetSpellTexture then return C_Spell.GetSpellTexture(spellName) end
    if index then return C_SpellBook.GetSpellBookItemTexture(index, SPELL_BANK) end
end

-- Family name of the active pet (e.g. "Imp"), or nil when no pet is out.
local function ActiveFamily()
    if not UnitExists("pet") then return nil end
    return UnitCreatureFamily("pet")
end

local function Layout()
    local active = ActiveFamily()
    local left, right = 0, 0
    local n = 0
    for _, b in ipairs(slots) do
        local show = flyoutOpen and b.known and b.family ~= active
        b:SetShown(show)
        if show then
            -- Alternate sides so the flyout splits evenly, nearest to the button first.
            n = n + 1
            b:ClearAllPoints()
            if n % 2 == 1 then
                left = left + 1
                b:SetPoint("RIGHT", bar, "LEFT", -GAP - (left - 1) * (PET_SIZE + GAP), 0)
            else
                right = right + 1
                b:SetPoint("LEFT", bar, "RIGHT", GAP + (right - 1) * (PET_SIZE + GAP), 0)
            end
        end
    end
end

local function UpdateMainIcon()
    if UnitExists("pet") then
        SetPortraitTexture(bar.icon, "pet")
    else
        bar.icon:SetTexture(NO_PET_ICON)
    end
end

local function UpdateTooltip()
    if GameTooltip:GetOwner() ~= bar then return end
    GameTooltip:SetText("Warlock pets")
    local family = ActiveFamily()
    GameTooltip:AddLine(family and ("Active: " .. family) or "No pet out", 0.8, 0.8, 0.8)
    GameTooltip:AddLine("Hover for pets. Drag to move.", 0.5, 0.5, 0.5)
    GameTooltip:Show()
end

-- Hover tracking by counting enters and leaves. The button and its flyout count
-- as one area. Moving between them fires a leave before the next enter, so the
-- close is delayed and only happens once nothing is hovered.
local function HoverEnter()
    hovering = hovering + 1
    flyoutOpen = true
    Layout()
end

local function HoverLeave()
    hovering = hovering - 1
    C_Timer.After(HIDE_DELAY, function()
        if hovering <= 0 then
            hovering = 0
            flyoutOpen = false
            Layout()
        end
    end)
end

local function CreateSlot(family)
    local b = CreateFrame("Button", nil, bar, "SecureActionButtonTemplate")
    b:SetSize(PET_SIZE, PET_SIZE)
    b:RegisterForClicks("AnyUp")
    b.family = family
    b.spell = "Summon " .. family
    b.known = false
    b:SetAttribute("type", "macro")
    b:SetAttribute("macrotext", "/cast " .. b.spell)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    -- TEMP debug: remove after diagnosis.
    b:HookScript("OnClick", function(self, button, down)
        print("|cff33ff99DHT slot|r " .. b.spell .. " button=" .. tostring(button) .. " down=" .. tostring(down)
            .. " type=" .. tostring(self:GetAttribute("type")) .. " macro=" .. tostring(self:GetAttribute("macrotext"))
            .. " combat=" .. tostring(InCombatLockdown()) .. " protected=" .. tostring(self:IsProtected()))
    end)
    b:SetScript("OnEnter", function(self)
        HoverEnter()
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Summon " .. family)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function()
        GameTooltip:Hide()
        HoverLeave()
    end)
    b:Hide()
    return b
end

local function RefreshKnown()
    local known = KnownSummons()
    for _, b in ipairs(slots) do
        local index = known[b.spell]
        b.known = index ~= nil
        if b.known then b.icon:SetTexture(SummonTexture(b.spell, index) or NO_PET_ICON) end
    end
end

local function SavePosition()
    local point, _, relPoint, x, y = bar:GetPoint()
    DhaubtoolsDB = DhaubtoolsDB or {}
    DhaubtoolsDB.petButtonPos = { point = point, relPoint = relPoint, x = x, y = y }
end

local function Build()
    bar = CreateFrame("Button", "DhaubtoolsPetButton", UIParent)
    bar:SetSize(MAIN_SIZE, MAIN_SIZE)
    bar:SetFrameStrata("MEDIUM")
    bar:SetMovable(true)
    bar:SetClampedToScreen(true)
    bar:RegisterForDrag("LeftButton")

    local pos = DhaubtoolsDB and DhaubtoolsDB.petButtonPos
    if pos then
        bar:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
    else
        bar:SetPoint("CENTER", UIParent, "CENTER", -300, -200)
    end

    bar.icon = bar:CreateTexture(nil, "ARTWORK")
    bar.icon:SetAllPoints()
    bar.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    bar:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")

    bar:SetScript("OnDragStart", function(self)
        flyoutOpen = false
        Layout()
        self:StartMoving()
    end)
    bar:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        SavePosition()
    end)
    bar:SetScript("OnEnter", function()
        HoverEnter()
        GameTooltip:SetOwner(bar, "ANCHOR_RIGHT")
        UpdateTooltip()
    end)
    bar:SetScript("OnLeave", function()
        GameTooltip:Hide()
        HoverLeave()
    end)

    for _, family in ipairs(PETS) do
        slots[#slots + 1] = CreateSlot(family)
    end
end

-- Full refresh; cheap enough to run on any pet, spell or portrait event.
local function Refresh()
    if not bar then return end
    bar:SetShown(petButtonEnabled())
    UpdateMainIcon()
    Layout()
end

ns.refreshPetButton = function()
    if enabled then Refresh() end
end

local driver = CreateFrame("Frame")
driver:RegisterEvent("PLAYER_ENTERING_WORLD")
driver:RegisterEvent("SPELLS_CHANGED")
driver:RegisterEvent("UNIT_PET")
driver:RegisterEvent("UNIT_PORTRAIT_UPDATE")
driver:SetScript("OnEvent", function(_, event, unit)
    if event == "PLAYER_ENTERING_WORLD" and not enabled then
        local _, class = UnitClass("player")
        if class == "WARLOCK" then
            enabled = true
            Build()
            RefreshKnown()
            Refresh()
        end
        return
    end
    if not enabled then return end
    if event == "SPELLS_CHANGED" then
        RefreshKnown()
        Refresh()
    elseif event == "UNIT_PET" and unit == "player" or event == "UNIT_PORTRAIT_UPDATE" and unit == "pet" then
        Refresh()
    end
end)
