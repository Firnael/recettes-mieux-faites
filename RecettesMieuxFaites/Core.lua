-- RecettesMieuxFaites: sort recipes in the profession window. Right-click a recipe to
-- ignore it (it goes to an "Ignorées" section at the bottom of the list) or to
-- file it in a category of your own (shown at the top, under Favorites).
-- A checkbox in the Filter menu hides the "Ignorées" section.
-- Right-click a category of your own to rename it. Click a reagent of the
-- recipe shown to go to the recipe that makes it, if the profession has one.

local ADDON = ...

local IGNORED_NAME = "Ignorées"
local MENU_IGNORE = "Ignorer"
local MENU_UNIGNORE = "Ne plus ignorer"
local MENU_FILE = "Ranger dans"
local MENU_NEW = "Nouvelle catégorie…"
local MENU_REMOVE = "Retirer de « %s »"
local FILTER_SHOW = "Afficher les ignorées"
local POPUP_TEXT = "Nom de la nouvelle catégorie :"
local POPUP_ACCEPT = "Créer"
local MENU_RENAME = "Renommer…"
local RENAME_TEXT = "Nouveau nom de « %s » :"
local RENAME_ACCEPT = "Renommer"
local REAGENT_HINT = "Clic : voir la recette"

-- Blizzard gives Favorites the categoryID -1 so that its collapsed state is
-- remembered. Negative IDs below that are free: -2 for "Ignorées", then one
-- per category of the player's, kept in db.sectionIDs.
local FAVORITES_ID = -1
local IGNORED_ID = -2
local FIRST_SECTION_ID = -10
-- Top-level entries are sorted by group (Favorites 1, Learned 2, Unlearned
-- divider 3, Unlearned 4). Player categories go right under Favorites,
-- "Ignorées" below everything.
local SECTION_GROUP = 1.5
local IGNORED_GROUP = 100

local IGNORED = {} -- key of the "Ignorées" section in the tables below

local FAVORITES_STAR = CreateAtlasMarkup("auctionhouse-icon-favorite", 14, 14)

local db

-- Returns IGNORED, the name of the player's category, or nil.
local function SectionOf(recipeID)
	if db.ignored[recipeID] then
		return IGNORED
	end
	return db.assigned[recipeID]
end

local function SectionID(name)
	local id = db.sectionIDs[name]
	if not id then
		id = db.nextSectionID
		db.nextSectionID = id - 1
		db.sectionIDs[name] = id
	end
	return id
end

-- Names of the player's categories that hold at least one recipe, sorted.
local function SectionNames()
	local seen, names = {}, {}
	for _, name in pairs(db.assigned) do
		if not seen[name] then
			seen[name] = true
			table.insert(names, name)
		end
	end
	table.sort(names, function(a, b)
		return strcmputf8i(a, b) < 0
	end)
	return names
end

local function HasEntries(node)
	for _, child in ipairs(node:GetNodes()) do
		local data = child:GetData()
		if data.recipeInfo or data.categoryInfo then
			return true
		end
	end
	return false
end

-- Takes the recipes we file elsewhere out of the tree, and drops the
-- categories they leave empty. found[section][recipeID] = recipeInfo.
local function Extract(node, found)
	local children = node:GetNodes()
	for i = #children, 1, -1 do
		local child = children[i]
		local data = child:GetData()
		local recipeInfo = data.recipeInfo
		if recipeInfo then
			local id = recipeInfo.recipeID
			local section = SectionOf(id)
			if section then
				node:Remove(child, TreeDataProviderConstants.SkipInvalidation)
				found[section] = found[section] or {}
				-- A favorite also has a copy in Favorites. Keep the regular one, so
				-- the recipe shows up once, in our section only.
				if not recipeInfo.favoritesInstance or not found[section][id] then
					found[section][id] = recipeInfo
				end
			end
		elseif data.categoryInfo then
			Extract(child, found)
			if not HasEntries(child) then
				node:Remove(child, TreeDataProviderConstants.SkipInvalidation)
			end
		end
	end
end

