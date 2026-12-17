-- Shaman totem timers: one bar per totem element, shown only while that totem is up.
-- Each bar drains as the totem's remaining duration runs out.
-- Bars can be vertical (side by side) or horizontal (stacked).
-- Configure in Esc > Options > AddOns > Dhaubtools > Class QoL (or type /dht totems).
-- Unlocking the bars lets you drag them to move, or drag the corner grip to resize.

local _, ns = ...

local SPACING = 6
local VERTICAL_SIZE = { 58, 50 }
local HORIZONTAL_SIZE = { 160, 80 }
local DEFAULT_OFFSET_Y = -200
local MIN_WIDTH, MIN_HEIGHT = 34, 40
local MAX_WIDTH, MAX_HEIGHT = 400, 400
local GRIP_SIZE = 12
local WHITE_TEXTURE = "Interface\\Buttons\\WHITE8X8"

-- Index matches the totem slot used by GetTotemInfo(slot)
local SLOTS = {
    { color = { 1.00, 0.20, 0.15 } }, -- 1: Fire  (red)
    { color = { 0.25, 0.85, 0.25 } }, -- 2: Earth (green)
    { color = { 0.20, 0.50, 1.00 } }, -- 3: Water (blue)
    { color = { 0.85, 0.80, 1.00 } }, -- 4: Air   (white with a faint violet tint)
}

local classToken = select(2, UnitClass("player"))

