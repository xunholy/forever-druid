-- Alerts above the HUD: Clearcasting and Nature's Grace the moment they trigger, and a warning
-- when you're losing aggro in Bear Form or a Growl doesn't take.
--
-- The game draws the procs (Auras.lua), since it doesn't tell addons about buffs gained in combat.
-- The warnings read UnitThreatSituation, which Forever does share; if it's ever hidden, or it isn't
-- certain which mob was taunted, they stay quiet.

local _, ns = ...
if not ns.supported then
	return
end
local L = ns.L

local M = ns.RegisterModule("alerts", {})

M.PROCS = { "clearcasting", "naturesGrace" }
local PROC_SPACING = 6

M.stats = { threatReadable = 0, threatSecret = 0, threatWarnings = 0, growls = 0, growlMisses = 0, growlUnknown = 0 }

local GROWL = 6795
local TAUNT_SECONDS = 3 -- how long the mob is held on you, whatever the threat table says
M.growlMissUntil = 0
local targetChanges = 0 -- counts PLAYER_TARGET_CHANGED, to notice a switch between the cast and the check

-- After a Growl: if the game says you still don't have the target, it probably missed (resisted).
-- Needs a readable spell ID and threat status; otherwise says nothing.
function M.CheckGrowl()
	local cfg = ns.ModuleConfig("alerts")
	if not cfg.growl then
		return
	end
	if M.growlAt ~= targetChanges then
		M.stats.growlUnknown = M.stats.growlUnknown + 1
		return -- it wasn't (or may not have been) your target that you taunted
	end
	local ok, status = pcall(UnitThreatSituation, "player", "target")
	if not ok or ns.IsSecret(status) or type(status) ~= "number" then
		M.stats.growlUnknown = M.stats.growlUnknown + 1
		return
	end
	-- 0 or 1: the mob is on someone else. 2 is normal right after a Growl (your threat now
	-- equals the top holder's), so it isn't a miss.
	if status < 2 then
		M.stats.growlMisses = M.stats.growlMisses + 1
		M.growlMissUntil = GetTime() + 2.5
	end
end

-- Whether a Growl cast now goes to your target. FD Growl taunts the mob under your mouse first, so
-- with another enemy there the threat on your target says nothing about it.
local function GrowlsTarget()
	if ns.SafeReadable(UnitExists, "target") ~= true or ns.SafeReadable(UnitCanAttack, "player", "target") ~= true then
		return false
	end
	return ns.SafeReadable(UnitExists, "mouseover") ~= true or ns.SafeReadable(UnitCanAttack, "player", "mouseover") ~= true
		or ns.SafeReadable(UnitIsUnit, "mouseover", "target") == true
end

local banner
local samples = {}

local function PlayAlertSound()
	if ns.ModuleConfig("alerts").sound then
		pcall(PlaySound, SOUNDKIT.ALARM_CLOCK_WARNING_3, "Master")
	end
end

---------------------------------------------------------------------------
-- Threat (Bear Form)
---------------------------------------------------------------------------

-- Threat status: 3 = securely tanking, 2 = tanking but someone is about to pull it off you,
-- 0/1 = it's on someone else. Warn on 2, and on 0/1 only right after you held it (losing it),
-- not for mobs another tank is meant to hold.
function M.LosingAggro()
	local cfg = ns.ModuleConfig("alerts")
	if not cfg.threat or ns.form ~= "bear" or not ns.InCombat() then
		return false
	end
	if not ns.SafeReadable(UnitExists, "target") or ns.SafeReadable(UnitCanAttack, "player", "target") ~= true then
		return false
	end
	if not cfg.threatSolo and not ns.SafeReadable(IsInGroup) then
		return false
	end
	local ok, status = pcall(UnitThreatSituation, "player", "target")
	if not ok or ns.IsSecret(status) then
		M.stats.threatSecret = M.stats.threatSecret + 1
		return false
	end
	M.stats.threatReadable = M.stats.threatReadable + 1
	if type(status) ~= "number" then
		return false
	end
	local now = GetTime()
	if status == 3 then
		M.lastSecure = now
		return false
	end
	if status == 2 then
		-- Right after a Growl this only means the taunt is doing its job.
		return not (M.lastGrowl and now - M.lastGrowl < TAUNT_SECONDS)
	end
	return M.lastSecure ~= nil and now - M.lastSecure < 5
end

function M.ResetThreat()
	M.lastSecure = nil
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------

function M:Init()
	local cfg = ns.ModuleConfig("alerts")
	self.anchor = ns.CreateAnchor("alerts", cfg.size, cfg.size, { "CENTER", "CENTER", 0, -92 }, L["Alerts"], { fade = false })

	banner = self.anchor:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	banner:SetPoint("BOTTOM", self.anchor, "TOP", 0, 4)
	banner:SetTextColor(1, 0.25, 0.15)
	banner:Hide()

	self.row = ns.CreateAuraRow(self.anchor, {
		unit = "player", size = cfg.size, spacing = PROC_SPACING, max = #M.PROCS, point = { "CENTER", self.anchor, "CENTER" },
		pulse = true, groups = { { key = "procs", filter = "HELPFUL", include = ns.AuraIDs(M.PROCS) } },
	})
	ns.Listen("FD_LOCK_CHANGED", function()
		if self.enabled then
			self:Refresh()
		end
	end)
	ns.On("PLAYER_REGEN_ENABLED", function()
		if self.enabled then
			self:Refresh()
		end
	end)
	-- Polled, because threat doesn't always raise an event we may read. Only while there's something
	-- to watch: a banner to clear, a Growl just cast, or tanking.
	C_Timer.NewTicker(0.25, function()
		if self.enabled and (banner:IsShown() or GetTime() < M.growlMissUntil
			or (ns.form == "bear" and ns.InCombat()) or ns.Previewing()) then
			local ok, err = pcall(self.Refresh, self)
			if not ok then
				ns.ReportError(err)
			end
		end
	end)
	ns.On("PLAYER_TARGET_CHANGED", function()
		M.lastSecure = nil
		targetChanges = targetChanges + 1
	end)
	ns.OnUnit("UNIT_SPELLCAST_SUCCEEDED", "player", function(_, _, _, spellID)
		if not self.enabled or ns.IsSecret(spellID) or type(spellID) ~= "number" then
			return
		end
		local name = ns.SafeReadable(C_Spell.GetSpellName, spellID)
		if spellID == GROWL or (name and name == ns.SpellName("growl")) then
			M.stats.growls = M.stats.growls + 1
			M.lastGrowl = GetTime()
			M.growlAt = GrowlsTarget() and targetChanges or nil
			C_Timer.After(0.6, M.CheckGrowl) -- give the taunt a moment to land
		end
	end)
end

function M:Refresh()
	local cfg = ns.ModuleConfig("alerts")
	local previewing = ns.Previewing()
	self.anchor:SetSize(#M.PROCS * cfg.size + PROC_SPACING, cfg.size)
	self.row:Configure(cfg.size, PROC_SPACING, #M.PROCS)
	self.row:SetShown(cfg.procs and not previewing)
	ns.DrawSamples(samples, self.anchor, previewing and { ns.SampleAura(16870, 15, 9) } or {}, cfg.size, PROC_SPACING)

	local growlMissed = GetTime() < M.growlMissUntil
	local losing = ns.Previewing() or M.LosingAggro()
	if (losing or growlMissed) and not banner:IsShown() and not ns.Previewing() then
		if losing then
			M.stats.threatWarnings = M.stats.threatWarnings + 1
		end
		PlayAlertSound()
	end
	banner:SetText(growlMissed and L["Growl missed - taunt again!"] or L["Losing aggro!"])
	banner:SetShown((losing or growlMissed) and true or false)
	self.anchor:Show()
end

function M:Enable()
	self:Refresh()
end

function M:Disable()
	self.anchor:Hide()
end