-- Same order fields as Blizzard's categories: padding above (-1), recipes (0),
-- padding below (1). Recipes by name.
local function SortSection(lhs, rhs)
	local a, b = lhs:GetData(), rhs:GetData()
	if a.order ~= b.order then
		return a.order < b.order
	end
	return strcmputf8i(a.recipeInfo.name, b.recipeInfo.name) < 0
end

local function AddSection(dataProvider, categoryInfo, recipes, collapses)
	local section = dataProvider:GetRootNode():Insert({ categoryInfo = categoryInfo, group = categoryInfo.group })
	section:Insert({ topPadding = true, order = -1 })
	for _, recipeInfo in pairs(recipes) do
		if recipeInfo.favoritesInstance then
			-- Only the Favorites copy was in the list: it becomes the regular entry.
			recipeInfo = CopyTable(recipeInfo)
			recipeInfo.favoritesInstance = nil
		end
		section:Insert({ recipeInfo = recipeInfo, order = 0 })
	end
	section:Insert({ bottomPadding = true, order = 1 })
	section:SetSortComparator(SortSection, false, false)

	if collapses and collapses[categoryInfo.categoryID] then
		section:SetCollapsed(true, false, TreeDataProviderConstants.SkipInvalidation)
	end
end

-- Puts the star from the recipe panel's favorite button in front of the
-- Favorites header. Its categoryInfo is rebuilt on every call, so the name
-- never gets the star twice.
local function StarFavorites(dataProvider)
	for _, node in ipairs(dataProvider:GetRootNode():GetNodes()) do
		local categoryInfo = node:GetData().categoryInfo
		if categoryInfo and categoryInfo.categoryID == FAVORITES_ID then
			categoryInfo.name = FAVORITES_STAR .. " " .. categoryInfo.name
			return
		end
	end
end

local hooked = false

-- Blizzard_ProfessionsTemplates is load on demand, and its Camelot file
-- already wraps this function: wrap it once everything is loaded.
local function HookDataProvider()
	if hooked then
		return
	end
	hooked = true

	local original = Professions.GenerateCraftingDataProvider
	Professions.GenerateCraftingDataProvider = function(professionID, searching, noStripCategories, collapses)
		local dataProvider = original(professionID, searching, noStripCategories, collapses)
		StarFavorites(dataProvider)
		if not db or (next(db.ignored) == nil and next(db.assigned) == nil) then
			return dataProvider
		end

		local found = {}
		Extract(dataProvider:GetRootNode(), found)
		if next(found) == nil then
			return dataProvider
		end

		for section, recipes in pairs(found) do
			if section == IGNORED then
				if db.showIgnored then
					AddSection(dataProvider, {
						name = IGNORED_NAME,
						categoryID = IGNORED_ID,
						uiOrder = 0,
						group = IGNORED_GROUP,
						-- Greys the header out, like unlearned categories.
						unlearned = true,
					}, recipes, collapses)
				end
			else
				AddSection(dataProvider, {
					name = section,
					categoryID = SectionID(section),
					uiOrder = 0,
					group = SECTION_GROUP,
					-- Tells our headers from Blizzard's, for the right-click menu.
					recettesMieuxFaitesName = section,
				}, recipes, collapses)
			end
		end
		dataProvider:Invalidate()
		return dataProvider
	end
end

-- Rebuilds the recipe list, keeping collapsed categories and the selection.
local function RefreshList()
	local page = ProfessionsFrame and ProfessionsFrame.CraftingPage
	if not (page and page:IsVisible() and page.professionInfo) then
		return
	end

	page:StoreCollapses(page.RecipeList.ScrollBox)
	local professionInfo = CopyTable(page.professionInfo)
	-- Would select that recipe again and scroll back to it.
	professionInfo.openRecipeID = nil
	page:Init(professionInfo)
end

-- A recipe is in one section at most: ignoring it takes it out of the
-- player's category, and filing it un-ignores it.
local function SetIgnored(recipeID, ignored)
	db.ignored[recipeID] = ignored or nil
	if ignored then
		db.assigned[recipeID] = nil
	end
	RefreshList()
end

local function Assign(recipeID, name)
	db.assigned[recipeID] = name
	if name then
		db.ignored[recipeID] = nil
	end
	RefreshList()
end

