-- Quest Item Removal: highlights leftover quest items in your bags and lets you destroy them.
-- A quest item is leftover when its quest was turned in or is no longer in your log.
-- Quest items the client can't tie to a quest are listed in the window as "your call"
-- (never highlighted). Destroying always asks for confirmation first, and the slot is
-- re-checked before anything is deleted.
-- Configure in Esc > Options > AddOns > Dhaubtools > Quest Item Removal.

local addonName, ns = ...

local HIGHLIGHT_COLOR = { 1.00, 0.15, 0.15, 0.35 }
local BAG_COUNT = 5 -- bag 0 (backpack) through 4, plus 5 (reagent bag where it exists)
local MAX_ROWS = 14
local ROW_HEIGHT = 26
local POPUP_NAME = "DHAUBTOOLS_DESTROY_ITEM"
local YOUR_CALL_REASON = "no quest linked, your call"

local highlightEnabled = true
local leftover = {}   -- entries from the last scan
local leftoverAt = {} -- "bag:slot" -> true, used for highlighting
local cleanupFrame
local updateList      -- assigned below; refresh() calls it when the window is open

local function slotKey(bag, slot)
    return bag .. ":" .. slot
end

-- True when the quest is in your quest log in any state (active, ready to turn in, failed).
-- If the API is missing we assume it is, so nothing gets flagged by mistake.
local function isInQuestLog(questID)
    if C_QuestLog.GetLogIndexForQuestID then
        return C_QuestLog.GetLogIndexForQuestID(questID) ~= nil
    end
    if C_QuestLog.IsOnQuest then
        return C_QuestLog.IsOnQuest(questID)
    end
    return true
end

-- Returns a reason and the quest ID when the slot holds a leftover quest item, otherwise nil.
-- An item is only flagged when it names a quest that is no longer in your log.
local function getLeftoverReason(bag, slot)
    local questInfo = C_Container.GetContainerItemQuestInfo(bag, slot)
    if not questInfo or not questInfo.isQuestItem or questInfo.isActive then
        return nil
    end
    local questID = questInfo.questID
    if not questID or questID <= 0 then
        return nil -- no quest named, so we cannot tell whether it is still needed
    end
    if isInQuestLog(questID) then
        return nil
    end
    if C_QuestLog.IsQuestFlaggedCompleted(questID) then
        return "quest turned in", questID
    end
    return "no active quest", questID
end

-- A quest item the client gives no quest ID for, and that isn't active. The addon can't tell
-- whether a quest still needs it, so only the player decides.
local function isYourCallItem(bag, slot)
    local questInfo = C_Container.GetContainerItemQuestInfo(bag, slot)
    return questInfo ~= nil and questInfo.isQuestItem == true and not questInfo.isActive
        and (not questInfo.questID or questInfo.questID <= 0)
end

local function scanBags()
    leftover = {}
    leftoverAt = {}
    for bag = 0, BAG_COUNT do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local reason = getLeftoverReason(bag, slot)
            local yourCall = not reason and isYourCallItem(bag, slot)
            local info = (reason or yourCall) and C_Container.GetContainerItemInfo(bag, slot)
            if info then
                leftover[#leftover + 1] = {
                    bag = bag,
                    slot = slot,
                    itemID = info.itemID,
                    link = info.hyperlink,
                    count = info.stackCount or 1,
                    reason = reason or YOUR_CALL_REASON,
                    yourCall = yourCall,
                }
                if reason then
                    leftoverAt[slotKey(bag, slot)] = true
                end
            end
        end
    end
end

