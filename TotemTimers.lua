-- Shaman totem timers: four vertical bars in a row, one per totem element.
-- Each bar drains as the totem's remaining duration runs out.
-- Configure in Esc > Options > AddOns > Dhaubtools (or type /dhaubtotems).
-- Unlocking the bars lets you drag them to move, or drag the corner grip to resize.

local SPACING = 6
local DEFAULT_WIDTH, DEFAULT_HEIGHT = 58, 50
local DEFAULT_OFFSET_Y = -200
local MIN_WIDTH, MIN_HEIGHT = 34, 20
local MAX_WIDTH, MAX_HEIGHT = 400, 400
local GRIP_SIZE = 12
local WHITE_TEXTURE = "Interface\\Buttons\\WHITE8X8"

-- Index matches the totem slot used by GetTotemInfo(slot)
local SLOTS = {
    { color = { 1.00, 0.20, 0.15 } }, -- 1: Fire  (red)
    { color = { 0.60, 0.40, 0.15 } }, -- 2: Earth (brown)
    { color = { 0.20, 0.50, 1.00 } }, -- 3: Water (blue)
    { color = { 0.85, 0.95, 1.00 } }, -- 4: Air   (pale cyan-white)
}

local _, classToken = UnitClass("player")

if classToken == "SHAMAN" then
    local barHeight = DEFAULT_HEIGHT
    local unlocked = false

    local container = CreateFrame("Frame", "DhaubtoolsTotemBars", UIParent)
    container:SetSize(DEFAULT_WIDTH, DEFAULT_HEIGHT)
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

        local fill = bar:CreateTexture(nil, "ARTWORK")
        fill:SetPoint("BOTTOMLEFT")
        fill:SetPoint("BOTTOMRIGHT")
        fill:SetTexture(WHITE_TEXTURE)
        fill:SetVertexColor(unpack(slot.color))

        slot.bar = bar
        slot.fill = fill
        bar:Hide()
    end

    -- Spread the bars evenly across the container's current size
    local function layoutBars()
        local width, height = container:GetSize()
        local barWidth = (width - (#SLOTS - 1) * SPACING) / #SLOTS
        barHeight = height

        for i, slot in ipairs(SLOTS) do
            slot.bar:SetSize(barWidth, height)
            slot.bar:SetPoint("LEFT", container, "LEFT", (i - 1) * (barWidth + SPACING), 0)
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
        }
    end

    local function restoreState()
        local saved = DhaubtoolsDB.totems
        if not saved then
            return
        end

        container:ClearAllPoints()
        container:SetPoint(saved.point, UIParent, saved.relativePoint, saved.x, saved.y)
        container:SetSize(saved.width, saved.height)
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

    -- Options page: Esc > Options > AddOns > Dhaubtools
    local panel = CreateFrame("Frame")
    local syncing = false

    local heading = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    heading:SetPoint("TOPLEFT", 16, -16)
    heading:SetText("Dhaubtools")

    local totemHeading = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    totemHeading:SetPoint("TOPLEFT", 16, -48)
    totemHeading:SetText("Totem timers")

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

    local setWidth = createSlider("DhaubtoolsWidthSlider", "Width", MIN_WIDTH, MAX_WIDTH, -110, function(value)
        local _, height = container:GetSize()
        container:SetSize(value, height)
        saveState()
    end)

    local setHeight = createSlider("DhaubtoolsHeightSlider", "Height", MIN_HEIGHT, MAX_HEIGHT, -170, function(value)
        local width = container:GetSize()
        container:SetSize(width, value)
        saveState()
    end)

    local refreshOptions

    local resetButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    resetButton:SetSize(200, 24)
    resetButton:SetPoint("TOPLEFT", 16, -240)
    resetButton:SetText("Reset position and size")
    resetButton:SetScript("OnClick", function()
        container:ClearAllPoints()
        container:SetPoint("CENTER", UIParent, "CENTER", 0, DEFAULT_OFFSET_Y)
        container:SetSize(DEFAULT_WIDTH, DEFAULT_HEIGHT)
        saveState()
        refreshOptions()
    end)

    -- Copy the current state into the widgets
    refreshOptions = function()
        syncing = true
        unlockCheck:SetChecked(unlocked)
        syncing = false
        local width, height = container:GetSize()
        setWidth(math.floor(width + 0.5))
        setHeight(math.floor(height + 0.5))
    end
    panel:SetScript("OnShow", refreshOptions)

    local category = Settings.RegisterCanvasLayoutCategory(panel, "Dhaubtools")
    Settings.RegisterAddOnCategory(category)

    local updater = CreateFrame("Frame")
    updater:SetScript("OnUpdate", function()
        local now = GetTime()

        for i, slot in ipairs(SLOTS) do
            local haveTotem, _, startTime, duration = GetTotemInfo(i)

            if haveTotem then
                local fraction = 1
                if duration and duration > 0 then
                    fraction = (startTime + duration - now) / duration
                end

                if fraction > 0 then
                    slot.fill:SetHeight(barHeight * math.min(fraction, 1))
                    slot.bar:Show()
                else
                    slot.bar:Hide()
                end
            else
                slot.bar:Hide()
            end
        end
    end)

    local loader = CreateFrame("Frame")
    loader:RegisterEvent("ADDON_LOADED")
    loader:SetScript("OnEvent", function(_, _, addonName)
        if addonName == "Dhaubtools" then
            DhaubtoolsDB = DhaubtoolsDB or {}
            restoreState()
        end
    end)

    SLASH_DHAUBTOTEMS1 = "/dhaubtotems"
    SlashCmdList["DHAUBTOTEMS"] = function()
        Settings.OpenToCategory(category:GetID())
    end
end
