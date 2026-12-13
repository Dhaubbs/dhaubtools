local ADDON, SOC = ...

local panel = CreateFrame("Frame", "SellOrCookOptionsPanel")
panel.name = "Sell or Cook"

-- Everything lives in a scroll child so the long page scrolls inside the frame.
local scroll = CreateFrame("ScrollFrame", "SellOrCookOptionsScroll", panel, "UIPanelScrollFrameTemplate")
scroll:SetPoint("TOPLEFT", 0, -4)
scroll:SetPoint("BOTTOMRIGHT", -28, 4)
local content = CreateFrame("Frame", nil, scroll)
content:SetSize(580, 1)
scroll:SetScrollChild(content)
scroll:EnableMouseWheel(true)
scroll:SetScript("OnMouseWheel", function(self, delta)
    local cur, max = self:GetVerticalScroll(), self:GetVerticalScrollRange()
    self:SetVerticalScroll(math.max(0, math.min(max, cur - delta * 30)))
end)

local y = -16
local refreshers = {}

local function Refresh()
    if not SOC.db then return end
    for _, fn in ipairs(refreshers) do fn() end
end

local function Header(text)
    local fs = content:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    fs:SetPoint("TOPLEFT", 16, y)
    fs:SetText(text)
    y = y - 30
    return fs
end

local function Note(text)
    local fs = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    fs:SetPoint("TOPLEFT", 16, y)
    fs:SetWidth(520)
    fs:SetJustifyH("LEFT")
    fs:SetText(text)
    y = y - (fs:GetStringHeight() + 10)
    return fs
end