if classToken == "SHAMAN" then
    local horizontal = false
    local unlocked = false

    local function defaultSize()
        local size = horizontal and HORIZONTAL_SIZE or VERTICAL_SIZE
        return size[1], size[2]
    end

    local container = CreateFrame("Frame", "DhaubtoolsTotemBars", UIParent)
    container:SetSize(defaultSize())
    container:SetPoint("CENTER", UIParent, "CENTER", 0, DEFAULT_OFFSET_Y)
    container:SetClampedToScreen(true)
    container:SetMovable(true)
    container:SetResizable(true)
    container:SetResizeBounds(MIN_WIDTH, MIN_HEIGHT, MAX_WIDTH, MAX_HEIGHT)

    local backdrop = container:CreateTexture(nil, "BACKGROUND")
    backdrop:SetAllPoints()
    backdrop:SetTexture(WHITE_TEXTURE)
    backdrop:SetVertexColor(0.2, 0.2, 0.2, 0.4)

    local grip = CreateFrame("Button", nil, container)
    grip:SetSize(GRIP_SIZE, GRIP_SIZE)
    grip:SetPoint("BOTTOMRIGHT")
    local gripTexture = grip:CreateTexture(nil, "OVERLAY")
    gripTexture:SetAllPoints()
    gripTexture:SetTexture(WHITE_TEXTURE)
    gripTexture:SetVertexColor(1, 1, 1, 0.8)

    for _, slot in ipairs(SLOTS) do
        local bar = CreateFrame("Frame", nil, container)

        local background = bar:CreateTexture(nil, "BACKGROUND")
        background:SetAllPoints()
        background:SetTexture(WHITE_TEXTURE)
        background:SetVertexColor(0, 0, 0, 0.6)

        -- StatusBar so the game can drain it from GetTotemDuration, which works in combat
        local fill = CreateFrame("StatusBar", nil, bar)
        fill:SetStatusBarTexture(WHITE_TEXTURE)
        fill:SetStatusBarColor(unpack(slot.color))
        fill:SetMinMaxValues(0, 1)
        fill:SetAllPoints(bar)

        slot.bar = bar
        slot.fill = fill
        bar:Hide()
    end

    -- Places the bars: side by side when vertical, stacked top to bottom when horizontal
    local function layoutBars()
        local width, height = container:GetSize()
        local count = #SLOTS

        for i, slot in ipairs(SLOTS) do
            slot.bar:ClearAllPoints()

            slot.fill:SetOrientation(horizontal and "HORIZONTAL" or "VERTICAL")
            if horizontal then
                local barHeight = (height - (count - 1) * SPACING) / count
                slot.bar:SetSize(width, barHeight)
                slot.bar:SetPoint("TOPLEFT", container, "TOPLEFT", 0, -(i - 1) * (barHeight + SPACING))
            else
                local barWidth = (width - (count - 1) * SPACING) / count
                slot.bar:SetSize(barWidth, height)
                slot.bar:SetPoint("LEFT", container, "LEFT", (i - 1) * (barWidth + SPACING), 0)
            end
        end
    end

    local function saveState()
        local point, _, relativePoint, x, y = container:GetPoint()
        local width, height = container:GetSize()
        DhaubtoolsDB.totems = {
            point = point,
            relativePoint = relativePoint,
            x = x,
            y = y,
            width = width,
            height = height,
            horizontal = horizontal,
        }
    end

    local function restoreState()
        local saved = DhaubtoolsDB.totems
        if not saved then
            return
        end

        horizontal = saved.horizontal == true
        container:ClearAllPoints()
        container:SetPoint(saved.point, UIParent, saved.relativePoint, saved.x, saved.y)
        container:SetSize(saved.width, saved.height)
        layoutBars()
    end

    -- Switching layout resets the size to that layout's default
    local function setHorizontal(value)
        horizontal = value
        container:SetSize(defaultSize())
        layoutBars()
        saveState()
    end

    local function setUnlocked(value)
        unlocked = value
        container:EnableMouse(value)
        backdrop:SetShown(value)
        grip:SetShown(value)
    end

    container:SetScript("OnSizeChanged", layoutBars)
    container:RegisterForDrag("LeftButton")
    container:SetScript("OnDragStart", function()
        container:StartMoving()
    end)
    container:SetScript("OnDragStop", function()
        container:StopMovingOrSizing()
        saveState()
    end)

    grip:SetScript("OnMouseDown", function()
        container:StartSizing("BOTTOMRIGHT")
    end)
    grip:SetScript("OnMouseUp", function()
        container:StopMovingOrSizing()
        saveState()
    end)

    layoutBars()
    setUnlocked(false)

    -- Options: the Class QoL page, shown only to shamans
    local panel = ns.CreateClassSection("SHAMAN")
    local syncing = false

    local heading = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    heading:SetPoint("TOPLEFT", 16, -16)
    heading:SetText("Totem Timers")

    local unlockCheck = CreateFrame("CheckButton", "DhaubtoolsUnlockCheck", panel, "UICheckButtonTemplate")
    unlockCheck:SetPoint("TOPLEFT", 12, -70)
    local unlockLabel = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    unlockLabel:SetPoint("LEFT", unlockCheck, "RIGHT", 4, 0)
    unlockLabel:SetText("Unlock bars (drag to move, drag the corner to resize)")
    unlockCheck:SetScript("OnClick", function(self)
        setUnlocked(self:GetChecked() and true or false)
    end)

    -- Returns a function that sets the slider from code without triggering apply
    local function createSlider(name, label, minValue, maxValue, y, apply)
        local text = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        text:SetPoint("TOPLEFT", 16, y)

        local slider = CreateFrame("Slider", name, panel, "OptionsSliderTemplate")
        slider:SetPoint("TOPLEFT", 16, y - 22)
        slider:SetWidth(260)
        slider:SetMinMaxValues(minValue, maxValue)
        slider:SetValueStep(1)
        slider:SetObeyStepOnDrag(true)

        local function showValue(value)
            text:SetText(label .. ": " .. value)
        end

        slider:SetScript("OnValueChanged", function(_, value)
            value = math.floor(value + 0.5)
            showValue(value)
            if not syncing then
                apply(value)
            end
        end)

        return function(value)
            syncing = true
            slider:SetValue(value)
            syncing = false
            showValue(value)
        end
    end

    local setWidth = createSlider("DhaubtoolsWidthSlider", "Width", MIN_WIDTH, MAX_WIDTH, -140, function(value)
        local _, height = container:GetSize()
        container:SetSize(value, height)
        saveState()
    end)

    local setHeight = createSlider("DhaubtoolsHeightSlider", "Height", MIN_HEIGHT, MAX_HEIGHT, -200, function(value)
        local width = container:GetSize()
        container:SetSize(width, value)
        saveState()
    end)

    local refreshOptions

    local horizontalCheck = CreateFrame("CheckButton", "DhaubtoolsHorizontalCheck", panel, "UICheckButtonTemplate")
    horizontalCheck:SetPoint("TOPLEFT", 12, -100)
    local horizontalLabel = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    horizontalLabel:SetPoint("LEFT", horizontalCheck, "RIGHT", 4, 0)
    horizontalLabel:SetText("Horizontal bars (switching resets the size to that layout's default)")
    horizontalCheck:SetScript("OnClick", function(self)
        setHorizontal(self:GetChecked() and true or false)
        refreshOptions()
    end)

    local resetButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    resetButton:SetSize(200, 24)
    resetButton:SetPoint("TOPLEFT", 16, -270)
    resetButton:SetText("Reset position and size")
    resetButton:SetScript("OnClick", function()
        container:ClearAllPoints()
        container:SetPoint("CENTER", UIParent, "CENTER", 0, DEFAULT_OFFSET_Y)
        container:SetSize(defaultSize())
        saveState()
        refreshOptions()
    end)

    -- Copy the current state into the widgets
    refreshOptions = function()
        syncing = true
        unlockCheck:SetChecked(unlocked)
        horizontalCheck:SetChecked(horizontal)
        syncing = false
        local width, height = container:GetSize()
        setWidth(math.floor(width + 0.5))
        setHeight(math.floor(height + 0.5))
    end
    panel:SetScript("OnShow", refreshOptions)

    local updater = CreateFrame("Frame")
    updater:SetScript("OnUpdate", function()
        local now = GetTime()

        for i, slot in ipairs(SLOTS) do
            -- The drain comes from the game's secret-safe duration, so it also works in combat
            -- GetTotemDuration returns nothing for an empty slot, so only drain when a duration exists.
            -- Interpolation 0 = Immediate, direction 1 = RemainingTime (plain numbers, the Enum lookup returned nil)
            local totemDuration = GetTotemDuration and GetTotemDuration(i)
            if totemDuration then
                slot.fill:SetTimerDuration(totemDuration, 0, 1)
            end

            -- In combat GetTotemInfo returns secret values that addon code can't test, so the
            -- bar shows only when the game reports a duration. Out of combat, it also needs a running totem.
            local haveTotem, _, startTime, duration = GetTotemInfo(i)
            local secret = issecretvalue and (issecretvalue(haveTotem) or issecretvalue(startTime) or issecretvalue(duration))
            local show = totemDuration ~= nil
            if not secret then
                -- An empty totem slot can report a duration of 0, so only a running totem counts
                show = haveTotem and duration and duration > 0 and (startTime or 0) + duration > now
            end

            slot.bar:SetShown(show and true or false)
        end
    end)

    local loader = CreateFrame("Frame")
    loader:RegisterEvent("ADDON_LOADED")
    loader:SetScript("OnEvent", function(_self, event, loadedName)
        if event == "ADDON_LOADED" and loadedName == "Dhaubtools" then
            DhaubtoolsDB = DhaubtoolsDB or {}
            restoreState()
        end
    end)
end
