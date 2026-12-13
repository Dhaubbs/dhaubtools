local ADDON, SOC = ...

-- Mail "Sell on AH" items to your bank alt, or "Convert" items (ore, cloth) to your crafter.
-- Batches of up to 12 attachments. Items can be ignored one by one (uncheck the row) or by category.

local MAX_ATTACH = ATTACHMENTS_MAX_SEND or 12
local ROW_H = 24

local CATEGORIES = {
    { 5, "Cloth" }, { 6, "Leather" }, { 7, "Ore/Bars" }, { 8, "Cooking" }, { 9, "Herbs" },
}

-- ------------------------------------------------------------------ small helpers
local function Money(c)
    c = math.floor((c or 0) + 0.5)
    local g, s, cc = math.floor(c / 10000), math.floor((c % 10000) / 100), c % 100
    if g > 0 then return ("%dg %ds %dc"):format(g, s, cc) end
    if s > 0 then return ("%ds %dc"):format(s, cc) end
    return ("%dc"):format(cc)
end

local function NumSlots(bag)
    local fn = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
    return fn and fn(bag) or 0
end

local function ItemInfo(bag, slot)
    if C_Container and C_Container.GetContainerItemInfo then
        return C_Container.GetContainerItemInfo(bag, slot)           -- table or nil
    elseif GetContainerItemInfo then
        local icon, count, locked, _, _, _, link, _, _, itemID, isBound = GetContainerItemInfo(bag, slot)
        if icon then
            return { iconFileID = icon, stackCount = count, isLocked = locked, hyperlink = link,
                     itemID = itemID, isBound = isBound }
        end
    end
end

local function PickupItem(bag, slot)
    local fn = (C_Container and C_Container.PickupContainerItem) or PickupContainerItem
    fn(bag, slot)
end

-- Trade Goods subclass (5 cloth, 6 leather ...) or nil.
local function Category(itemID)
    local classID, subclassID = select(6, SOC.ItemInstant(itemID))
    if classID == 7 then return subclassID end
end