-- Moves every recipe of the category to the new name. The category keeps its
-- ID, so its collapsed state, unless the name is already taken: then the two
-- merge under that one.
local function Rename(old, new)
	if new == old then
		return
	end
	for recipeID, name in pairs(db.assigned) do
		if name == old then
			db.assigned[recipeID] = new
		end
	end
	if not db.sectionIDs[new] then
		db.sectionIDs[new] = db.sectionIDs[old]
	end
	db.sectionIDs[old] = nil
	RefreshList()
end

local function AcceptRename(dialog, old)
	local new = strtrim(dialog:GetEditBox():GetText())
	if new ~= "" then
		Rename(old, new)
	end
end

StaticPopupDialogs["RECETTESMIEUXFAITES_RENAME_SECTION"] = {
	text = RENAME_TEXT,
	button1 = RENAME_ACCEPT,
	button2 = CANCEL,
	hasEditBox = 1,
	OnShow = function(dialog)
		dialog:GetEditBox():SetMaxLetters(40)
	end,
	OnAccept = AcceptRename,
	EditBoxOnEnterPressed = function(editBox, old)
		local dialog = editBox:GetParent()
		if dialog:GetButton1():IsEnabled() then
			AcceptRename(dialog, old)
			dialog:Hide()
		end
	end,
	EditBoxOnTextChanged = StaticPopup_StandardNonEmptyTextHandler,
	EditBoxOnEscapePressed = StaticPopup_StandardEditBoxOnEscapePressed,
	hideOnEscape = 1,
	timeout = 0,
	whileDead = 1,
}

local function ShowRename(name)
	local dialog = StaticPopup_Show("RECETTESMIEUXFAITES_RENAME_SECTION", name, nil, name)
	if dialog then
		local editBox = dialog:GetEditBox()
		editBox:SetText(name)
		editBox:HighlightText()
	end
end

StaticPopupDialogs["RECETTESMIEUXFAITES_NEW_SECTION"] = {
	text = POPUP_TEXT,
	button1 = POPUP_ACCEPT,
	button2 = CANCEL,
	hasEditBox = 1,
	OnShow = function(dialog)
		dialog:GetEditBox():SetMaxLetters(40)
	end,
	OnAccept = function(dialog, recipeID)
		local name = strtrim(dialog:GetEditBox():GetText())
		if name ~= "" then
			Assign(recipeID, name)
		end
	end,
	EditBoxOnEnterPressed = function(editBox, recipeID)
		local dialog = editBox:GetParent()
		if dialog:GetButton1():IsEnabled() then
			local name = strtrim(editBox:GetText())
			if name ~= "" then
				Assign(recipeID, name)
			end
			dialog:Hide()
		end
	end,
	EditBoxOnTextChanged = StaticPopup_StandardNonEmptyTextHandler,
	EditBoxOnEscapePressed = StaticPopup_StandardEditBoxOnEscapePressed,
	hideOnEscape = 1,
	timeout = 0,
	whileDead = 1,
}

local function SetupMenus()
	-- Right-click on a recipe: Blizzard's menu only has "Ajouter aux favoris".
	Menu.ModifyMenu("MENU_PROFESSIONS_RECIPE_LIST_FAVORITE", function(owner, rootDescription)
		local node = owner.GetElementData and owner:GetElementData()
		local recipeInfo = node and node:GetData().recipeInfo
		if not recipeInfo then
			return
		end

		local recipeID = recipeInfo.recipeID
		local current = SectionOf(recipeID)

		if current == IGNORED then
			rootDescription:CreateButton(MENU_UNIGNORE, function()
				SetIgnored(recipeID, false)
			end)
		else
			rootDescription:CreateButton(MENU_IGNORE, function()
				SetIgnored(recipeID, true)
			end)
		end

		local fileMenu = rootDescription:CreateButton(MENU_FILE)
		for _, name in ipairs(SectionNames()) do
			fileMenu:CreateRadio(name, function()
				return SectionOf(recipeID) == name
			end, function()
				Assign(recipeID, name)
				return MenuResponse.Close
			end)
		end
		fileMenu:CreateDivider()
		fileMenu:CreateButton(MENU_NEW, function()
			StaticPopup_Show("RECETTESMIEUXFAITES_NEW_SECTION", nil, nil, recipeID)
		end)

		if current and current ~= IGNORED then
			rootDescription:CreateButton(MENU_REMOVE:format(current), function()
				Assign(recipeID, nil)
			end)
		end
	end)

	Menu.ModifyMenu("MENU_PROFESSIONS_FILTER", function(_, rootDescription)
		rootDescription:CreateDivider()
		rootDescription:CreateCheckbox(FILTER_SHOW, function()
			return db.showIgnored
		end, function()
			db.showIgnored = not db.showIgnored
			RefreshList()
		end)
	end)
