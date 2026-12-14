-- Warlock only: a movable pet button. Its icon is the active pet's portrait, or a custom
-- icon when no pet is out. Hovering flies the other summonable pets out to either side;
-- clicking one summons it. Drag the button to move it.
-- Summon spells are matched by name ("Summon Imp" etc.), so no spell IDs are needed.

local _, ns = ...

local PETS = { "Imp", "Voidwalker", "Succubus", "Incubus", "Felhunter", "Felguard" }
local NO_PET_ICON = "Interface\\AddOns\\Dhaubtools\\Media\\warlock-nopet.tga"
local MAIN_SIZE, PET_SIZE, GAP = 40, 32, 4
local HIDE_DELAY = 0.1
local ANIM_TIME = 0.2
local GLOW_DOTS, GLOW_SPEED = 12, 0.2

local bar
local slots = {}
local hovering = 0
local flyoutOpen = false
local enabled = false
local glow
local hasSacrifice, hasPact = false, false
local animator = CreateFrame("Frame")
animator:Hide()

-- Checkbox on the Class QoL page; on by default.
local function petButtonEnabled()
    return DhaubtoolsDB == nil or DhaubtoolsDB.petButton ~= false
end

-- Read-only spellbook scan. Returns a table of spell name -> spellbook index (summons and talents).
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

-- Decides which slots should be out and where they rest. The animator moves them there.
local function Layout()
    local active = ActiveFamily()
    local left, right = 0, 0
    local n = 0
    for _, b in ipairs(slots) do
        b.wantShow = flyoutOpen and b.known and b.family ~= active or false
        if b.wantShow then
            -- Alternate sides so the flyout splits evenly, nearest to the button first.
            -- Offsets are slot centers relative to the button's center.
            n = n + 1
            if n % 2 == 1 then
                left = left + 1
                b.destX = -(MAIN_SIZE / 2 + GAP + PET_SIZE / 2 + (left - 1) * (PET_SIZE + GAP))
            else
                right = right + 1
                b.destX = MAIN_SIZE / 2 + GAP + PET_SIZE / 2 + (right - 1) * (PET_SIZE + GAP)
            end
        end
    end
    animator:Show()
end

-- Slides each slot between the button's center (closed) and its resting spot (open),
-- fading it in as it goes. Runs only while a slot is moving.
local function EaseOut(p)
    return 1 - (1 - p) * (1 - p) * (1 - p)
end

animator:SetScript("OnUpdate", function(_, elapsed)
    local moving = false
    for _, b in ipairs(slots) do
        local target = b.wantShow and 1 or 0
        if b.p ~= target then
            local step = elapsed / ANIM_TIME
            if b.p < target then
                b.p = math.min(target, b.p + step)
            else
                b.p = math.max(target, b.p - step)
            end
            local e = EaseOut(b.p)
            b:SetAlpha(e)
            b:ClearAllPoints()
            b:SetPoint("CENTER", bar, "CENTER", b.destX * e, 0)
            b:SetShown(b.p > 0)
            moving = moving or b.p ~= target
        end
    end
    if not moving then animator:Hide() end
end)

local function UpdateMainIcon()
    if UnitExists("pet") then
        SetPortraitTexture(bar.icon, "pet")
    else
        bar.icon:SetTexture(NO_PET_ICON)
    end
end

-- True when the player has a buff with this name.
local function PlayerHasBuff(name)
    if AuraUtil and AuraUtil.FindAuraByName then
        return AuraUtil.FindAuraByName(name, "player") ~= nil
    end
    for i = 1, 40 do
        local buff = UnitBuff("player", i)
        if not buff then return false end
        if buff == name then return true end
    end
    return false
end

-- Point on the button's border at fraction f (0-1), clockwise from the top-left corner.
local function PerimeterPoint(f)
    local s = f * 4 * MAIN_SIZE
    local side, d = math.floor(s / MAIN_SIZE), s % MAIN_SIZE
    if side == 0 then return d, 0 end
    if side == 1 then return MAIN_SIZE, d end
    if side == 2 then return MAIN_SIZE - d, MAIN_SIZE end
    return 0, MAIN_SIZE - d
end

-- Glow while no pet is out. Exception: Demonic Sacrifice without Demonic Pact only
-- matters while its buff is up, so no glow unless that buff is active.
local function ShouldGlow()
    if UnitExists("pet") then return false end
    if hasSacrifice and not hasPact and not PlayerHasBuff("Demonic Sacrifice") then return false end
    return true
end

local function UpdateGlow()
    if glow then glow:SetShown(ShouldGlow()) end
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

-- Hover is counted per slot. A slot that hides under the cursor (after a summon click) does not
-- always get OnLeave, so OnHide also releases its hover. Otherwise the flyout would stay open.
local function SlotEnter(b)
    if b.hovered then return end
    b.hovered = true
    HoverEnter()
end

local function SlotLeave(b)
    if not b.hovered then return end
    b.hovered = false
    HoverLeave()
end

local function CreateSlot(family)
    local b = CreateFrame("Button", nil, bar, "SecureActionButtonTemplate")
    b:SetSize(PET_SIZE, PET_SIZE)
    b:RegisterForClicks("AnyUp", "AnyDown")
    b.family = family
    b.spell = "Summon " .. family
    b.known = false
    b.p = 0
    b.destX = 0
    b.wantShow = false
    b.hovered = false
    b:SetAttribute("type", "macro")
    b:SetAttribute("macrotext", "/cast " .. b.spell)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    b:SetScript("OnEnter", function(self)
        SlotEnter(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Summon " .. family)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function(self)
        GameTooltip:Hide()
        SlotLeave(self)
    end)
    b:SetScript("OnHide", function(self)
        SlotLeave(self)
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
    hasSacrifice = known["Demonic Sacrifice"] ~= nil
    hasPact = known["Demonic Pact"] ~= nil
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

    -- Pixel glow: small dots travelling around the border. Shown only when UpdateGlow says so.
    glow = CreateFrame("Frame", nil, bar)
    glow:SetAllPoints(bar)
    glow:SetFrameLevel(bar:GetFrameLevel() + 5)
    glow.dots = {}
    for i = 1, GLOW_DOTS do
        glow.dots[i] = glow:CreateTexture(nil, "OVERLAY")
        glow.dots[i]:SetSize(2, 2)
        glow.dots[i]:SetColorTexture(1, 0.85, 0.2, 1)
    end
    glow.phase = 0
    glow:SetScript("OnUpdate", function(self, elapsed)
        self.phase = (self.phase + elapsed * GLOW_SPEED) % 1
        for i, dot in ipairs(self.dots) do
            local x, y = PerimeterPoint(((i - 1) / GLOW_DOTS + self.phase) % 1)
            dot:ClearAllPoints()
            dot:SetPoint("CENTER", self, "TOPLEFT", x, -y)
        end
    end)
    glow:Hide()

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
    UpdateGlow()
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
driver:RegisterEvent("UNIT_AURA")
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
    elseif event == "UNIT_AURA" and unit == "player" then
        UpdateGlow()
    end
end)
