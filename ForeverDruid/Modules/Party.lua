-- Party panel: one row per party member with your HoTs on them (Rejuvenation, Regrowth, Wild
-- Growth) and their timers, a Rebirth hint when one is dead and you can bring them back, and an
-- Innervate hint that fades in when a healer runs low on mana.
--
-- The game draws the HoTs (Auras.lua). The Innervate hint never reads anyone's mana: a curve turns
-- their mana percentage into the icon's alpha inside the client (SetAlpha accepts the secret result).

local _, ns = ...
if not ns.supported then
	return
end
local L = ns.L

local M = ns.RegisterModule("party", {})

local MANA = Enum.PowerType.Mana
local UNITS = { "player", "party1", "party2", "party3", "party4" }
local HEALER_CLASSES = { PRIEST = true, DRUID = true, SHAMAN = true, PALADIN = true }
local MAX_HOTS = 4
local HOT_SPACING = 2
local HOT_BORDER = { 0.1, 0.6, 0.2, 0.9 }
local HOT_KEYS = { "rejuvenation", "regrowth", "wildGrowth" }

M.stats = { rows = 0 }
local rows = {}
M.rowFrames = rows
local lowManaCurve

local function BuildCurve()
	-- Fully visible under 25% mana, fading out by 40%.
	lowManaCurve = lowManaCurve or ns.Curve(0, 1, 0.25, 1, 0.40, 0, 1, 0)
	return lowManaCurve
end

