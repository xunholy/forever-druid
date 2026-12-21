-- Auras drawn by the game. In combat Forever closes auras to addons: listing them raises an error
-- and looking one up by spell returns nothing. What an addon can do is describe a row (whose auras,
-- which spells, what a button looks like) and hand it to the game's own aura container
-- (Blizzard_AuraContainer), which fills it in and out of combat.
--
-- The price is that the addon never learns what's showing, not even how many. So rows are centred
-- by anchoring the container's middle (the game sizes it to its contents), "is it missing?" is
-- answered by laying a real aura over a "missing" icon, and "is one of mine ticking?" by putting
-- the cue inside a button that only exists while the aura does.

local _, ns = ...
if not ns.supported then
	return
end

---------------------------------------------------------------------------
-- Which spell IDs count as a spell: containers match IDs, and every rank has its own
---------------------------------------------------------------------------

local RANKS = {
	rejuvenation = { 774, 1058, 1430, 2090, 2091, 3627, 8910, 9839, 9840, 9841, 25299 },
	regrowth = { 8936, 8938, 8939, 8940, 8941, 9750, 9856, 9857, 9858 },
	moonfire = { 8921, 8924, 8925, 8926, 8927, 8928, 8929, 9833, 9834, 9835 },
	insectSwarm = { 5570, 24974, 24975, 24976, 24977 },
	rake = { 1822, 1823, 1824, 9904 },
	rip = { 1079, 9492, 9493, 9752, 9894, 9896 },
	pounceBleed = { 9007, 9824, 9826 },
	faerieFire = { 770, 778, 9749, 9907 },
	faerieFireFeral = { 16857, 17390, 17391, 17392 },
	demoralizingRoar = { 99, 1735, 9490, 9747, 9898 },
	demoralizingShout = { 1160, 6190, 11554, 11555, 11556 },
	naturesGrasp = { 16689, 16810, 16811, 16812, 16813, 17329 },
	tigersFury = { 5217, 6793, 9845, 9846 },
	frenziedRegeneration = { 22842, 22895, 22896 },
	dash = { 1850, 9821 },
}

-- { [spellID] = true } for every rank of these catalogue keys, plus the rank you know. An ID the
-- client has under another name (Forever reusing one) is left out.
function ns.AuraIDs(keys)
	local ids = {}
	for _, key in ipairs(keys) do
		local name = ns.SpellName(key)
		local function Add(list, first)
			for i = first, #(list or {}) do
				local theirs = ns.GetSpellNameSafe(list[i])
				if not theirs or theirs == name then
					ids[list[i]] = true
				end
			end
		end
		Add(RANKS[key], 1)
		Add(ns.SPELLS[key] or ns.AURAS[key], 2)
		local known = ns.KnownSpell(key)
		if known then
			ids[known] = true
		end
	end
	return ids
end

---------------------------------------------------------------------------
-- Containers
---------------------------------------------------------------------------

ns.auraStats = { containers = 0, buttons = 0, failures = 0 }

local containers = {} -- { frame =, unit = }
local rows = {}

