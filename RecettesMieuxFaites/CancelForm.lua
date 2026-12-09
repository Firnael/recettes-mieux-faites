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

local function Cover(target)
	local overlay = CreateFrame("Button", nil, UIParent, "SecureActionButtonTemplate")
	overlay.target = target
	overlay:SetAllPoints(target)
	overlay:SetFrameStrata(target:GetFrameStrata())
	overlay:SetFrameLevel(target:GetFrameLevel() + 10)
	overlay:RegisterForClicks("LeftButtonUp")
	overlay:SetAttribute("type", "macro")
	overlay:SetAttribute("macrotext", "/cancelform")
	-- Runs after the macro, during the same click.
	overlay:SetScript("PostClick", function()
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