local function Checkbox(label, key, onChange, getter, setter)
    getter = getter or function() return SOC.db[key] end
    setter = setter or function(v) SOC.db[key] = v end
    local cb = CreateFrame("CheckButton", nil, content, "UICheckButtonTemplate")
    cb:SetPoint("TOPLEFT", 12, y + 4)
    local text = cb:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    text:SetPoint("LEFT", cb, "RIGHT", 4, 1)
    text:SetText(label)
    cb:SetScript("OnClick", function(self)
        local v = self:GetChecked() and true or false
        setter(v)
        if onChange then onChange(v) end
    end)
    refreshers[#refreshers + 1] = function() cb:SetChecked(getter() and true or false) end
    y = y - 26
    return cb
end

-- opts: min, max, toDisplay(v), fromDisplay(n), allowBlank
local function NumberBox(label, key, opts)
    opts = opts or {}
    local toDisplay = opts.toDisplay or function(v) return v end
    local fromDisplay = opts.fromDisplay or function(n) return n end

    local fs = content:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    fs:SetPoint("TOPLEFT", 20, y - 2)
    fs:SetText(label)

    local eb = CreateFrame("EditBox", nil, content, "InputBoxTemplate")
    eb:SetSize(56, 20)
    eb:SetPoint("TOPLEFT", 330, y + 2)
    eb:SetAutoFocus(false)
    eb:SetMaxLetters(7)

    local function show()
        local v = SOC.db and SOC.db[key]
        eb:SetText(v == nil and "" or string.format("%g", toDisplay(v)))
    end
    local function apply()
        local txt = eb:GetText() or ""
        local n = tonumber(txt)
        if txt == "" and opts.allowBlank then
            SOC.db[key] = nil
        elseif n and (not opts.min or n >= opts.min) and (not opts.max or n <= opts.max) then
            SOC.db[key] = fromDisplay(n)
        end
        show()   -- re-display the stored value (reverts invalid input)
    end
    eb:SetScript("OnEnterPressed", function(self) apply(); self:ClearFocus() end)
    eb:SetScript("OnEditFocusLost", apply)
    eb:SetScript("OnEscapePressed", function(self) show(); self:ClearFocus() end)
    refreshers[#refreshers + 1] = show
    y = y - 26
    return eb
end

local function Button(label, width, x, onClick)
    local b = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
    b:SetSize(width, 24)
    b:SetPoint("TOPLEFT", x, y)
    b:SetText(label)
    b:SetScript("OnClick", onClick)
    return b
end

-- ------------------------------------------------------------------ layout
local statusFS = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
statusFS:SetPoint("TOPLEFT", 16, y)
statusFS:SetWidth(520)
statusFS:SetJustifyH("LEFT")
refreshers[#refreshers + 1] = function()
    local n, age = SOC.PriceStatus()
    if n == 0 then
        statusFS:SetText("Price data: none yet. Run the companion app, then /reload.")
    else
        local when = age and (age >= 120 and math.floor(age / 60) .. " h" or age .. " min") or "unknown age"
        statusFS:SetText(("Price data: %d items, snapshot %s old.  Recipes: %d built in."):format(n, when, #SOC.Recipes))
    end
end
y = y - 22

Checkbox("Enable Sell or Cook tooltips", "enabled")
Checkbox("Show minimap button", nil,
    function() if SOC.UpdateMinimapButton then SOC.UpdateMinimapButton() end end,
    function() return not SOC.db.minimap.hide end,
    function(v) SOC.db.minimap.hide = not v end)

Header("Tooltip contents")
Checkbox("Show AH price (per item / per stack)", "showPrice")
Checkbox("Show cooking recipes that use the item", "showCooking")
Checkbox("Only list recipes that can still give a skill-up", "skillUpOnly")
Checkbox("Show the Sell / Cook / Vendor verdict", "showVerdict")
Checkbox("Box around the Dhaubtools lines in item tooltips", "showBorder")
NumberBox("Max recipe lines in a tooltip", "maxLines", { min = 1, max = 30 })

Header("Verdict rules")
NumberBox("AH cut (%)", "ahCut", { min = 0, max = 50, toDisplay = function(v) return v * 100 end, fromDisplay = function(n) return n / 100 end })
NumberBox("Sell on AH only if it beats vendor by (x)", "ahMargin", { min = 1, max = 20 })
NumberBox("Postage per mail (copper)", "mailPostage", { min = 0, max = 10000 })
NumberBox("\"Save for later\" look-ahead (skill points)", "lookAhead", { min = 0, max = 300 })
NumberBox("Cooking skill override (blank = automatic)", "skillOverride", { min = 1, max = 300, allowBlank = true })

Header("Toons and professions")
local toonNote = Note("0 toons recorded.")
refreshers[#refreshers + 1] = function()
    local n = 0
    for _ in pairs(SOC.db.toons or {}) do n = n + 1 end
    toonNote:SetText(("%d toon%s recorded. Log each toon in once to record its professions."):format(n, n == 1 and "" or "s"))
end
Note("Crafter for each profession (click to cycle through the toons that have it). Convert mails your ore or cloth there.")
for _, prof in ipairs(SOC.ConvertProfessions()) do
    local b = Button("", 300, 20, function()
        SOC.CycleCrafter(prof)
        if SOC.OptionsRefresh then SOC.OptionsRefresh() end
    end)
    refreshers[#refreshers + 1] = function()
        local who = SOC.CrafterFor(prof)
        b:SetText(prof .. ":  " .. (who or "none (no convert)"))
        b:SetEnabled(#SOC.ToonsWith(prof) > 0 or who ~= nil)
    end
    y = y - 28
end
y = y - 6

Header("Data")
NumberBox("Flag price data older than (hours, 0 = never)", "staleHours", { min = 0, max = 720 })
Checkbox("Re-read my recipes whenever I open the Cooking window", "autoScan")
Button("Scan recipes now", 140, 16, function()
    local ok, a, b, m = SOC.Scan()
    if ok then SOC.Print(("Scanned %d learned recipes (%s API), %d matched the built-in list."):format(a, b, m))
    else SOC.Print("|cffff4444Scan failed:|r " .. tostring(a)) end
end)
Button("Reset to defaults", 140, 164, function()
    SOC.ResetDefaults()
    Refresh()
    if SOC.UpdateMinimapButton then SOC.UpdateMinimapButton() end
end)
y = y - 34
Note("Prices come from the Sell or Cook companion app, which writes PriceData.lua. After it runs, type /reload.")
content:SetHeight(-y + 16)

panel:SetScript("OnShow", Refresh)
SOC.OptionsRefresh = Refresh

-- ------------------------------------------------------------------ registration / opening
-- Subcategory under the Dhaubtools root (SOC is the shared addon namespace, so SOC.category belongs to Dhaubtools).
if Settings and Settings.RegisterCanvasLayoutSubcategory and SOC.category then
    SOC.optionsCategory = Settings.RegisterCanvasLayoutSubcategory(SOC.category, panel, panel.name)
elseif InterfaceOptions_AddCategory then
    InterfaceOptions_AddCategory(panel)
end

function SOC.OpenOptions()
    local ok, err = pcall(function()
        if Settings and Settings.OpenToCategory and SOC.optionsCategory then
            if SOC.optionsCategory.GetID then Settings.OpenToCategory(SOC.optionsCategory:GetID())
            else Settings.OpenToCategory(panel.name) end
        elseif InterfaceOptionsFrame_OpenToCategory then
            InterfaceOptionsFrame_OpenToCategory(panel)
            InterfaceOptionsFrame_OpenToCategory(panel)   -- first call can land on the wrong tab
        else
            error("no options API found on this client")
        end
    end)
    if not ok then SOC.Print("Couldn't open the options panel: " .. tostring(err)) end
end