local function NewContainer(parent, unit)
	if not C_AddOns.IsAddOnLoaded("Blizzard_AuraContainer") then
		C_AddOns.LoadAddOn("Blizzard_AuraContainer")
	end
	local frame = CreateFrame("AuraContainer", nil, parent, "CustomAuraContainerTemplate")
	frame:SetUnit(unit)
	ns.auraStats.containers = ns.auraStats.containers + 1
	local entry = { frame = frame, unit = unit }
	containers[#containers + 1] = entry
	return frame, entry
end

-- A container follows its unit's aura changes by itself, but not "target" or "party1" becoming
-- someone else.
local function UnitChanged(prefix)
	for _, entry in ipairs(containers) do
		if entry.unit:sub(1, #prefix) == prefix then
			entry.frame:UpdateAllAuras()
		end
	end
end
ns.On("PLAYER_TARGET_CHANGED", function()
	UnitChanged("target")
end)
ns.On("GROUP_ROSTER_UPDATE", function()
	UnitChanged("party")
end)

local function Try(fn, ...)
	local ok, err = pcall(fn, ...)
	if not ok then
		ns.auraStats.failures = ns.auraStats.failures + 1
		ns.ReportError(err)
	end
	return ok
end

---------------------------------------------------------------------------
-- Rows
---------------------------------------------------------------------------

local Row = {}
Row.__index = Row

-- Runs once per button as the game makes it (ten at a time, sometimes mid-fight). Afterwards the
-- button can only be touched while auras aren't hidden, so everything is set up here.
local function DressButton(row, button, group)
	button:SetSize(row.size, row.size)
	button:EnableMouse(false) -- the HUD never catches clicks or hovers
	local parts = { button = button }
	ns.AddIconBorder(button, group.border, parts)
	local icon = button:CreateTexture(nil, "ARTWORK")
	icon:SetAllPoints()
	parts.icon = icon
	button:SetIcon(icon)
	local cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
	cooldown:SetAllPoints()
	cooldown:SetDrawEdge(false)
	cooldown:SetReverse(true)
	parts.cooldown = cooldown
	button:SetDurationCooldown(cooldown)
	local top = CreateFrame("Frame", nil, button) -- stack count above the timer's shading
	top:SetAllPoints()
	top:SetFrameLevel(cooldown:GetFrameLevel() + 1)
	local count = top:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
	count:SetPoint("BOTTOMRIGHT", -1, 1)
	button:SetApplicationCount(count, {})
	if row.pulse then
		button:AddAuraShownAnimation((ns.BuildPulse(button, row.size)))
	end
	ns.StyleIcon(parts)
	row.parts[#row.parts + 1] = parts
	ns.auraStats.buttons = ns.auraStats.buttons + 1
end

local function GroupLayout(row)
	return { elementWidth = row.size, elementHeight = row.size, elementSpacing = row.spacing, lineSpacing = row.spacing }
end

-- opts: unit, size, spacing, max, point = { SetPoint arguments }, pulse = flash as an aura appears,
-- groups = { { key =, filter =, border =, include = spell map, exclude = spell map }, ... }
function ns.CreateAuraRow(parent, opts)
	local row = setmetatable({ size = opts.size, spacing = opts.spacing or 0, max = opts.max or 8, groups = opts.groups,
		pulse = opts.pulse, parts = {} }, Row)
	Try(function()
		local frame, entry = NewContainer(parent, opts.unit)
		frame:SetPoint(unpack(opts.point))
		for _, group in ipairs(opts.groups) do
			frame:AddAuraGroup(group.key, group.filter, {
				maxFrameCount = row.max,
				sortMethod = AuraContainerSortMethod.AuraInstanceIDOnly, -- in the order they landed, so icons don't swap about
				candidateFilters = { includeSpellIDs = group.include, excludeSpellIDs = group.exclude },
				layout = GroupLayout(row),
				initializeFrame = function(button)
					DressButton(row, button, group)
				end,
			})
		end
		row.frame, row.entry = frame, entry
	end)
	rows[#rows + 1] = row
	return row
end

function Row:SetShown(shown)
	if self.frame then
		self.frame:SetShown(shown and true or false)
	end
end

function Row:SetUnit(unit)
	if self.frame and self.entry.unit ~= unit then
		self.entry.unit = unit
		self.frame:SetUnit(unit)
	end
end

-- Which spells a group shows; nil means no limit.
function Row:SetSpells(key, include, exclude)
	if self.frame then
		Try(self.frame.SetAuraGroupCandidateFilters, self.frame, key, { includeSpellIDs = include, excludeSpellIDs = exclude })
	end
end

-- Buttons already made can only be resized or restyled while auras aren't hidden.
function Row:Restyle()
	if ns.AurasHidden() then
		self.stale = true
		return
	end
	self.stale = nil
	for _, parts in ipairs(self.parts) do
		parts.button:SetSize(self.size, self.size)
		ns.StyleIcon(parts)
	end
end

function Row:Configure(size, spacing, max)
	if size == self.size and spacing == self.spacing and max == self.max then
		return
	end
	self.size, self.spacing, self.max = size, spacing, max
	if not self.frame then
		return
	end
	for _, group in ipairs(self.groups) do
		self.frame:SetAuraGroupLayout(group.key, GroupLayout(self))
		self.frame:SetAuraGroupMaxFrameCount(group.key, max)
	end
	self:Restyle()
end

function ns.RestyleAuraRows()
	for _, row in ipairs(rows) do
		Try(row.Restyle, row)
	end
end
ns.On("PLAYER_REGEN_ENABLED", function()
	ns.Debounce("auraRows", 0.5, function()
		for _, row in ipairs(rows) do
			if row.stale then
				Try(row.Restyle, row)
			end
		end
	end)
end)

---------------------------------------------------------------------------
-- Slots: one spot that exists only while one of the given spells is on the unit
---------------------------------------------------------------------------

-- opts: unit, filter, include, dress(button) = puts whatever you like on the button; without it
-- the button is an ordinary aura icon filling `parent`. Returns an object with SetSpells.
local Slot = {}
Slot.__index = Slot

function ns.CreateAuraSlot(parent, opts)
	local slot = setmetatable({ size = opts.size, spacing = 0, parts = {} }, Slot)
	Try(function()
		local frame = NewContainer(parent, opts.unit)
		frame:SetAllPoints(parent)
		frame:AddAuraSlot("aura", opts.filter, {
			candidateFilters = { includeSpellIDs = opts.include },
			initializeFrame = function(button)
				if opts.dress then
					button:EnableMouse(false)
					opts.dress(button)
				else
					DressButton(slot, button, opts)
				end
				button:SetPoint("CENTER", parent, "CENTER")
			end,
		})
		slot.frame = frame
	end)
	if not opts.dress then
		rows[#rows + 1] = slot
	end
	return slot
end

Slot.Restyle = Row.Restyle

function Slot:SetSpells(include)
	if self.frame then
		Try(self.frame.SetAuraSlotCandidateFilters, self.frame, "aura", { includeSpellIDs = include })
	end
end

function Slot:SetSize(size)
	if size ~= self.size then
		self.size = size
		self:Restyle()
	end
end
