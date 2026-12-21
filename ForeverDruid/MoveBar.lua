-- The small window that's up while the HUD is unlocked: says what dragging does and holds the
-- buttons you'd otherwise need a command or a settings page for. Closing it locks the HUD.

local _, ns = ...
if not ns.supported then
	return
end
local L = ns.L

local bar

local function Toggle(label, anchorTo, get, set)
	local check = CreateFrame("CheckButton", nil, bar, "UICheckButtonTemplate")
	check:SetSize(24, 24)
	check:SetPoint("LEFT", anchorTo, "RIGHT", 14, 0)
	local text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	text:SetPoint("LEFT", check, "RIGHT", 1, 0)
	text:SetText(label)
	check:SetScript("OnClick", function(self)
		set(self:GetChecked() and true or false)
	end)
	check.Sync = function()
		check:SetChecked(get() and true or false)
	end
	return check, text
end

local function Build()
	bar = ns.Window("ForeverDruidMoveBar", L["Moving the HUD"], 480, 132, true)
	bar:ClearAllPoints()
	bar:SetPoint("TOP", UIParent, "TOP", 0, -90)
	bar.body:SetText(L["Drag a green box to move the whole column, or Shift-drag it to move that piece alone. Arrow keys nudge, right-click for its options."])

	local done = ns.WindowButton(bar, L["Done"], 90, function()
		bar:Hide()
	end)
	done:SetPoint("BOTTOMLEFT", 16, 14)
	local grid, gridText = Toggle(L["Grid"], done, function()
		return ns.db.grid
	end, function(value)
		ns.db.grid = value
		ns.UpdateGrid()
	end)
	local samples = Toggle(L["Sample icons"], gridText, function()
		return ns.db.preview
	end, function(value)
		ns.db.preview = value
		ns.Fire("FD_LOCK_CHANGED", ns.db.unlocked)
	end)
	local reset = ns.WindowButton(bar, L["Reset positions"], 130, function()
		ns.ConfirmResetPositions()
	end)
	reset:SetPoint("BOTTOMRIGHT", -16, 14)

	bar.done, bar.grid, bar.samples, bar.reset = done, grid, samples, reset
	bar:SetScript("OnHide", function(self)
		-- Still "shown" means the whole interface was hidden (Alt-Z), not this window closed.
		if not self:IsShown() and ns.db.unlocked then
			ns.SetUnlocked(false)
		end
	end)
end

ns.Listen("FD_LOCK_CHANGED", function(_, unlocked)
	if unlocked then
		if not bar then
			Build()
		end
		bar.grid.Sync()
		bar.samples.Sync()
		bar:Show()
	elseif bar and bar:IsShown() then
		bar:Hide()
	end
end)
ns.Listen("FD_LOGIN", function()
	if ns.db.unlocked then
		ns.Fire("FD_LOCK_CHANGED", true) -- left unlocked last time
	end
end)

-- Unlocks the HUD and gets the settings window out of the way, so you can see what you're moving.
function ns.StartMoving()
	if not ns.SetUnlocked(true) then
		return false
	end
	if SettingsPanel and SettingsPanel:IsShown() then
		HideUIPanel(SettingsPanel)
	end
	return true
end
