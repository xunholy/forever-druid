-- A druid icon on the minimap ring. Settings live in the settings window; this only gets you there.
--   Left-click: a two-line menu (all settings, move the HUD)
--   Right-click: unlock / lock the HUD for moving
--   Shift-click: straight to the settings
--   Drag: move the icon around the ring
-- The addon menu entry (minimap addon compartment) does the same.

local _, ns = ...
if not ns.supported then
	return
end
local L = ns.L

local button
local atan2 = math.atan2 or math.atan -- WoW's Lua 5.1 has atan2; 5.3+ folds it into atan

---------------------------------------------------------------------------
-- The menu. Kept to two lines on purpose: a new option belongs on a settings page.
---------------------------------------------------------------------------

-- Builds the menu into a rootDescription from Blizzard's Menu system. Kept separate from the
-- opening code so the tests can walk it.
function ns.BuildQuickMenu(root)
	root:CreateTitle(ns.DISPLAY_NAME)
	root:CreateButton(L["All settings..."], function()
		ns.OpenOptions()
	end)
	if ns.db.unlocked then
		root:CreateButton(L["Done moving"], function()
			ns.SetUnlocked(false)
		end)
	else
		root:CreateButton(L["Move the HUD"], function()
			ns.StartMoving()
		end)
	end
end

---------------------------------------------------------------------------
-- A HUD piece's own help and menu (while unlocked)
---------------------------------------------------------------------------

local SIZES = { 0.8, 0.9, 1, 1.1, 1.25, 1.5 }

local function Percent(value)
	return ("%d%%"):format(math.floor(value * 100 + 0.5))
end

function ns.ShowPieceTooltip(anchor)
	local key = anchor.fdKey
	GameTooltip:SetOwner(anchor, "ANCHOR_RIGHT")
	GameTooltip:SetText(L[ns.MODULE_TITLES and ns.MODULE_TITLES[key] or key] or key, 1, 0.82, 0)
	local note = ns.MODULE_NOTES and ns.MODULE_NOTES[key]
	if note then
		GameTooltip:AddLine(L[note], 1, 1, 1, true)
	end
	if ns.IsStacked(anchor) then
		GameTooltip:AddLine(L["Drag: move the whole column. Shift-drag: give this piece its own spot."], 0.6, 0.8, 1, true)
	else
		GameTooltip:AddLine(L["Drag: move this piece."], 0.6, 0.8, 1, true)
	end
	GameTooltip:AddLine(L["Arrow keys: nudge. Right-click: options for this piece."], 0.6, 0.8, 1, true)
	GameTooltip:Show()
end

function ns.BuildPieceMenu(root, key)
	root:CreateTitle(L[ns.MODULE_TITLES and ns.MODULE_TITLES[key] or key] or key)
	root:CreateButton(L["Settings for this part..."], function()
		ns.OpenModuleSettings(key)
	end)
	if ns.modules[key] then
		root:CreateButton(L["Hide this part"], function()
			ns.SetModuleEnabled(key, false)
			ns.Print((L[ns.MODULE_TITLES[key] or key]) .. " " .. L["hidden - turn it back on in /fd config"])
		end)
		local size = root:CreateButton(L["Size"])
		for _, value in ipairs(SIZES) do
			size:CreateRadio(Percent(value), function()
				return math.abs((ns.db.modules[key].scale or 1) - value) < 0.001
			end, function()
				ns.db.modules[key].scale = value
				ns.ApplyScales()
			end)
		end
	end
	if ns.IsStackable(key) then
		if ns.db.layout.stack and not ns.db.layout.detached[key] then
			root:CreateButton(L["Give it its own spot"], function()
				ns.SetStacked(key, false)
			end)
		else
			root:CreateButton(L["Put it back in the column"], function()
				ns.SetStacked(key, true)
			end)
		end
	end
	root:CreateButton(L["Reset its position"], function()
		ns.ResetPiece(key)
	end)
	root:CreateDivider()
	root:CreateButton(L["Lock the HUD"], function()
		ns.SetUnlocked(false)
	end)
end

function ns.OpenPieceMenu(anchor)
	GameTooltip:Hide()
	MenuUtil.CreateContextMenu(anchor, function(_, root)
		local ok, err = pcall(ns.BuildPieceMenu, root, anchor.fdKey)
		if not ok then
			ns.ReportError(err)
		end
	end)
end

