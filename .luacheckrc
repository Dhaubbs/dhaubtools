-- luacheck configuration for a World of Warcraft addon (Lua 5.1 runtime)
std = "lua51"
max_line_length = false
codes = true

-- Ignore unused-argument warnings for names starting with an underscore
ignore = { "211/_.*", "212/_.*", "213/_.*" }

-- Globals the WoW client provides
read_globals = {
    -- Frames and UI
    "CreateFrame", "UIParent", "GameTooltip", "StaticPopup_Show", "StaticPopup_FindVisible", "hooksecurefunc",
    "UIErrorsFrame", "DEFAULT_CHAT_FRAME", "ChatFrame1",
    -- Events and timers
    "C_Timer", "GetTime", "time", "date",
    -- Print and formatting helpers
    "print", "format", "strsplit", "strtrim", "strjoin", "tinsert", "tremove", "wipe",
    "table", "string", "math", "bit",
    -- Unit and player info
    "UnitName", "UnitClass", "UnitLevel", "UnitExists", "UnitGUID", "UnitHealth",
    "UnitHealthMax", "UnitAffectingCombat", "InCombatLockdown", "IsInGroup", "IsInRaid",
    "GetRealmName", "GetLocale", "GetTotemInfo", "Settings",
    "C_Container", "C_QuestLog", "C_Item", "C_Map", "C_Spell", "WorldMapFrame", "IsPlayerSpell", "IsSpellKnown", "GetItemCount", "ContainerFrameCombinedBags", "NUM_CONTAINER_FRAMES",
    "ClearCursor", "DeleteCursorItem", "UISpecialFrames",
    "GetNumSpellTabs", "GetSpellTabInfo", "GetSpellBookItemName", "GetSpellTexture", "BOOKTYPE_SPELL",
    "UnitCreatureFamily", "SetPortraitTexture",
    "IsInInstance", "UnitIsVisible", "UnitIsConnected", "UnitIsDeadOrGhost", "UnitPosition", "RAID_CLASS_COLORS", "C_IncomingSummon",
    "PetFrame", "PowerBarColor", "UnitPower", "UnitPowerMax", "UnitPowerType", "C_AddOns",
}

-- Globals this addon may write to. Add SavedVariables and slash-command
-- globals here as they are introduced, e.g.:
-- globals = { "TotemAddonDB", "SLASH_TOTEM1" }
globals = { "DhaubtoolsDB", "SLASH_DHAUBTOOLS1", "SlashCmdList", "StaticPopupDialogs",
    "SellOrCookDB", "SOCPriceData", "SOC" }

exclude_files = { ".luarocks/", "libs/" }
