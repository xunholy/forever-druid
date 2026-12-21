-- Kill marker: how much your DoTs still have to deal, drawn on the target's health bar, and a skull
-- on its portrait once that's enough to kill it. The tracking is in DotData.lua.
--
-- The target's health is secret, so nothing here compares it with the damage. Two status bars do:
--   * the marker lies over the health bar with the mob's maximum health as its maximum and the
--     remaining damage as its value, so its fill is the damage on the health bar's own scale. If
--     the health ends inside it, the DoTs will finish the mob.
--   * the skull rides the end of a very long bar inside a small clipping window, with the mob's
--     current health as the maximum. The fill only reaches the window when damage >= health.
-- Both tricks are DoesItDie's (Joe Greive, MIT License; see NOTICE).
--
-- The frames are our own, parented to UIParent and laid over the target frame, so the target frame
-- itself is never touched.

local _, ns = ...
if not ns.supported then
	return
end
local D = ns.dots

local TICK = 0.1
local BAR_LENGTH = 10000
local SKULL_SIZE = 28
local WHITE = "Interface\\Buttons\\WHITE8X8"
local SKULL = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull"

local module = ns.RegisterModule("killmarker", {})

local holder, marker, edge, window, skullBar, skull
local healthBar, portrait
local ticker
module.stats = { updates = 0, shown = 0, lastDamage = 0, lastCount = 0 }

local function Config()
	return ns.ModuleConfig("killmarker")
end

-- The target frame's health bar and portrait (Blizzard_UnitFrame/Camelot/TargetFrame.lua:67-73).
local function FindTargetFrame()
	local frame = TargetFrame
	if type(frame) ~= "table" then
		return nil, nil
	end
	local main = frame.TargetFrameContent and frame.TargetFrameContent.TargetFrameContentMain
	local bars = main and main.HealthBarsContainer
	return bars and bars.HealthBar or nil, frame.TargetFrameContainer and frame.TargetFrameContainer.Portrait or nil
end

local function Build()
	if holder then
		return
	end
	holder = CreateFrame("Frame", nil, UIParent)
	holder:SetFrameStrata("MEDIUM")
	holder:SetFrameLevel(50) -- above the target frame's own bars, whatever their level
	holder:Hide()

	marker = CreateFrame("StatusBar", nil, holder)
	marker:SetStatusBarTexture(WHITE)
	marker:SetStatusBarColor(1, 0.82, 0, 0.45)
	-- A bright line at the marker's end: where the health has to fall to.
	edge = marker:CreateTexture(nil, "OVERLAY")
	edge:SetColorTexture(1, 0.95, 0.6, 0.95)
	edge:SetWidth(2)
	edge:SetPoint("TOP", marker:GetStatusBarTexture(), "TOPRIGHT")
	edge:SetPoint("BOTTOM", marker:GetStatusBarTexture(), "BOTTOMRIGHT")

	window = CreateFrame("Frame", nil, holder)
	window:SetClipsChildren(true)
	skullBar = CreateFrame("StatusBar", nil, window)
	skullBar:SetPoint("RIGHT", window, "RIGHT")
	skullBar:SetStatusBarTexture(WHITE)
	skullBar:SetStatusBarColor(0, 0, 0, 0)
	skull = skullBar:CreateTexture(nil, "OVERLAY")
	skull:SetTexture(SKULL)
	skull:SetPoint("RIGHT", skullBar:GetStatusBarTexture(), "RIGHT")
end

-- Lays our frames over the target frame as it is now. False when it can't be found.
local function Attach()
	Build()
	healthBar, portrait = FindTargetFrame()
	if not healthBar then
		return false
	end
	local cfg = Config()
	local size = SKULL_SIZE * (cfg.scale or 1) -- the scale setting sizes the skull; the marker follows the bar
	marker:ClearAllPoints()
	marker:SetAllPoints(healthBar)
	window:ClearAllPoints()
	window:SetSize(size, size)
	window:SetPoint("CENTER", portrait or healthBar, "CENTER")
	skullBar:SetSize(BAR_LENGTH, size)
	skull:SetSize(size, size)
	marker:SetShown(cfg.marker ~= false)
	window:SetShown(cfg.icon ~= false)
	return true