function ns.OpenQuickMenu(owner)
	MenuUtil.CreateContextMenu(owner or UIParent, function(_, root)
		local ok, err = pcall(ns.BuildQuickMenu, root)
		if not ok then
			ns.ReportError(err)
		end
	end)
end

---------------------------------------------------------------------------
-- The button
---------------------------------------------------------------------------

-- Where on the ring an angle (degrees, 0 = right, counter-clockwise) puts the button.
-- Round minimaps get a circle; square ones (set by some map addons) get the square's edge.
function ns.MinimapOffset(angle)
	local radians = math.rad(angle)
	local x, y = math.cos(radians), math.sin(radians)
	local w = (tonumber(Minimap:GetWidth()) or 140) / 2 + 5
	local h = (tonumber(Minimap:GetHeight()) or 140) / 2 + 5
	local shape = GetMinimapShape and GetMinimapShape() or "ROUND"
	if shape == "SQUARE" then
		local diagW, diagH = math.sqrt(2 * w * w) - 10, math.sqrt(2 * h * h) - 10
		return math.max(-w, math.min(x * diagW, w)), math.max(-h, math.min(y * diagH, h))
	end
	return x * w, y * h
end

local function Place()
	local x, y = ns.MinimapOffset(ns.db.minimap.angle or 200)
	button:ClearAllPoints()
	button:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

local function CursorAngle()
	local mx, my = Minimap:GetCenter()
	local px, py = GetCursorPosition()
	local scale = Minimap:GetEffectiveScale()
	if not (mx and my and px and py and scale) then
		return nil
	end
	return math.deg(atan2(py / scale - my, px / scale - mx)) % 360
end

local function ShowTooltip(owner)
	GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
	GameTooltip:SetText(ns.DISPLAY_NAME .. " " .. ns.VERSION)
	GameTooltip:AddLine(L["Left-click: settings"], 1, 1, 1)
	GameTooltip:AddLine(L["Right-click: move the HUD, or lock it again"], 1, 1, 1)
	GameTooltip:AddLine(L["Drag: move this button"], 0.7, 0.7, 0.7)
	GameTooltip:Show()
end
ns.ShowLauncherTooltip = ShowTooltip

-- Shared by the minimap button and the addon menu entry.
function ns.LauncherClick(owner, mouseButton)
	if mouseButton == "RightButton" then
		ns.SetUnlocked(not ns.db.unlocked) -- the move bar says the rest
	elseif IsShiftKeyDown() then
		ns.OpenOptions()
	else
		ns.OpenQuickMenu(owner)
	end
end

local function CreateButton()
	button = CreateFrame("Button", "ForeverDruidMinimapButton", Minimap)
	button:SetFrameStrata("MEDIUM")
	button:SetFrameLevel(8)
	button:SetSize(31, 31)
	button:RegisterForClicks("AnyUp")
	button:RegisterForDrag("LeftButton")
	button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

	local background = button:CreateTexture(nil, "BACKGROUND")
	background:SetSize(20, 20)
	background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
	background:SetPoint("TOPLEFT", 7, -5)

	local icon = button:CreateTexture(nil, "ARTWORK")
	icon:SetSize(17, 17)
	icon:SetTexture("Interface\\Icons\\Ability_Druid_CatForm")
	icon:SetTexCoord(0.05, 0.95, 0.05, 0.95)
	icon:SetPoint("TOPLEFT", 7, -6)
	button.icon = icon

	local border = button:CreateTexture(nil, "OVERLAY")
	border:SetSize(53, 53)
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	border:SetPoint("TOPLEFT")

	button:SetScript("OnClick", function(self, mouseButton)
		ns.LauncherClick(self, mouseButton)
	end)
	button:SetScript("OnEnter", ShowTooltip)
	button:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)
	button:SetScript("OnDragStart", function(self)
		GameTooltip:Hide()
		self:SetScript("OnUpdate", function()
			local angle = CursorAngle()
			if angle then
				ns.db.minimap.angle = angle
				Place()
			end
		end)
	end)
	button:SetScript("OnDragStop", function(self)
		self:SetScript("OnUpdate", nil)
	end)
	ns.minimapButton = button
end

function ns.SetMinimapButtonShown(shown)
	ns.db.minimap.hide = not shown
	if shown and not button and Minimap then
		CreateButton()
	end
	if button then
		Place()
		button:SetShown(shown)
	end
end

ns.Listen("FD_LOGIN", function()
	local ok, err = pcall(ns.SetMinimapButtonShown, not ns.db.minimap.hide)
	if not ok then
		ns.ReportError(err)
	end
end)
