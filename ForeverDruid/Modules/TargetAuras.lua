-- "My effects on target": your DoTs on an enemy or your HoTs on a friend, big and next to the HUD,
-- with two helpers beside them:
--   * the debuffs your role keeps up (Faerie Fire, Demoralizing Roar...), each in a fixed spot on
--     the left: its timer while it's on, a dimmed red-framed icon while it isn't
--   * "Let it bleed": a bleed or DoT of yours is ticking on something nearly dead
--
-- All three work in combat because the game answers the questions (see Auras.lua). A debuff's real
-- icon is drawn over the "missing" one, so the missing one is only seen when nothing covers it.

local _, ns = ...
if not ns.supported then
	return
end
local L = ns.L

local M = ns.RegisterModule("targetauras", {})
M.stats = { bleedChecks = 0, watchShown = 0 }

local ROOM = 6 -- icons the row reserves width for
local HARM_BORDER, HELP_BORDER = { 0.6, 0.1, 0.1, 0.9 }, { 0.1, 0.6, 0.2, 0.9 }
local MISSING_BORDER = { 0.9, 0.1, 0.1, 1 }
local DOT_SPELLS = { "rake", "rip", "pounceBleed", "lacerate", "moonfire", "insectSwarm" }

---------------------------------------------------------------------------
-- Debuffs to keep up
---------------------------------------------------------------------------

-- keys: spells that do the job. mine: only your own counts (someone else's Moonfire isn't yours).
local WATCH = {
	faerieFire = { keys = { "faerieFire", "faerieFireFeral" } },
	demoralizingRoar = { keys = { "demoralizingRoar", "demoralizingShout" } }, -- a warrior's shout counts
	moonfire = { keys = { "moonfire" }, mine = true },
	insectSwarm = { keys = { "insectSwarm" }, mine = true },
}

local function FaerieKey()
	if (ns.form == "cat" or ns.form == "bear") and ns.IsCastable("faerieFireFeral") then
		return "faerieFireFeral"
	end
	return "faerieFire"
end

