-- luacheck: WoW runs Lua 5.1 and hands addons its API as globals, so every one the addon reads is
-- listed below; a name that isn't (a typo, an API that doesn't exist) is reported. Add a global
-- here when the code starts using a new one.
std = "lua51"
max_line_length = false

-- Globals the addon writes: its saved data, its dialogs, its slash command, the one Blizzard function it wraps, and
-- the crafting page (its collapsed categories; its many sub-frames are read, not listed).
globals = {
    "RecettesMieuxFaitesDB", "StaticPopupDialogs", "SLASH_RECETTESMIEUXFAITESFORME1", "SlashCmdList",
    Professions = { fields = { "GenerateCraftingDataProvider" } },
    ProfessionsFrame = { other_fields = true, read_only = false },
}

-- The game's API and UI, read only.
read_globals = {
    "CANCEL", "C_AddOns", "C_TradeSkillUI", "CopyTable", "CreateAtlasMarkup", "CreateFrame", "Enum", "GetCVar",
    "GREEN_FONT_COLOR", "GameTooltip", "GetShapeshiftForm", "InCombatLockdown", "IsAddOnLoaded",
    "IsModifiedClick", "Menu", "MenuResponse", "MenuUtil", "PlaySound", "Professions",
    "SOUNDKIT", "ScrollUtil", "StaticPopup_Show",
    "StaticPopup_StandardEditBoxOnEscapePressed", "StaticPopup_StandardNonEmptyTextHandler",
    "TreeDataProviderConstants", "UIParent", "UnitClass", "hooksecurefunc", "strcmputf8i", "strtrim",
}