end

-- Blizzard saves which categories are folded only when the window closes, and
-- only the top-level ones. Every rebuild in between (after a craft, a skill-up,
-- a recipe learned) applies that old state again and unfolds what the player
-- folded since. We keep our own record, updated on every fold, all levels, and
-- hand it to Blizzard in place of its own. categoryID -> true.
local folded = {}

local function SaveCollapses()
	local page = ProfessionsFrame.CraftingPage
	local dataProvider = page.RecipeList.ScrollBox:GetDataProvider()
	-- Search results unfold everything: they say nothing of the player's choice.
	if dataProvider and not page.RecipeList.SearchBox:HasText() then
		-- Categories absent from the list (filters) keep their state.
		dataProvider:ForEach(function(node)
			local data = node:GetData()
			local categoryInfo = data and data.categoryInfo
			if categoryInfo then
				folded[categoryInfo.categoryID] = node:IsCollapsed() or nil
			end
		end, TreeDataProviderConstants.IncludeCollapsed)
	end
	page.collapses = CopyTable(folded)
end

-- Category headers: Blizzard's click handler folds the category on any
-- button. Right-click opens our menu on the player's categories instead, and
-- does nothing on the others.
local function OnRecipeListFrame(_, frame, node)
	local categoryInfo = node:GetData().categoryInfo
	if not categoryInfo then
		return
	end

	frame:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	local onClick = frame:GetScript("OnClick")
	frame:SetScript("OnClick", function(button, buttonName, down)
		if buttonName ~= "RightButton" then
			if onClick then
				onClick(button, buttonName, down)
			end
			SaveCollapses()
			return
		end

		local name = categoryInfo.recettesMieuxFaitesName
		if name then
			MenuUtil.CreateContextMenu(button, function(_, rootDescription)
				rootDescription:SetTag("MENU_RECETTESMIEUXFAITES_SECTION")
				rootDescription:CreateButton(MENU_RENAME, function()
					ShowRename(name)
				end)
			end)
		end
	end)
end

-- itemID -> recipeID of the open profession that makes it, learned recipes
-- first. Built on first use, dropped whenever the crafting page reloads.
local makers

local function RecipeMaking(itemID)
	if not makers then
		makers = {}
		local learned = {}
		for _, recipeID in ipairs(C_TradeSkillUI.GetAllRecipeIDs()) do
			local schematic = C_TradeSkillUI.GetRecipeSchematic(recipeID, false)
			local outputID = schematic and schematic.outputItemID
			if outputID and not learned[outputID] then
				local recipeInfo = C_TradeSkillUI.GetRecipeInfo(recipeID)
				if recipeInfo and recipeInfo.learned then
					learned[outputID] = true
					makers[outputID] = recipeID
				elseif not makers[outputID] then
					makers[outputID] = recipeID
				end
			end
		end
	end
	return makers[itemID]
end