local function Units()
	local cfg = ns.ModuleConfig("party")
	local list = {}
	for _, unit in ipairs(UNITS) do
		if (unit ~= "player" or cfg.includeSelf) and ns.SafeReadable(UnitExists, unit) then
			list[#list + 1] = unit
		end
	end
	return list
end

-- A seed for the Rebirth rank you know, if that rank needs one we know of.
local function HasSeed()
	local seeds = ns.leveling.SeedFor(ns.KnownSpell("rebirth"))
	return seeds == nil or ns.modules.reminders.CountItems({ seeds }) > 0
end

-- Dead, still in their body (Rebirth can't reach a released ghost), and not you.
local function CanBeReborn(unit)
	return unit ~= "player" and ns.SafeReadable(UnitIsDead, unit) == true and ns.SafeReadable(UnitIsGhost, unit) ~= true
end

local function AssignedRole(unit)
	local role = ns.SafeReadable(UnitGroupRolesAssigned, unit)
	return type(role) == "string" and role or "NONE"
end

-- Healer by assigned role; by class only when nobody in the group has a role assigned.
local function IsHealer(unit, groupHasRoles)
	if unit == "player" then
		return false -- you don't Innervate-hint yourself
	end
	local role = AssignedRole(unit)
	if role == "HEALER" then
		return true
	elseif role ~= "NONE" or groupHasRoles then
		return false
	end
	local ok, _, classFile = pcall(UnitClass, unit)
	if not ok or ns.IsSecret(classFile) or type(classFile) ~= "string" then
		return false
	end
	return HEALER_CLASSES[classFile] or false
end

local function RowFor(index)
	local row = rows[index]
	if row then
		return row
	end
	local cfg = ns.ModuleConfig("party")
	row = CreateFrame("Frame", nil, M.anchor)
	local name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	name:SetPoint("LEFT", row, "LEFT", 0, 0)
	name:SetWidth(70)
	name:SetJustifyH("LEFT")
	row.name = name
	row.samples = {}
	row.rebirth = ns.CreateIcon(row, cfg.size)
	row.rebirth.icon:SetTexture(ns.SpellIcon(20484))
	row.rebirth:Hide()
	row.innervate = ns.CreateIcon(row, cfg.size)
	row.innervate.icon:SetTexture(ns.SpellIcon(29166))
	row.innervate:Hide()
	row.fdIndex = index
	rows[index] = row
	return row
end

local NAME_WIDTH = 74

-- Width of a row's content at an icon size.
local function RowWidth(size)
	return NAME_WIDTH + MAX_HOTS * (size + 2) + 6 + size
end

-- Sizes and positions every part of a row, so the size slider applies to rows already made.
local function LayoutRow(row, size)
	if row.fdSize == size then
		return
	end
	row.fdSize = size
	row:SetSize(RowWidth(size), size)
	if row.hots then
		row.hots:Configure(size, HOT_SPACING, MAX_HOTS)
	end
	local hintX = NAME_WIDTH + MAX_HOTS * (size + 2) + 6
	for _, hint in ipairs({ row.rebirth, row.innervate }) do
		hint:SetSize(size, size)
		hint:ClearAllPoints()
		hint:SetPoint("LEFT", row, "LEFT", hintX, 0)
	end
	row:ClearAllPoints()
	row:SetPoint("TOPLEFT", M.anchor, "TOPLEFT", 0, -(row.fdIndex - 1) * (size + 4))
end

function M:ShouldShow()
	if ns.db.unlocked then
		return true
	end
	local cfg = ns.ModuleConfig("party")
	if not ns.SafeReadable(IsInGroup) then
		return false
	end
	return not cfg.healerOnly or ns.role == "healer"
end

-- The row's HoTs, made for the unit it first shows and pointed elsewhere if the rows shift.
local function ShowHots(row, unit)
	if not row.hots then
		row.hots = ns.CreateAuraRow(row, { unit = unit, size = row.fdSize, spacing = HOT_SPACING, max = MAX_HOTS,
			point = { "LEFT", row, "LEFT", NAME_WIDTH, 0 },
			groups = { { key = "hots", filter = "HELPFUL|PLAYER", border = HOT_BORDER, include = ns.AuraIDs(HOT_KEYS) } } })
	end
	row.hots:SetUnit(unit)
	row.hots:SetShown(true)
end

local function ShowSample(row, shown)
	if shown and not row.samples[1] then
		row.samples[1] = ns.CreateIcon(row, row.fdSize, { reverse = true, borderColor = HOT_BORDER })
	end
	local hot = row.samples[1]
	if not hot then
		return
	end
	hot:SetShown(shown)
	if shown then
		hot:SetSize(row.fdSize, row.fdSize)
		hot:SetPoint("LEFT", row, "LEFT", NAME_WIDTH, 0)
		hot.icon:SetTexture(ns.SpellIcon(774))
		hot.cooldown:SetCooldown(GetTime() - 3, 12)
	end
end

local function FillSample(row, i)
	row.name:SetText(({ "Tank", "Healer", "Rogue" })[i] or "Party")
	if row.hots then
		row.hots:SetShown(false)
	end
	ShowSample(row, true)
	row.rebirth:SetShown(i == 3)
	row.innervate:SetShown(i == 2)
	row.innervate:SetAlpha(1)
end

function M:Refresh()
	local cfg = ns.ModuleConfig("party")
	local show = self:ShouldShow() and true or false
	self.anchor:SetShown(show)
	if not show then
		return
	end
	local units = ns.Previewing() and { "s1", "s2", "s3" } or Units()
	local rebirthID = cfg.rebirthHint and ns.IsCastable("rebirth") and HasSeed() and ns.KnownSpell("rebirth")
	local innervateKnown = ns.IsCastable("innervate")
	local curve = BuildCurve()
	local groupHasRoles = false
	for _, unit in ipairs(units) do
		groupHasRoles = groupHasRoles or (unit ~= "player" and AssignedRole(unit) ~= "NONE")
	end
	for i, unit in ipairs(units) do
		local row = RowFor(i)
		LayoutRow(row, cfg.size) -- sizes and places it; nothing to do unless the size changed
		if ns.Previewing() then
			FillSample(row, i)
		else
			row.name:SetText(UnitName(unit)) -- may be secret; the font string draws it anyway
			ShowSample(row, false)
			ShowHots(row, unit)
			local dead = ns.SafeReadable(UnitIsDeadOrGhost, unit) == true
			local reborn = rebirthID and CanBeReborn(unit) or false
			row.rebirth:SetShown(reborn)
			if reborn then
				-- With its own cooldown on it: a hint you can't act on yet says how long.
				row.rebirth.spellID = rebirthID
				ns.modules.cooldowns.ApplyCooldown(row.rebirth)
			end
			local hintInnervate = cfg.innervateHint and innervateKnown and not dead and IsHealer(unit, groupHasRoles)
				and curve
			if hintInnervate then
				local ok, alpha = pcall(UnitPowerPercent, unit, MANA, false, curve)
				if ok then
					row.innervate:SetAlpha(alpha) -- secret is fine: the client applies it
					row.innervate:Show()
				else
					row.innervate:Hide()
				end
			else
				row.innervate:Hide()
			end
		end
		row:Show()
	end
	for i = #units + 1, #rows do
		rows[i]:Hide()
	end
	M.stats.rows = #units
	self.anchor:SetSize(RowWidth(cfg.size), math.max(cfg.size, #units * (cfg.size + 4) - 4))
end

function M:Init()
	local cfg = ns.ModuleConfig("party")
	-- Anchored by its top edge so it grows downwards as people join instead of shifting.
	self.anchor = ns.CreateAnchor("party", RowWidth(cfg.size), cfg.size, { "TOP", "CENTER", -320, 80 }, L["Party"], { fade = true })
	local function Refresh()
		if self.enabled then
			self:Refresh()
		end
	end
	local function Queue()
		if self.enabled then
			ns.Debounce("party", 0.1, Refresh)
		end
	end
	ns.On("GROUP_ROSTER_UPDATE", Queue)
	ns.Listen("FD_SPELLS_CHANGED", function()
		for _, row in ipairs(rows) do
			if row.hots then
				row.hots:SetSpells("hots", ns.AuraIDs(HOT_KEYS))
			end
		end
		Queue()
	end)
	ns.Listen("FD_ROLE_CHANGED", Queue)
	ns.Listen("FD_LOCK_CHANGED", Queue)
	-- Mana and deaths don't all raise events we can use; refresh twice a second
	-- while the panel is up. Solo it's hidden, and joining a group raises GROUP_ROSTER_UPDATE.
	C_Timer.NewTicker(0.5, function()
		if self.enabled and self.anchor:IsVisible() then
			Refresh()
		end
	end)
end

function M:Enable()
	self:Refresh()
end

function M:Disable()
	self.anchor:Hide()
end