end

local function HideAll()
	if holder and holder:IsShown() then
		holder:Hide()
	end
end

local function TargetFrameVisible()
	local frame = TargetFrame
	if type(frame) ~= "table" then
		return false
	end
	local ok, visible = pcall(frame.IsVisible, frame)
	return ok and not ns.IsSecret(visible) and visible == true
end

function module.Update()
	module.stats.updates = module.stats.updates + 1
	if not healthBar and not Attach() then
		return
	end
	local damage, count = D.ForUnit("target")
	module.stats.lastDamage, module.stats.lastCount = damage, count
	if count == 0 or damage <= 0 or not TargetFrameVisible() or ns.SafeReadable(UnitIsDead, "target") == true then
		HideAll()
		return
	end
	-- Health and maximum health are secret: handed straight to the bars, never read.
	local ok = pcall(function()
		marker:SetMinMaxValues(0, UnitHealthMax("target"))
		marker:SetValue(damage)
		skullBar:SetMinMaxValues(0, UnitHealth("target"))
		skullBar:SetValue(damage)
	end)
	if not ok then
		HideAll()
		return
	end
	if not holder:IsShown() then
		holder:Show()
		module.stats.shown = module.stats.shown + 1
	end
end

function module.Tick()
	if D.Any() then
		D.Housekeep(GetTime())
		module.Update()
	else
		HideAll()
	end
end

function module:Enable()
	Attach()
	if ticker then
		ticker:Cancel()
	end
	ticker = C_Timer.NewTicker(TICK, module.Tick)
end

function module:Disable()
	if ticker then
		ticker:Cancel()
		ticker = nil
	end
	HideAll()
end

function module:Refresh()
	healthBar = nil
	if Attach() then
		module.Update()
	end
end

-- For /fd kill: what's counted on the target now and what's been learned.
function module.Summary()
	local L = ns.L
	local lines = {}
	local damage, count, list = D.ForUnit("target")
	if count > 0 then
		lines[#lines + 1] = L["On your target: %d damage still to come from %d effect(s)"]:format(damage, count)
		for _, entry in ipairs(list) do
			lines[#lines + 1] = ("  %s: %d"):format(entry.name, math.floor(entry.damage + 0.5))
		end
	else
		lines[#lines + 1] = L["Nothing of yours is ticking on your target."]
	end
	local learned = D.Learned()
	if #learned == 0 then
		lines[#lines + 1] = L["No tick sizes learned yet: until then it goes by the tooltip, which runs low."]
	else
		lines[#lines + 1] = L["Learned tick sizes:"]
		for _, row in ipairs(learned) do
			local points = row.points and (" " .. L["(%d points)"]:format(row.points)) or ""
			lines[#lines + 1] = ("  %s%s: %.1f"):format(row.name, points, row.tick)
		end
	end
	return lines
end

-- For the tests: the frame holding both, the marker and the skull's bar.
function module.Widgets()
	return holder, marker, skullBar
end

local function Enabled()
	return module.enabled == true
end

ns.OnUnit("UNIT_SPELLCAST_SENT", "player", function(_, _, targetName, castGUID, spellID)
	if Enabled() then
		D.OnSent(spellID, castGUID, targetName)
	end
end)
ns.OnUnit("UNIT_SPELLCAST_SUCCEEDED", "player", function(_, _, castGUID, spellID)
	if Enabled() and D.OnCast(spellID, castGUID) then
		module.Update()
	end
end)
ns.On("UNIT_COMBAT", function(_, unit, action, flag, amount, school)
	if Enabled() and D.OnUnitCombat(unit, action, flag, amount, school) then
		module.Update()
	end
end)
ns.On("PLAYER_TARGET_CHANGED", function()
	if Enabled() then
		D.TargetChanged()
		module.Update()
	end
end)
ns.On("PLAYER_REGEN_ENABLED", function()
	if Enabled() then
		D.CombatEnded()
	end
end)
ns.On("NAME_PLATE_UNIT_ADDED", function(_, unit)
	D.PlateChanged(unit)
end)
ns.On("NAME_PLATE_UNIT_REMOVED", function(_, unit)
	D.PlateChanged(unit)
end)