-- Calls callback for every item button in the bag windows (combined or separate)
local function eachItemButton(callback)
    local containers = {}
    if ContainerFrameCombinedBags then
        containers[#containers + 1] = ContainerFrameCombinedBags
    end
    for index = 1, NUM_CONTAINER_FRAMES or 13 do
        local containerFrame = _G["ContainerFrame" .. index]
        if containerFrame then
            containers[#containers + 1] = containerFrame
        end
    end
    for _, containerFrame in ipairs(containers) do
        for _, child in ipairs({ containerFrame:GetChildren() }) do
            if child.GetBagID and child.GetID then
                callback(child)
            end
        end
    end
end

local function getHighlightTexture(button)
    if not button.dhaubtoolsHighlight then
        local texture = button:CreateTexture(nil, "OVERLAY")
        texture:SetAllPoints()
        texture:SetColorTexture(unpack(HIGHLIGHT_COLOR))
        button.dhaubtoolsHighlight = texture
    end
    return button.dhaubtoolsHighlight
end

local function updateHighlights()
    eachItemButton(function(button)
        local bag, slot = button:GetBagID(), button:GetID()
        if bag and slot then
            local show = highlightEnabled and leftoverAt[slotKey(bag, slot)] == true
            if show or button.dhaubtoolsHighlight then
                getHighlightTexture(button):SetShown(show)
            end
        end
    end)
end

local function refresh()
    scanBags()
    updateHighlights()
    if cleanupFrame and cleanupFrame:IsShown() then
        updateList()
    end
end

local function destroyEntry(entry)
    -- Bags may have changed since the list was built, so check the slot again
    local info = C_Container.GetContainerItemInfo(entry.bag, entry.slot)
    local stillLeftover = getLeftoverReason(entry.bag, entry.slot) ~= nil or isYourCallItem(entry.bag, entry.slot)
    if info and info.itemID == entry.itemID and stillLeftover then
        ClearCursor()
        C_Container.PickupContainerItem(entry.bag, entry.slot)
        DeleteCursorItem()
        ClearCursor()
    else
        print("|cff33ff99Dhaubtools|r that slot changed, so nothing was destroyed.")
    end
    refresh()
end

StaticPopupDialogs[POPUP_NAME] = {
    text = "Destroy %s? This cannot be undone.",
    button1 = "Destroy",
    button2 = "Cancel",
    OnAccept = function(_popup, entry)
        destroyEntry(entry)
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

local function requestDestroy(entry)
    local name = entry.link or ("item " .. entry.itemID)
    if entry.count > 1 then
        name = entry.count .. " x " .. name
    end
    StaticPopup_Show(POPUP_NAME, name, nil, entry)
end

local function createCleanupFrame()
    local frame = CreateFrame("Frame", "DhaubtoolsCleanupFrame", UIParent, "BasicFrameTemplateWithInset")
    frame:SetSize(380, 470)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame:Hide()
    table.insert(UISpecialFrames, "DhaubtoolsCleanupFrame") -- Esc closes it
    frame.TitleText:SetText("Dhaubtools: Quest Item Removal")

    frame.summary = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    frame.summary:SetPoint("TOPLEFT", 16, -34)
    frame.summary:SetWidth(348)
    frame.summary:SetJustifyH("LEFT")

    frame.rows = {}
    for index = 1, MAX_ROWS do
        local row = CreateFrame("Frame", nil, frame)
        row:SetSize(348, ROW_HEIGHT)
        row:SetPoint("TOPLEFT", 16, -60 - (index - 1) * ROW_HEIGHT)

        row.text = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        row.text:SetPoint("LEFT", 0, 0)
        row.text:SetWidth(256)
        row.text:SetJustifyH("LEFT")
        row.text:SetWordWrap(false)

        row.button = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
        row.button:SetSize(80, 22)
        row.button:SetPoint("RIGHT", 0, 0)
        row.button:SetText("Destroy")
        row.button:SetScript("OnClick", function(self)
            local entry = self:GetParent().entry
            if entry then
                requestDestroy(entry)
            end
        end)

        frame.rows[index] = row
    end

    frame.more = frame:CreateFontString(nil, "ARTWORK", "GameFontDisable")
    frame.more:SetPoint("TOPLEFT", 16, -60 - MAX_ROWS * ROW_HEIGHT - 4)

    return frame
end

updateList = function()
    local frame = cleanupFrame
    if #leftover == 0 then
        frame.summary:SetText("No leftover quest items in your bags.")
    else
        frame.summary:SetText(#leftover .. " quest item(s). Destroying asks for confirmation first.")
    end

    for index, row in ipairs(frame.rows) do
        local entry = leftover[index]
        row.entry = entry
        if entry then
            local prefix = entry.count > 1 and (entry.count .. " x ") or ""
            row.text:SetText(prefix .. (entry.link or ("item " .. entry.itemID)) .. "  |cff999999" .. entry.reason .. "|r")
            row:Show()
        else
            row:Hide()
        end
    end

    local hidden = #leftover - MAX_ROWS
    if hidden > 0 then
        frame.more:SetText("...and " .. hidden .. " more. Destroy some to see the rest.")
    else
        frame.more:SetText("")
    end
end

local function openCleanupWindow()
    cleanupFrame = cleanupFrame or createCleanupFrame()
    scanBags()
    updateList()
    cleanupFrame:Show()
end

-- Tooltip note on flagged bag items: names the quest that makes the item leftover.
local function questTitle(questID)
    return C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(questID) or ("quest " .. questID)
end

hooksecurefunc(GameTooltip, "SetBagItem", function(tooltip, bag, slot)
    if bag < 0 or bag > BAG_COUNT then return end
    local reason, questID = getLeftoverReason(bag, slot)
    if not reason then return end
    local detail = reason == "quest turned in" and "was turned in" or "is not in your log"
    tooltip:AddLine(("Leftover: quest \"%s\" %s."):format(questTitle(questID), detail), 1, 0.5, 0.25, true)
    tooltip:Show()
end)

-- Number of leftover items in the bags, used by the login summary.
ns.CountLeftoverItems = function()
    refresh()
    local count = 0
    for _, entry in ipairs(leftover) do
        if not entry.yourCall then
            count = count + 1
        end
    end
    return count
end

-- Events that can change which bag slots hold leftover quest items
local events = CreateFrame("Frame")
for _, eventName in ipairs({
    "PLAYER_ENTERING_WORLD",
    "BAG_UPDATE_DELAYED",
    "QUEST_LOG_UPDATE",
    "QUEST_REMOVED",
    "QUEST_TURNED_IN",
}) do
    events:RegisterEvent(eventName)
end
events:SetScript("OnEvent", refresh)

-- Draws a gold quest exclamation mark with a red X through it, from vector textures.
-- circular (Ellesmere): a dark round backdrop, with the mark clipped to the same circle.
local function addQuestCleanupIcon(button, circular)
    local mask
    if circular then
        mask = button:CreateMaskTexture()
        mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(button)
        local backdrop = button:CreateTexture(nil, "BACKGROUND")
        backdrop:SetColorTexture(0.05, 0.05, 0.05, 0.9)
        backdrop:SetAllPoints(button)
        backdrop:AddMaskTexture(mask)
    end

    local function bar(width, height, r, g, b, x, y, rotation)
        local texture = button:CreateTexture(nil, "OVERLAY")
        texture:SetColorTexture(r, g, b)
        texture:SetSize(width, height)
        texture:SetPoint("CENTER", button, "CENTER", x, y)
        if rotation then
            texture:SetRotation(math.rad(rotation))
        end
        if mask then
            texture:AddMaskTexture(mask)
        end
    end
    bar(3, 10, 1, 0.82, 0, 0, 2)                  -- exclamation stem
    bar(3, 3, 1, 0.82, 0, 0, -7)                  -- exclamation dot
    bar(2.5, 20, 0.9, 0.15, 0.15, 0, 0, 45)       -- X
    bar(2.5, 20, 0.9, 0.15, 0.15, 0, 0, -45)
end

-- Adds a Cleanup button to the bag window's header row.
-- Bag frames may be created after login, so this also runs whenever the bags open.
-- Ellesmere's bag window, the combined bag frame, and the separate backpack frame.
-- Each one that exists gets a button, so it shows whichever layout the bags are using.
local bagWindowNames = { "EUI_MainBagFrame", "ContainerFrameCombinedBags", "ContainerFrame1" }

-- Puts the button left of Ellesmere's junk, show bags and sort icons, which sit 99 px left of the search box.
-- Returns false until Ellesmere's search box exists.
local function anchorToSearchBox(window, button)
    local searchBox = _G.EUI_BagSearchBox
    if window ~= _G.EUI_MainBagFrame or not searchBox then
        return false
    end
    button:ClearAllPoints()
    button:SetPoint("RIGHT", searchBox, "LEFT", -99, 0)
    return true
end

local function addBagButton()
    for _, name in ipairs(bagWindowNames) do
        local window = _G[name]
        if window and not window.dhaubtoolsButton then
            -- Ellesmere keeps its header row in window.Header. Blizzard frames have no Header, so use the window itself.
            local host = window.Header or window
            -- Child of the header so it moves with the bag frame. DIALOG strata keeps it above the frame's artwork.
            -- Ellesmere's header icons are 24px and round; the default bag window keeps the standard 28px button.
            local isEllesmere = window == _G.EUI_MainBagFrame
            local button
            if isEllesmere then
                button = CreateFrame("Button", nil, host)
                button:SetSize(24, 24)
            else
                button = CreateFrame("Button", nil, host, "UIPanelButtonTemplate")
                button:SetSize(28, 28)
            end
            button:SetFrameStrata("DIALOG")
            -- Sit in the same header row, left of Ellesmere's icons when its search box exists.
            local close = window.CloseButton or host.CloseButton
            if not anchorToSearchBox(window, button) then
                -- The visibility sync below moves the button once Ellesmere's search box exists.
                button.awaitingSearchBox = window == _G.EUI_MainBagFrame
                if close then
                    button:SetPoint("RIGHT", close, "LEFT", -4, 0)
                else
                    button:SetPoint("TOPRIGHT", host, "TOPRIGHT", -34, -5)
                end
            end
            addQuestCleanupIcon(button, isEllesmere)
            button:SetScript("OnClick", openCleanupWindow)
            button:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_LEFT")
                GameTooltip:SetText("Quest Item Removal")
                GameTooltip:AddLine("Attempts to delete old quest and RP items.", 1, 1, 1, true)
                GameTooltip:Show()
            end)
            button:SetScript("OnLeave", function() GameTooltip:Hide() end)
            window.dhaubtoolsButton = button
        end
    end
end

-- Keeps each Cleanup button shown exactly when its bag window is shown.
-- Show/hide hooks missed some bag-open paths (e.g. with Ellesmere UI), so check every frame.
local visibilitySync = CreateFrame("Frame")
visibilitySync:SetScript("OnUpdate", function()
    for _, name in ipairs(bagWindowNames) do
        local window = _G[name]
        local button = window and window.dhaubtoolsButton
        if button and button.awaitingSearchBox and anchorToSearchBox(window, button) then
            button.awaitingSearchBox = nil
        end
        if button and button:IsShown() ~= window:IsShown() then
            button:SetShown(window:IsShown())
        end
    end
end)

local buttonLoader = CreateFrame("Frame")
buttonLoader:RegisterEvent("PLAYER_LOGIN")
buttonLoader:RegisterEvent("PLAYER_ENTERING_WORLD")
buttonLoader:SetScript("OnEvent", addBagButton)

-- Bag frames are created the first time they open, and client versions use different
-- function names for that. Hook whichever of these exist and skip the rest.
for _, functionName in ipairs({
    "OpenAllBags", "ToggleAllBags", "OpenBackpack", "ToggleBackpack", "OpenBag", "ToggleBag",
    "ContainerFrame_GenerateFrame",
}) do
    if type(_G[functionName]) == "function" then
        hooksecurefunc(functionName, addBagButton)
    end
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(self, event, loadedName)
    if event == "ADDON_LOADED" and loadedName == addonName then
        DhaubtoolsDB = DhaubtoolsDB or {}
        DhaubtoolsDB.bags = DhaubtoolsDB.bags or {}
        highlightEnabled = DhaubtoolsDB.bags.highlight ~= false
        self:UnregisterEvent("ADDON_LOADED")
    end
end)

-- Options page: Esc > Options > AddOns > Dhaubtools > Quest Item Removal
local panel = CreateFrame("Frame")

local heading = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
heading:SetPoint("TOPLEFT", 16, -16)
heading:SetText("Quest Item Removal")

local description = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
description:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -12)
description:SetWidth(520)
description:SetJustifyH("LEFT")
description:SetText("Leftover quest items are quest items that no active quest needs: "
    .. "quests already turned in, or quests you no longer have. "
    .. "Items for quests in your log are never flagged. "
    .. "Quest items the client can't tie to a quest are listed as \"your call\" in the window only. "
    .. "Destroying always asks for confirmation first.")

local highlightCheck = CreateFrame("CheckButton", "DhaubtoolsHighlightCheck", panel, "UICheckButtonTemplate")
highlightCheck:SetPoint("TOPLEFT", 12, -90)
local highlightLabel = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
highlightLabel:SetPoint("LEFT", highlightCheck, "RIGHT", 4, 0)
highlightLabel:SetText("Highlight leftover quest items in bags")
highlightCheck:SetScript("OnClick", function(self)
    highlightEnabled = self:GetChecked() and true or false
    DhaubtoolsDB.bags.highlight = highlightEnabled
    refresh()
end)

local openButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
openButton:SetPoint("TOPLEFT", 16, -130)
openButton:SetSize(200, 22)
openButton:SetText("Open Quest Item Removal")
openButton:SetScript("OnClick", openCleanupWindow)

panel:SetScript("OnShow", function()
    highlightCheck:SetChecked(highlightEnabled)
end)

Settings.RegisterCanvasLayoutSubcategory(ns.category, panel, "Quest Item Removal")