-- The WATCH entries your current role should keep on an enemy, in order.
function M.WantedDebuffs(role)
	local wanted = {}
	local function Want(key, castKey)
		if ns.IsCastable(castKey or key) then
			wanted[#wanted + 1] = key
		end
	end
	if role == "bear" then
		Want("demoralizingRoar")
	end
	if role == "bear" or role == "cat" or role == "feral" or role == "balance" then
		Want("faerieFire", FaerieKey())
	end
	if role == "balance" then
		Want("moonfire")
		Want("insectSwarm")
	end
	return wanted
end

local cells = {} -- WATCH key -> { frame =, slot =, missing = }
M.cells = cells

local function CellFor(key)
	local cell = cells[key]
	if not cell then
		local size = ns.ModuleConfig("targetauras").size
		local missing = ns.CreateIcon(M.anchor, size, { borderColor = MISSING_BORDER })
		missing.icon:SetDesaturated(true)
		missing.icon:SetAlpha(0.6)
		local watch = WATCH[key]
		cell = { frame = missing, slot = ns.CreateAuraSlot(missing, { unit = "target", size = size, border = HARM_BORDER,
			filter = watch.mine and "HARMFUL|PLAYER" or "HARMFUL", include = ns.AuraIDs(watch.keys) }) }
		cells[key] = cell
	end
	return cell
end

local function OnEnemy()
	return ns.SafeReadable(UnitCanAttack, "player", "target") == true and ns.SafeReadable(UnitIsDead, "target") ~= true
end

function M:UpdateWatch()
	local cfg = ns.ModuleConfig("targetauras")
	local previewing = ns.Previewing()
	local wanted = previewing and { "faerieFire" } or (cfg.warnMissing and M.WantedDebuffs(ns.role)) or {}
	local show = previewing or (#wanted > 0 and ns.InCombat() and OnEnemy())
	local at = {}
	for i, key in ipairs(wanted) do
		at[key] = show and i or nil
	end
	for key in pairs(WATCH) do
		local i = at[key]
		if i then
			local frame = CellFor(key).frame
			frame:SetSize(cfg.size, cfg.size)
			cells[key].slot:SetSize(cfg.size)
			frame:ClearAllPoints()
			frame:SetPoint("RIGHT", self.anchor, "LEFT", -6 - (i - 1) * (cfg.size + cfg.spacing), 0)
			local castKey = key == "faerieFire" and FaerieKey() or key
			frame.icon:SetTexture(ns.SpellIcon(ns.KnownSpell(castKey) or ns.SPELLS[castKey][2]))
			frame:Show()
			M.stats.watchShown = M.stats.watchShown + 1
		elseif cells[key] then
			cells[key].frame:Hide()
		end
	end
end

-- What a watched debuff's own spot shows doesn't belong in the row as well.
local function RowExcludes()
	local keys = {}
	if ns.ModuleConfig("targetauras").warnMissing then
		for _, key in ipairs(M.WantedDebuffs(ns.role)) do
			for _, spell in ipairs(WATCH[key].keys) do
				keys[#keys + 1] = spell
			end
		end
	end
	return ns.AuraIDs(keys), table.concat(keys, ",")
end

---------------------------------------------------------------------------
-- "Let it bleed": two conditions, both answered by the game. The cue sits inside a slot that only
-- exists while one of your bleeds or DoTs is on the target, inside a frame whose visibility comes
-- from a curve on the target's hidden health.
---------------------------------------------------------------------------

local bleedCurve, bleedCurveFor

local function BleedCurve(threshold)
	if bleedCurve and bleedCurveFor == threshold then
		return bleedCurve
	end
	-- Fully shown at or under the threshold, gone a few percent above it.
	local curve = ns.Curve(0, 1, threshold, 1, math.min(threshold + 0.03, 1), 0, 1, 0)
	if curve then
		bleedCurve, bleedCurveFor = curve, threshold
	end
	return curve
end

local function DressCue(parent)
	parent:SetSize(180, 20)
	local icon = parent:CreateTexture(nil, "ARTWORK")
	icon:SetSize(18, 18)
	icon:SetPoint("LEFT")
	icon:SetTexture(ns.SpellIcon(1079))
	icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	local text = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	text:SetPoint("LEFT", icon, "RIGHT", 4, 0)
	text:SetTextColor(1, 0.35, 0.25)
	text:SetText(L["Let it bleed - next target"])
end

function M:UpdateBleedCue()
	local cfg = ns.ModuleConfig("targetauras")
	local previewing = ns.Previewing()
	self.cueSample:SetShown(previewing and true or false)
	local curve = not previewing and cfg.letItBleed and OnEnemy() and BleedCurve(cfg.bleedThreshold or 0.2)
	if not curve then
		self.cue:Hide()
		return
	end
	M.stats.bleedChecks = M.stats.bleedChecks + 1
	local ok, alpha = pcall(UnitHealthPercent, "target", false, curve)
	if ok then
		self.cue:SetAlpha(alpha) -- secret is fine: the client applies it
		self.cue:Show()
	else
		self.cue:Hide()
	end
end

---------------------------------------------------------------------------
-- The module
---------------------------------------------------------------------------

local samples = {}

-- Shown while unlocked: Rake, Rip and Moonfire with timers, plus a 3-stack.
function M.SampleList()
	return { ns.SampleAura(1822, 9, 6), ns.SampleAura(1079, 12, 10), ns.SampleAura(8921, 12, 3, 3) }
end

function M:Init()
	local cfg = ns.ModuleConfig("targetauras")
	self.anchor = ns.CreateAnchor("targetauras", cfg.size, cfg.size, { "CENTER", "CENTER", 0, -140 }, L["My effects on target"], { fade = true })
	-- Your debuffs are only ever on enemies and your buffs on friends, so both groups can stay on.
	self.row = ns.CreateAuraRow(self.anchor, {
		unit = "target", size = cfg.size, spacing = cfg.spacing, max = cfg.max, point = { "CENTER", self.anchor, "CENTER" },
		groups = {
			{ key = "harmful", filter = "HARMFUL|PLAYER", border = HARM_BORDER },
			{ key = "helpful", filter = "HELPFUL|PLAYER", border = HELP_BORDER },
		},
	})

	local cue = CreateFrame("Frame", nil, self.anchor)
	cue:SetSize(180, 20)
	cue:SetPoint("BOTTOM", self.anchor, "TOP", 0, 4)
	cue:Hide()
	self.cue = cue
	self.cueSlot = ns.CreateAuraSlot(cue, { unit = "target", filter = "HARMFUL|PLAYER", include = ns.AuraIDs(DOT_SPELLS), dress = DressCue })
	local sample = CreateFrame("Frame", nil, self.anchor)
	sample:SetPoint("BOTTOM", self.anchor, "TOP", 0, 4)
	DressCue(sample)
	sample:Hide()
	self.cueSample = sample

	local function Refresh()
		if self.enabled then
			self:Refresh()
		end
	end
	local function Queue()
		if self.enabled then
			ns.Debounce("targetauras", 0.05, Refresh)
		end
	end
	ns.On("PLAYER_TARGET_CHANGED", Queue)
	ns.On("PLAYER_REGEN_DISABLED", Refresh)
	ns.On("PLAYER_REGEN_ENABLED", Queue)
	ns.OnUnit("UNIT_FLAGS", "target", Queue) -- it died, or turned on you
	ns.OnUnit("UNIT_HEALTH", "target", function()
		if self.enabled then
			self:UpdateBleedCue()
		end
	end)
	ns.Listen("FD_LOCK_CHANGED", Queue)
	ns.Listen("FD_ROLE_CHANGED", Queue)
	ns.Listen("FD_FORM_CHANGED", Queue)
	ns.Listen("FD_SPELLS_CHANGED", function()
		self.excluded = nil
		self.cueSlot:SetSpells(ns.AuraIDs(DOT_SPELLS))
		for key, cell in pairs(cells) do
			cell.slot:SetSpells(ns.AuraIDs(WATCH[key].keys))
		end
		Queue()
	end)
end

function M:Refresh()
	local cfg = ns.ModuleConfig("targetauras")
	local previewing = ns.Previewing()
	local room = math.min(cfg.max, ROOM)
	self.anchor:SetSize(room * cfg.size + (room - 1) * cfg.spacing, cfg.size)
	self.row:Configure(cfg.size, cfg.spacing, cfg.max)
	local exclude, signature = RowExcludes()
	if self.excluded ~= signature then
		self.excluded = signature
		self.row:SetSpells("harmful", nil, exclude)
	end
	self.row:SetShown(not previewing)
	local list = previewing and M.SampleList() or {}
	M.stats.samples = #list
	ns.DrawSamples(samples, self.anchor, list, cfg.size, cfg.spacing, HARM_BORDER)
	self:UpdateWatch()
	self:UpdateBleedCue()
	self.anchor:Show()
end

function M:Enable()
	self:Refresh()
end

function M:Disable()
	self.anchor:Hide()
end