-- ------------------------------------------------------------------ what's in the bags
-- One entry per itemID: { itemID, name, icon, count, slots = {{bag,slot},...}, unit }
local function Collect(mode)
    local db = SOC.db
    local byItem, list = {}, {}
    local lastBag = NUM_BAG_SLOTS or 4
    if Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag then
        lastBag = math.max(lastBag, Enum.BagIndex.ReagentBag)
    end
    for bag = 0, lastBag do
        for slot = 1, NumSlots(bag) do
            local info = ItemInfo(bag, slot)
            local itemID = info and info.itemID
            if itemID and not info.isBound and not info.isLocked and SOC.IsWatched(itemID) then
                local verdict, price = SOC.Evaluate(itemID)
                local cat = Category(itemID)
                local unit, prof
                if mode == "convert" then
                    if verdict == "convert" then
                        local conv, net = SOC.ConversionFor(itemID)
                        local to = conv and SOC.CrafterFor(conv.prof)
                        -- the crafter is this toon: the input is already where it needs to be
                        if to and to:lower() ~= SOC.SelfKey():lower() then unit, prof = net, conv.prof end
                    end
                elseif verdict == "ah" and price then
                    unit = price.p
                end
                if unit and not (cat and db.mailSkipCat[cat]) then
                    local e = byItem[itemID]
                    if not e then
                        e = { itemID = itemID, name = SOC.ItemName(itemID) or ("item " .. itemID),
                              icon = info.iconFileID, count = 0, slots = {}, unit = unit, prof = prof }
                        byItem[itemID] = e
                        list[#list + 1] = e
                    end
                    e.count = e.count + (info.stackCount or 1)
                    e.slots[#e.slots + 1] = { bag = bag, slot = slot }
                end
            end
        end
    end
    table.sort(list, function(a, b)
        local av, bv = a.unit * a.count, b.unit * b.count
        if av ~= bv then return av > bv end
        return a.name < b.name
    end)
    return list
end

-- ------------------------------------------------------------------ the window
local dlg, scrollChild, emptyFS, summaryFS, statusFS, sendBtn, recipientBox
local titleFS, recipientLbl, listLbl, tabAh, tabCraft
local mode = "ah"      -- "ah": sell on AH, mail to alt. "convert": craft, mail to crafter.
local rows, entries = {}, {}
local job   -- the mailing in progress, or nil
local Rebuild, SetMode

-- Only "Sell on AH" has a typed recipient. Convert mails go to each profession's crafter.
local function SaveRecipient()
    if recipientBox and SOC.db and mode == "ah" then
        SOC.db.mailRecipient = strtrim(recipientBox:GetText() or "")
    end
end

local function SetStatus(text)
    if statusFS then statusFS:SetText(text or "") end
end

local function UpdateSummary()
    local n, total = 0, 0
    for _, e in ipairs(entries) do
        if not SOC.db.mailIgnore[e.itemID] then
            n = n + 1
            total = total + e.unit * e.count
        end
    end
    summaryFS:SetText(n == 0 and "Nothing selected" or ("%d item type%s, about %s"):format(n, n == 1 and "" or "s", Money(total)))
    if n == 0 or job then sendBtn:Disable() else sendBtn:Enable() end
    sendBtn:SetText(job and "Sending..." or (mode == "convert" and "Send to crafter" or "Send to alt"))
end

local function GetRow(i)
    local row = rows[i]
    if row then return row end
    row = CreateFrame("Frame", nil, scrollChild)
    row:SetSize(300, ROW_H)
    row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)

    row.cb = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
    row.cb:SetSize(24, 24)
    row.cb:SetPoint("LEFT", 0, 0)
    row.cb:SetScript("OnClick", function(self)
        local e = self:GetParent().entry
        if not e then return end
        SOC.db.mailIgnore[e.itemID] = (not self:GetChecked()) and true or nil   -- unchecked = ignored, remembered
        UpdateSummary()
    end)

    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(18, 18)
    row.icon:SetPoint("LEFT", row.cb, "RIGHT", 0, 0)

    row.text = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    row.text:SetPoint("LEFT", row.icon, "RIGHT", 4, 0)
    row.text:SetWidth(150)
    row.text:SetJustifyH("LEFT")

    row.price = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    row.price:SetPoint("RIGHT", row, "RIGHT", -2, 0)
    row.price:SetJustifyH("RIGHT")

    rows[i] = row
    return row
end

function Rebuild()
    if not dlg then return end
    entries = Collect(mode)
    for i, e in ipairs(entries) do
        local row = GetRow(i)
        row.entry = e
        row.cb:SetChecked(not SOC.db.mailIgnore[e.itemID])
        row.icon:SetTexture(e.icon)
        row.text:SetText(("%s x%d"):format(e.name, e.count))
        row.price:SetText(("%s ea / %s"):format(Money(e.unit), Money(e.unit * e.count)))
        row:Show()
    end
    for i = #entries + 1, #rows do rows[i]:Hide() end
    scrollChild:SetHeight(math.max(1, #entries * ROW_H))
    emptyFS:SetShown(#entries == 0)
    UpdateSummary()
end

-- Switch between selling on the AH (mail to the alt) and converting (mail to the crafter).
function SetMode(m)
    mode = m
    if not dlg then return end
    local convert = mode == "convert"
    if convert then
        tabCraft:LockHighlight(); tabAh:UnlockHighlight()
    else
        tabAh:LockHighlight(); tabCraft:UnlockHighlight()
    end
    titleFS:SetText(convert and "Sell or Cook: convert" or "Sell or Cook: sell on AH")
    recipientLbl:SetShown(not convert)
    recipientBox:SetShown(not convert)
    if not convert then recipientBox:SetText(SOC.db.mailRecipient or "") end
    listLbl:SetText(convert and "Items to convert (uncheck to keep):" or "Sell on AH items in your bags (uncheck to keep):")
    emptyFS:SetText(convert and "Nothing worth converting in your bags." or "Nothing flagged \"Sell on AH\" in your bags.")
    SetStatus("")
    Rebuild()
end

-- ------------------------------------------------------------------ sending
local function Finish(msg)
    job = nil
    SetStatus(msg)
    if msg then SOC.Print(msg) end
    if dlg and dlg:IsShown() then Rebuild() end
end

local RunBatch

local function DoSend(attached)
    if attached == 0 then
        job.idx = job.idx + 1
        return RunBatch()
    end
    job.waiting, job.attached = true, attached
    job.token = (job.token or 0) + 1
    local myToken = job.token
    local subject = ("%s: %d stack%s"):format(job.subject, attached, attached == 1 and "" or "s")
    local send = (C_Mail and C_Mail.SendMail) or SendMail
    send(job.recipient, subject, "")
    C_Timer.After(15, function()      -- no success event: give up instead of hanging
        if job and job.waiting and job.token == myToken then
            Finish("Mail timed out (no confirmation). Check your Send Mail tab and try again.")
        end
    end)
end

function RunBatch()
    if not job then return end
    local batch = job.batches[job.idx]
    if not batch then
        if job.stacks == 0 then
            return Finish("Couldn't attach any items. Open the Send Mail tab and try again.")
        end
        return Finish(("Mailed %d stack%s in %d mail%s to %s."):format(
            job.stacks, job.stacks == 1 and "" or "s", #job.batches, #job.batches == 1 and "" or "s",
            table.concat(job.recipients, ", ")))
    end
    job.recipient = batch.to
    SetStatus(("Sending mail %d of %d to %s..."):format(job.idx, #job.batches, batch.to))
    if ClearSendMail then pcall(ClearSendMail) end

    local k, attached = 1, 0
    local function attachNext()
        if not job then return end
        if k > #batch then return DoSend(attached) end
        local s = batch[k]
        k = k + 1
        ClearCursor()
        PickupItem(s.bag, s.slot)
        if CursorHasItem() then
            ClickSendMailItemButton(attached + 1)
            if CursorHasItem() then
                ClearCursor()                                  -- attachment refused: skip this stack
            elseif GetSendMailItem(attached + 1) then
                attached = attached + 1
            end
        end
        C_Timer.After(0.1, attachNext)
    end
    attachNext()
end

local function StartSend()
    if job then return end
    SaveRecipient()
    local alt = SOC.db.mailRecipient
    local self = (UnitName("player") or ""):lower()
    if mode == "ah" then
        if alt == "" then return SetStatus("Enter your alt's name first.") end
        if alt:lower() == self then return SetStatus("That's this character. Enter your alt's name.") end
    end
    if not (MailFrame and MailFrame:IsShown()) then return SetStatus("Open a mailbox first.") end

    -- Group the selected stacks by who receives them.
    local groups, order = {}, {}
    for _, e in ipairs(entries) do
        if not SOC.db.mailIgnore[e.itemID] then
            local to = alt
            if mode == "convert" then to = SOC.CrafterFor(e.prof) end
            if not to or to == "" then
                return SetStatus("No crafter set for " .. (e.prof or "that profession") .. ". Set one in the options.")
            end
            if to:lower() == SOC.SelfKey():lower() then
                return SetStatus("The " .. e.prof .. " crafter is this character. Refresh and try again.")
            end
            if not groups[to] then groups[to] = {}; order[#order + 1] = to end
            for _, s in ipairs(e.slots) do table.insert(groups[to], s) end
        end
    end
    if #order == 0 then return SetStatus("Nothing selected.") end

    -- Attaching needs the Send Mail tab.
    if MailFrameTab_OnClick then pcall(MailFrameTab_OnClick, nil, 2) end

    local batches = {}
    for _, to in ipairs(order) do
        local slots = groups[to]
        for i = 1, #slots, MAX_ATTACH do
            local b = { to = to }
            for j = i, math.min(i + MAX_ATTACH - 1, #slots) do b[#b + 1] = slots[j] end
            batches[#batches + 1] = b
        end
    end
    job = { batches = batches, recipients = order, idx = 1, stacks = 0,
            subject = mode == "convert" and "Sell or Cook (craft)" or "Sell or Cook" }
    UpdateSummary()
    RunBatch()
end

-- ------------------------------------------------------------------ build the window (first use)
local function BuildDialog()
    if dlg then return end
    local ok, f = pcall(CreateFrame, "Frame", "SellOrCookMailFrame", UIParent, "BasicFrameTemplateWithInset")
    if not ok or not f then
        f = CreateFrame("Frame", "SellOrCookMailFrame", UIParent, "BackdropTemplate")
        f:SetBackdrop({
            bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
            edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
            tile = true, tileSize = 32, edgeSize = 32, insets = { left = 8, right = 8, top = 8, bottom = 8 },
        })
    end
    dlg = f
    dlg:SetSize(380, 500)
    dlg:SetFrameStrata("DIALOG")
    dlg:SetMovable(true)
    dlg:EnableMouse(true)
    dlg:RegisterForDrag("LeftButton")
    dlg:SetScript("OnDragStart", dlg.StartMoving)
    dlg:SetScript("OnDragStop", dlg.StopMovingOrSizing)
    dlg:Hide()
    if MailFrame then dlg:SetPoint("TOPLEFT", MailFrame, "TOPRIGHT", 6, -64)
    else dlg:SetPoint("CENTER") end
    tinsert(UISpecialFrames, "SellOrCookMailFrame")      -- Esc closes it

    titleFS = dlg.TitleText or (dlg.TitleContainer and dlg.TitleContainer.TitleText)
    if not titleFS then
        titleFS = dlg:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        titleFS:SetPoint("TOP", 0, -8)
    end

    -- mode tabs
    tabAh = CreateFrame("Button", nil, dlg, "UIPanelButtonTemplate")
    tabAh:SetSize(120, 22)
    tabAh:SetPoint("TOPLEFT", 16, -34)
    tabAh:SetText("Sell on AH")
    tabAh:SetScript("OnClick", function() if not job then SaveRecipient(); SetMode("ah") end end)
    tabCraft = CreateFrame("Button", nil, dlg, "UIPanelButtonTemplate")
    tabCraft:SetSize(120, 22)
    tabCraft:SetPoint("LEFT", tabAh, "RIGHT", 6, 0)
    tabCraft:SetText("Convert")
    tabCraft:SetScript("OnClick", function() if not job then SaveRecipient(); SetMode("convert") end end)

    -- recipient
    recipientLbl = dlg:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    recipientLbl:SetPoint("TOPLEFT", 16, -64)
    recipientBox = CreateFrame("EditBox", nil, dlg, "InputBoxTemplate")
    recipientBox:SetSize(200, 20)
    recipientBox:SetPoint("LEFT", recipientLbl, "RIGHT", 12, 0)
    recipientBox:SetAutoFocus(false)
    recipientBox:SetMaxLetters(48)
    recipientBox:SetScript("OnEnterPressed", function(self) SaveRecipient(); self:ClearFocus() end)
    recipientBox:SetScript("OnEditFocusLost", SaveRecipient)
    recipientBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)

    -- category skips
    local catLbl = dlg:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    catLbl:SetPoint("TOPLEFT", 16, -92)
    catLbl:SetText("Never mail these categories:")
    for i, c in ipairs(CATEGORIES) do
        local sub, label = c[1], c[2]
        local cb = CreateFrame("CheckButton", nil, dlg, "UICheckButtonTemplate")
        cb:SetSize(22, 22)
        local col, rowN = (i - 1) % 3, math.floor((i - 1) / 3)
        cb:SetPoint("TOPLEFT", 12 + col * 115, -108 - rowN * 22)
        local t = cb:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        t:SetPoint("LEFT", cb, "RIGHT", 2, 0)
        t:SetText(label)
        cb:SetScript("OnClick", function(self)
            SOC.db.mailSkipCat[sub] = self:GetChecked() and true or nil
            Rebuild()
        end)
        cb.sub = sub
        dlg["cat" .. sub] = cb
    end

    -- list
    listLbl = dlg:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    listLbl:SetPoint("TOPLEFT", 16, -158)

    local scroll = CreateFrame("ScrollFrame", "SellOrCookMailScroll", dlg, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 12, -174)
    scroll:SetPoint("BOTTOMRIGHT", -32, 78)
    scrollChild = CreateFrame("Frame", nil, scroll)
    scrollChild:SetSize(300, 1)
    scroll:SetScrollChild(scrollChild)

    emptyFS = dlg:CreateFontString(nil, "ARTWORK", "GameFontDisable")
    emptyFS:SetPoint("TOP", scroll, "TOP", 0, -20)
    emptyFS:SetText("Nothing flagged \"Sell on AH\" in your bags.")

    -- footer
    summaryFS = dlg:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    summaryFS:SetPoint("BOTTOMLEFT", 16, 56)
    statusFS = dlg:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    statusFS:SetPoint("BOTTOMLEFT", 16, 40)
    statusFS:SetWidth(340)
    statusFS:SetJustifyH("LEFT")

    sendBtn = CreateFrame("Button", nil, dlg, "UIPanelButtonTemplate")
    sendBtn:SetSize(140, 24)
    sendBtn:SetPoint("BOTTOMLEFT", 16, 12)
    sendBtn:SetText("Send to alt")
    sendBtn:SetScript("OnClick", StartSend)

    local refresh = CreateFrame("Button", nil, dlg, "UIPanelButtonTemplate")
    refresh:SetSize(100, 24)
    refresh:SetPoint("LEFT", sendBtn, "RIGHT", 8, 0)
    refresh:SetText("Refresh")
    refresh:SetScript("OnClick", function() SetStatus(""); Rebuild() end)

    dlg:SetScript("OnShow", function()
        for _, c in ipairs(CATEGORIES) do
            local cb = dlg["cat" .. c[1]]
            if cb then cb:SetChecked(SOC.db.mailSkipCat[c[1]] and true or false) end
        end
        SetMode(mode)
    end)
    dlg:SetScript("OnHide", SaveRecipient)
end

function SOC.OpenMail()
    if not (MailFrame and MailFrame:IsShown()) then
        SOC.Print("Open a mailbox first, then use the \"Sell or Cook\" button (or /soc mail).")
        return
    end
    BuildDialog()
    if dlg:IsShown() then dlg:Hide() else dlg:Show() end
end

-- ------------------------------------------------------------------ mailbox button + events
local btn
local function EnsureButton()
    if btn or not MailFrame then return end
    btn = CreateFrame("Button", "SellOrCookMailButton", MailFrame, "UIPanelButtonTemplate")
    btn:SetSize(120, 24)
    btn:SetPoint("TOPLEFT", MailFrame, "TOPRIGHT", 6, -34)
    btn:SetText("Sell or Cook")
    btn:SetScript("OnClick", SOC.OpenMail)
    btn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Sell or Cook")
        GameTooltip:AddLine("Mail \"Sell on AH\" items to your alt, or items worth converting to your crafter.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local ev = CreateFrame("Frame")
for _, name in ipairs({ "MAIL_SHOW", "MAIL_CLOSED", "MAIL_SEND_SUCCESS", "MAIL_FAILED" }) do
    pcall(ev.RegisterEvent, ev, name)       -- unknown events error on some clients
end
ev:SetScript("OnEvent", function(_, event)
    if event == "MAIL_SHOW" then
        if SOC.db and SOC.db.mailButton ~= false then EnsureButton() end
        if btn then btn:Show() end
    elseif event == "MAIL_CLOSED" then
        if dlg then dlg:Hide() end
        if job then Finish("Mailbox closed; stopped sending.") end
    elseif event == "MAIL_SEND_SUCCESS" then
        if job and job.waiting then
            job.waiting = false
            job.stacks = job.stacks + (job.attached or 0)
            job.idx = job.idx + 1
            C_Timer.After(1, RunBatch)      -- let the mailbox settle between batches
        end
    elseif event == "MAIL_FAILED" then
        if job then Finish("Mail failed; stopped. (Wrong name, a different faction, or a full mailbox?)") end
    end
end)