-- Selects the recipe in the list, unfolding its category and scrolling to it,
-- as if the player had clicked it. A recipe the list does not show (search,
-- filters, hidden "Ignorées") still opens in the recipe panel.
local function GoToRecipe(recipeID)
	local page = ProfessionsFrame.CraftingPage
	local recipeInfo = C_TradeSkillUI.GetRecipeInfo(recipeID)
	if not recipeInfo then
		return
	end
	-- The list holds the first rank of each recipe.
	local first = Professions.GetFirstRecipe(recipeInfo)
	local firstID = first and first.recipeID or recipeID

	local dataProvider = page.RecipeList.ScrollBox:GetDataProvider()
	local node, favorite
	if dataProvider then
		dataProvider:ForEach(function(candidate)
			local info = candidate:GetData().recipeInfo
			if info and info.recipeID == firstID then
				if info.favoritesInstance then
					favorite = favorite or candidate
				elseif not node then
					node = candidate
				end
			end
		end, TreeDataProviderConstants.IncludeCollapsed)
	end
	node = node or favorite

	if not node then
		page:SelectRecipe(recipeInfo, true)
		return
	end

	local parent = node:GetParent()
	if parent then
		parent:SetParentsCollapsed(false)
		SaveCollapses()
	end
	page.RecipeList:SelectRecipe(node:GetData().recipeInfo, true)
	PlaySound(SOUNDKIT.UI_90_BLACKSMITHING_TREEITEMCLICK)
end

-- Reagent slots get new click and tooltip scripts on every Init: wrap them
-- each time. Blizzard's own click only links the item on Shift.
local function HookReagentSlots(form)
	if not Professions.InLocalCraftingMode() then
		return
	end
	local currentID = form:GetRecipeInfo() and form:GetRecipeInfo().recipeID
	for _, slot in ipairs(form:GetSlotsByReagentType(Enum.CraftingReagentType.Basic) or {}) do
		local schematic = slot:GetReagentSlotSchematic()
		local reagent = schematic and schematic.reagents[1]
		local targetID = schematic
			and schematic.reagentType == Enum.CraftingReagentType.Basic
			and Professions.GetReagentInputMode(schematic) ~= Professions.ReagentInputMode.Quality
			and reagent and reagent.itemID and RecipeMaking(reagent.itemID)
		if targetID and targetID ~= currentID then
			local button = slot.Button

			local onClick = button:GetScript("OnClick")
			button:SetScript("OnClick", function(self, buttonName, down)
				if onClick then
					onClick(self, buttonName, down)
				end
				if buttonName == "LeftButton" and not IsModifiedClick() and not slot:IsLoading() then
					GoToRecipe(targetID)
				end
			end)

			local onEnter = button:GetScript("OnEnter")
			button:SetScript("OnEnter", function(self)
				if onEnter then
					onEnter(self)
				end
				if GameTooltip:IsOwned(self) then
					GameTooltip:AddLine(REAGENT_HINT, GREEN_FONT_COLOR:GetRGB())
					GameTooltip:Show()
				end
			end)
		end
	end
end

local professionsHooked = false

local function HookProfessionsFrame()
	if professionsHooked or not (ProfessionsFrame and ProfessionsFrame.CraftingPage) then
		return
	end
	professionsHooked = true

	local page = ProfessionsFrame.CraftingPage
	ScrollUtil.AddInitializedFrameCallback(page.RecipeList.ScrollBox, OnRecipeListFrame, page)
	hooksecurefunc(page, "Init", function()
		makers = nil
	end)
	-- Called when the window closes, and by RefreshList.
	hooksecurefunc(page, "StoreCollapses", function(self, scrollBox)
		if scrollBox == self.RecipeList.ScrollBox then
			SaveCollapses()
		end
	end)
	hooksecurefunc(page.SchematicForm, "Init", HookReagentSlots)
end

local IsAddOnLoaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(_, _, name)
	if name == ADDON then
		RecettesMieuxFaitesDB = RecettesMieuxFaitesDB or {}
		db = RecettesMieuxFaitesDB
		db.ignored = db.ignored or {}
		db.assigned = db.assigned or {}
		db.sectionIDs = db.sectionIDs or {}
		db.nextSectionID = db.nextSectionID or FIRST_SECTION_ID
		if db.showIgnored == nil then
			db.showIgnored = true
		end

		SetupMenus()
		if IsAddOnLoaded("Blizzard_ProfessionsTemplates") then
			HookDataProvider()
		end
		if IsAddOnLoaded("Blizzard_Professions") then
			HookProfessionsFrame()
		end
	elseif name == "Blizzard_ProfessionsTemplates" then
		HookDataProvider()
	elseif name == "Blizzard_Professions" then
		HookProfessionsFrame()
	end
end)
