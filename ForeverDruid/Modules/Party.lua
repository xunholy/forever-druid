-- Party panel: one row per party member with your HoTs on them (Rejuvenation, Regrowth...) and
-- their timers, a Rebirth hint when one is dead, and an Innervate hint that fades in when a
-- healer runs low on mana.
--
-- HoTs come from C_UnitAuras.GetUnitAuras(unit, "HELPFUL|PLAYER") and go straight into widgets,
-- like the target row, so timers run even when the numbers are secret. The Innervate hint never
-- reads anyone's mana: a curve turns their mana percentage into the icon's alpha inside the
-- client (SetAlpha accepts the secret result). If the client hides a party member's auras
-- entirely, that row just shows the name; the probe counts it.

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
local HOT_KEYS = { "rejuvenation", "regrowth" }

M.stats = { queries = 0, failures = 0, secretEntries = 0, shown = 0, rows = 0 }
local rows = {}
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

-- Localized names of the HoTs, built on first use and again when the spellbook changes.
local hotNames
local function HotNames()
	if not hotNames then
		hotNames = {}
		for _, key in ipairs(HOT_KEYS) do
			local name = ns.SpellName(key)
			if name then
				hotNames[name] = true
			end
		end
	end
	return hotNames
end
ns.Listen("FD_SPELLS_CHANGED", function()
	hotNames = nil
end)

-- The party panel and the heal frames both redraw several times a second and both want the same
-- list, so one answer per unit is kept until that unit's auras change (or HOT_RECHECK seconds pass,
-- for changes that reach us without an event, such as a member going out of range).
local HOT_RECHECK = 1
local hotCache, hotCachedAt = {}, {}
for _, unit in ipairs(UNITS) do
	ns.OnUnit("UNIT_AURA", unit, function()
		hotCache[unit] = nil
	end)
end
ns.On("GROUP_ROSTER_UPDATE", function()
	wipe(hotCache) -- party1 may now be someone else
end)

local function ReadHots(unit)
	local out = {}
	M.stats.queries = M.stats.queries + 1
	-- Ask for all of your buffs, then keep the HoTs: Mark of the Wild and Thorns would otherwise
	-- crowd them out of a short list.
	local ok, list = pcall(C_UnitAuras.GetUnitAuras, unit, "HELPFUL|PLAYER", 40)
	if not ok or ns.IsSecret(list) or type(list) ~= "table" then
		M.stats.failures = M.stats.failures + 1
		return out
	end
	local names = HotNames()
	for _, aura in ipairs(list) do
		if #out >= MAX_HOTS then
			break
		end
		if ns.IsSecret(aura) then
			M.stats.secretEntries = M.stats.secretEntries + 1
		else
			local name = aura.name
			if ns.IsSecret(name) then
				-- Can't tell what it is in combat: show it rather than hide a HoT.
				M.stats.secretEntries = M.stats.secretEntries + 1
				out[#out + 1] = aura
			elseif name and names[name] then
				out[#out + 1] = aura
			end
		end
	end
	return out
end

-- Your HoTs on a unit (AuraData tables, fields possibly secret), capped at MAX_HOTS. The list is
-- shared: read it, don't change it.
function M.HotsOn(unit)
	local now = GetTime()
	local list = hotCache[unit]
	if not list or now - hotCachedAt[unit] >= HOT_RECHECK then
		list = ReadHots(unit)
		hotCache[unit], hotCachedAt[unit] = list, now
	end
	return list
end

-- Draws one HoT on an icon. Texture and timer take the (possibly secret) fields as they are.
local function DrawHot(icon, aura)
	icon.icon:SetTexture(aura.icon)
	icon.cooldown:SetCooldownFromExpirationTime(aura.expirationTime, aura.duration)
end
function M.ApplyHot(icon, aura)
	return (pcall(DrawHot, icon, aura))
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
	row.hots = {}
	for i = 1, MAX_HOTS do
		local icon = ns.CreateIcon(row, cfg.size, { reverse = true, count = true, borderColor = { 0.1, 0.6, 0.2, 0.9 } })
		icon:Hide()
		row.hots[i] = icon
	end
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
	for i, icon in ipairs(row.hots) do
		icon:SetSize(size, size)
		icon:ClearAllPoints()
		icon:SetPoint("LEFT", row, "LEFT", NAME_WIDTH + (i - 1) * (size + 2), 0)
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

local function FillSample(row, i)
	row.name:SetText(({ "Tank", "Healer", "Rogue" })[i] or "Party")
	local hot = row.hots[1]
	hot.icon:SetTexture(ns.SpellIcon(774))
	hot.cooldown:SetCooldown(GetTime() - 3, 12)
	hot:Show()
	for k = 2, MAX_HOTS do
		row.hots[k]:Hide()
	end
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
	local rebirthKnown = ns.IsCastable("rebirth")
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
			local hots = M.HotsOn(unit)
			for k = 1, MAX_HOTS do
				local icon, aura = row.hots[k], hots[k]
				if aura then
					icon:SetShown(M.ApplyHot(icon, aura))
				else
					icon:Hide()
				end
			end
			local dead = ns.SafeReadable(UnitIsDeadOrGhost, unit) == true
			-- You can't Rebirth yourself.
			row.rebirth:SetShown(cfg.rebirthHint and rebirthKnown and dead and unit ~= "player" or false)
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
	for _, unit in ipairs(UNITS) do
		ns.OnUnit("UNIT_AURA", unit, Queue)
	end
	ns.On("GROUP_ROSTER_UPDATE", Queue)
	ns.Listen("FD_ROLE_CHANGED", Queue)
	ns.Listen("FD_LOCK_CHANGED", Queue)
	-- Mana, deaths and expiring HoTs don't all raise events we can use; refresh twice a second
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
