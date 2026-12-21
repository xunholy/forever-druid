-- Player buffs and procs worth watching as a druid: Clearcasting, Tiger's Fury, Barkskin, Nature's
-- Grasp, Enrage, Frenzied Regeneration, Innervate, Dash, Nature's Swiftness. The game draws them
-- (Auras.lua), so ones gained mid-fight show too.

local _, ns = ...
if not ns.supported then
	return
end
local L = ns.L

local M = ns.RegisterModule("buffs", {})

M.TRACKED = { "clearcasting", "tigersFury", "berserk", "enrage", "frenziedRegeneration", "barkskin", "naturesGrasp",
	"naturesSwiftness", "innervate", "dash" }

local ROOM = 5 -- icons the row reserves width for; more than that spill evenly past both ends
local samples = {}
M.active = {} -- the samples on show while unlocked

-- Shown while unlocked so the row has something to arrange: Clearcasting, Tiger's Fury, Barkskin.
function M.SampleList()
	return { ns.SampleAura(16870, 15, 11), ns.SampleAura(5217, 6, 4), ns.SampleAura(22812, 15, 9) }
end

function M:Init()
	local cfg = ns.ModuleConfig("buffs")
	self.anchor = ns.CreateAnchor("buffs", cfg.size, cfg.size, { "CENTER", "CENTER", 0, -262 }, L["Buffs & procs"], { fade = true })
	self.row = ns.CreateAuraRow(self.anchor, {
		unit = "player", size = cfg.size, spacing = cfg.spacing, max = #M.TRACKED, point = { "CENTER", self.anchor, "CENTER" },
		groups = { { key = "buffs", filter = "HELPFUL", include = ns.AuraIDs(M.TRACKED) } },
	})
	ns.Listen("FD_SPELLS_CHANGED", function()
		self.row:SetSpells("buffs", ns.AuraIDs(M.TRACKED))
	end)
	ns.Listen("FD_LOCK_CHANGED", function()
		if self.enabled then
			self:Refresh()
		end
	end)
end

function M:Refresh()
	local cfg = ns.ModuleConfig("buffs")
	local previewing = ns.Previewing()
	M.active = previewing and M.SampleList() or {}
	self.anchor:SetSize(ROOM * cfg.size + (ROOM - 1) * cfg.spacing, cfg.size)
	self.row:Configure(cfg.size, cfg.spacing, #M.TRACKED)
	self.row:SetShown(not previewing)
	ns.DrawSamples(samples, self.anchor, M.active, cfg.size, cfg.spacing)
	self.anchor:Show()
end

function M:Enable()
	self:Refresh()
end

function M:Disable()
	self.anchor:Hide()
end
