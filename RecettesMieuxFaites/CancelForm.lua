-- Druids and shamans can't craft while shapeshifted ("Vous n'avez pas la
-- bonne forme"). Addon code can't leave the form (CancelShapeshiftForm is
-- protected), so while the player is shapeshifted an invisible secure button
-- covers each Create button: its click runs "/cancelform", then clicks the
-- real button underneath.

local _, class = UnitClass("player")
if class ~= "DRUID" and class ~= "SHAMAN" then
	return
end

local overlays = {}
local pending = false -- Blizzard_Professions loaded during combat
local trace = false -- /rmfforme: print each intercepted click

-- Protected frames can't be shown or hidden in combat. Overlays are all hidden
-- when combat starts, so Blizzard's buttons work as usual until it ends.
local function Update(overlay)
	if InCombatLockdown() then
		return
	end
	local target = overlay.target
	overlay:SetShown(GetShapeshiftForm() > 0 and target:IsVisible() and target:IsEnabled())
end

local function UpdateAll()
	for _, overlay in ipairs(overlays) do
		Update(overlay)
	end
end

-- ProfessionsFrame is toplevel: every click in it raises its frame levels, so an
-- overlay in the same strata ends up under the real button and the click goes
-- straight to it ("wrong form"). One strata above, it stays on top.
local STRATA_ABOVE = {
	BACKGROUND = "LOW", LOW = "MEDIUM", MEDIUM = "HIGH", HIGH = "DIALOG",
	DIALOG = "FULLSCREEN", FULLSCREEN = "FULLSCREEN_DIALOG",
}

local function Cover(target)
	local overlay = CreateFrame("Button", nil, UIParent, "SecureActionButtonTemplate")
	overlay.target = target
	overlay:SetAllPoints(target)
	overlay:SetFrameStrata(STRATA_ABOVE[target:GetFrameStrata()] or "DIALOG")
	overlay:RegisterForClicks("LeftButtonUp")
	-- Without this, the ActionButtonUseKeyDown option (on by default) makes the secure
	-- template run the macro only on the press, which this button doesn't listen to: the
	-- form stayed and PostClick still clicked the real button ("wrong form").
	overlay:SetAttribute("useOnKeyDown", false)
	overlay:SetAttribute("type", "macro")
	overlay:SetAttribute("macrotext", "/cancelform")
	-- Runs after the macro, during the same click.
	overlay:SetScript("PostClick", function()
		if trace then
			print(("|cffffd100RMF|r clic intercepté, forme après /cancelform : %d"):format(GetShapeshiftForm()))
		end
		target:Click()
	end)
	-- The overlay takes the mouse: show the hover on the real button.
	overlay:SetScript("OnEnter", function()
		target:LockHighlight()
	end)
	overlay:SetScript("OnLeave", function()
		target:UnlockHighlight()
	end)
	overlay:Hide()

	for _, script in ipairs({ "OnShow", "OnHide", "OnEnable", "OnDisable" }) do
		target:HookScript(script, function()
			Update(overlay)
		end)
	end
	table.insert(overlays, overlay)
end

local function CoverCraftingPage()
	if InCombatLockdown() then
		pending = true
		return
	end
	pending = false
	local page = ProfessionsFrame.CraftingPage
	Cover(page.CreateButton)
	Cover(page.CreateAllButton)
	UpdateAll()
end

local IsAddOnLoaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("UPDATE_SHAPESHIFT_FORM")
frame:RegisterEvent("PLAYER_REGEN_DISABLED")
frame:RegisterEvent("PLAYER_REGEN_ENABLED")
frame:SetScript("OnEvent", function(_, event, name)
	if event == "ADDON_LOADED" then
		if name == "Blizzard_Professions" then
			CoverCraftingPage()
		end
	elseif event == "PLAYER_REGEN_DISABLED" then
		-- Fires just before the lockdown: last chance to hide them.
		for _, overlay in ipairs(overlays) do
			overlay:Hide()
		end
	elseif event == "PLAYER_REGEN_ENABLED" then
		if pending then
			CoverCraftingPage()
		else
			UpdateAll()
		end
	else
		UpdateAll()
	end
end)

if IsAddOnLoaded("Blizzard_Professions") then
	CoverCraftingPage()
end

-- Diagnosis: the state of each overlay against its button, and the click trace on/off.
SLASH_RECETTESMIEUXFAITESFORME1 = "/rmfforme"
SlashCmdList.RECETTESMIEUXFAITESFORME = function()
	trace = not trace
	print(("|cffffd100RMF|r forme %d, ActionButtonUseKeyDown %s, %d bouton(s) couvert(s), trace des clics %s"):format(
		GetShapeshiftForm(), tostring(GetCVar("ActionButtonUseKeyDown")), #overlays, trace and "activée" or "désactivée"))
	for i, overlay in ipairs(overlays) do
		local target = overlay.target
		print(("  %d : affiché %s, %s/%d sur le bouton %s/%d (visible %s, actif %s)"):format(i,
			tostring(overlay:IsShown()), overlay:GetFrameStrata(), overlay:GetFrameLevel(),
			target:GetFrameStrata(), target:GetFrameLevel(), tostring(target:IsVisible()), tostring(target:IsEnabled())))
	end
end
