section("Gear Advisor: independent Forever examples and recommendation safety")
local W, ns = fresh(function(w)
	w.state.level, w.state.form = 60, 2
	w.state.talents = { { spell = 16934, rank = 5 }, { spell = 16958, rank = 2 },
		{ spell = 1328617, rank = 1 }, { spell = 407995, rank = 1 }, { spell = 16929, rank = 3 }, { spell = 17003, rank = 5 } }
end)
login(W)
local G = ns.gear
local function Item(id, slot, raw, enchant)
	local link = ("|Hitem:%d:%s:::::0|h[Item %d]|h"):format(id, enchant or "", id)
	W.itemSlots[link], W.itemStats[link], W.itemIDs[link] = "INVTYPE_" .. slot, raw, id
	return link
end
local function Near(a, b)
	return a and math.abs(a - b) < 1e-6
end
local function Swap(link, index, profile)
	local item, s = G.Item(link), G.Snapshot()
	local swap = G.Swaps(item, s.links)[index or 1]
	return G.Evaluate(s, item, swap, profile or "bear")
end

local function Equip(slot, link)
	W.equipped[slot] = link
	W.Fire("PLAYER_EQUIPMENT_CHANGED", slot)
end

local function Includes(rows, id)
	for _, row in ipairs(rows) do if row.id == id then return row end end
end
local function Baseline(role)
	local s = G.Snapshot()
	return G.Metrics(s, G.Project(s, G.Empty(), G.Empty(), G.OffsetFor(role)), role)
end
W.Slash("gear bear")
Equip(16, Item(18531, "2HWEAPON", { RESISTANCE0_NAME = 240, ITEM_MOD_EXTRA_ARMOR_SHORT = 240 }))
check(G.Item(W.equipped[16]).raw.armor == 0, "Unyielding Maul bonus armor counted once")
-- Independent inputs from assets/database/db.json, with the enemy AP coefficients
-- from sim/core/attack.go and constants.go. The harness armor constant is 6300.
local e, m = G.Encounter("bear"), Baseline("bear")
local mean = 5085.15 * (1 + 0.116 / 2 + 337.47 * 0.00143 / 1.05)
local high = 5085.15 * (1 + 0.116 + 337.47 * 0.00143 / 1.05)
local share = 6300 / (12000 + 6300)
check(math.abs(e.hit - mean) < 0.00001 and math.abs(e.peak - high) < 0.00001, "raid preset includes AP and spread")
check(Near(m.avoid, 43.4) and Near(m.risk, 0) and Near(m.crush, 15), "miss and dodge use the attacker level")
check(math.abs(m.physical - mean * share * (1 - 0.434 + 0.075) / 3) < 0.00001, "DTPS uses average landed outcomes")
check(math.abs(m.burst - 2 * high * share * 1.5) < 0.00001, "two-hit margin uses the largest normal swing")
check(m.rageTPS > 0 and m.tps > m.rageTPS, "Blood Frenzy contributes talent rage threat")
check(Baseline("dungeon").crush == 0, "a two-level gap cannot crush in the dungeon model")
W.Slash("gear encounter onyxia")
check(Near(G.Encounter("bear").hit, 7042.46334) and G.Encounter("bear").mob == "dragonkin", "Onyxia swing and creature")
W.Slash("gear scenario hit=2300 crush=0")
check(G.Encounter("bear").peak == 2300 and Baseline("bear").crush == 0, "custom swing replaces preset range")
W.Slash("gear scenario peak=2800")
check(G.Encounter("bear").peak == 2800, "separate custom burst ceiling")
W.Slash("gear encounter umbrinoth")
check(Near(G.Encounter("bear").hit, 5954.22742) and G.Encounter("bear").mob == "demon", "Umbrinoth tuned swing")
local mark = Item(23206, "TRINKET", {})
local d = Swap(mark)
check(d.versusAP == 150 and d.bear == 0 and d.after.bear == G.Snapshot().ap and d.model.tps > d.beforeModel.tps,
	"Mark of the Champion changes demon threat without changing permanent AP")
local withMark = d.model.tps
Equip(13, mark)
check(Near(Baseline("bear").tps, withMark), "conditional gear has the same absolute TPS before and after equipping")
local passive = Item(19406, "TRINKET", {})
check(Swap(passive).versusAP == -150, "removing a matching target bonus reverses the effect")
Equip(13)
W.Slash("gear encounter auto")
check(Swap(mark).status == "partial", "unknown creature cannot price conditional gear")
W.Slash("gear scenario mob=humanoid")
check(Swap(mark).status == "same", "no bonus versus humanoids")
W.Slash("gear scenario mob=undead")
check(Swap(mark).versusAP == 150, "bonus restored for undead")
W.Slash("gear scenario clear")

local chest = Item(280988, "CHEST", {})
local grovekeeper = G.Record(280988)
check(G.DecodeStats(grovekeeper.stats).skill == 1 and Swap(chest).skill == 1 and Near(Swap(chest).after.caps.hit, 7.8),
	"Grovekeeper Armor includes one Feral Combat skill in both sources")
check(Swap(Item(280016, "WAIST", { ITEM_MOD_FERAL_COMBAT_SKILL_SHORT = 1 })).skill == 1,
	"client Feral Combat skill is never added twice")
check(Swap(Item(13965, "TRINKET", {})).crit == 1 and Swap(Item(13968, "TRINKET", {}), 1, "balance").spellCrit == 1,
	"Blackhand's Breadth and Eye of the Beast retain distinct permanent crit types")
check(not G.Record(11863) and not G.Record(18392), "off-hand-only weapons cannot be ranked in the main hand")
local finger = Item(82001, "FINGER", { ITEM_MOD_STAMINA_SHORT = 8 })
Equip(11, finger)
Equip(12, Item(82002, "FINGER", { ITEM_MOD_STAMINA_SHORT = 2 }))
local swaps = G.Swaps(G.Item(finger), G.Snapshot().links, true)
check(#G.Swaps(G.Item(finger), G.Snapshot().links) == 0, "equipped ring tooltip does not assume a spare copy")
W.bags[0] = { finger }
check(#swaps == 1 and swaps[1].slot == 12 and G.Evaluate(G.Snapshot(), G.Item(finger), swaps[1], "bear").hp == 72
	and #G.Ranked(G.Snapshot(), "bear") == 1, "second copy of a ring can replace its weaker twin")
W.unique[82001] = true
check(#G.Ranked(G.Snapshot(), "bear") == 0, "an identical unique-equipped copy remains blocked")
W.unique[82001], W.bags[0] = nil, {}
Equip(1, Item(82003, "HEAD", {}))
Equip(10, Item(82004, "HAND", {}))
Equip(15, Item(82005, "CLOAK", {}))
Equip(16, Item(82006, "WEAPON", { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 50 }))
Equip(17, Item(82007, "HOLDABLE", {}))
Equip(18, Item(23198, "RELIC", {}))
local s = G.Snapshot()
local protection = Includes(G.EnchantList(s, "bear", 1, 1), 2545)
check(protection and protection.rank > 0 and Near(Swap(Item(82008, "HEAD", {}, 2545)).dodge, 1),
	"Arcanum of Protection grants exactly 1% Dodge")
check(Includes(G.EnchantList(s, "cat", 10, 1), 931) and not Includes(G.EnchantList(s, "bear", 15, 1), 2622)
	and Includes(G.EnchantList(s, "bear", 15, 2), 2622), "flat haste and phase-two Dodge enchant availability")
check(Includes(G.EnchantList(s, "healer", 17, 2), 7659) and not Includes(G.EnchantList(s, "healer", 16, 2), 7659)
	and #G.EnchantList(s, "bear", 18, 2) == 0, "focus enchants stay on the off hand and scopes never appear on idols")
local intellect = Swap(Item(82009, "NECK", { ITEM_MOD_INTELLECT_SHORT = 10 }), 1, "healer")
check(Near(intellect.mana, 165) and Near(intellect.spellCrit, 11 / 60), "Heart of the Wild affects both mana and spell crit")
W.sheet.hit = 16 -- spell modifier adds one point in the harness
W.Fire("COMBAT_RATING_UPDATE")
s = G.Snapshot()
local spellHit = Item(82010, "NECK", { ITEM_MOD_HIT_SPELL_RATING_SHORT = 10 })
local scale = '( Pawn: v1: "Caster": Class=Druid,HitRating=2,CritRating=1 )'
check(G.Pawn(s, "balance", scale) and Swap(spellHit, 1, "balance").ep == 0
	and Swap(spellHit, 1, "balance").status == "same", "no Balance EP or upgrade beyond the 17% spell threshold")
Equip(2, spellHit)
check(Swap(Item(82011, "NECK", { ITEM_MOD_INTELLECT_SHORT = 30 }), 1, "balance").status == "warn",
	"loss of spell hit cap warns before caster gains")
Equip(2)
W.sheet.hit = 7.8
W.Fire("COMBAT_RATING_UPDATE")
s = G.Snapshot()
check(G.Pawn(s, "balance", scale) and Swap(spellHit, 1, "balance").ep == 2, "caster scale reads spell-only Hit below cap")
check(not G.Pawn(s, "bear", '( Pawn: v1: "Bad": Class=Druid,Stamina=0,Stamina=9 )')
	and not G.Pawn(s, "bear", '( Pawn: v1: "Bad": Class=Druid,Stamina=9,,Armor=1 )'), "reject duplicate or empty Pawn fields")
check(not G.Measure(s, "bear", "dodge=70 crit=40") and not G.Measure(s, "bear", "uptime=90")
	and not G.Measure(s, "bear", "seconds=0"), "reject impossible observations before writing history")
W.Slash("gear check")
W.Fire("PLAYER_EQUIPMENT_CHANGED", 1)
W.Advance(1)
check(not G.Character().history, "a repeated equipment event cannot consume the pending verification")
Equip(5, chest)
W.Advance(1)
check(#G.Character().history == 1, "the next actual change completes verification")
for index = 1, 34 do G.Measure(G.Snapshot(), "bear", "tps=" .. index) end
check(#G.Character().history == 30 and G.Character().history[30].values.tps == 5, "only the newest 30 records survive")
W.Slash("gear history clear")
W.Slash("gear measure clear")
-- Exercise every role through the same UI and comparison entry points used by players.
local total = 0
for _, profile in ipairs(ns.GEAR_OFFSPECS) do
	if profile ~= "none" then
		W.Slash("gear " .. profile)
		W.Slash("gear priorities")
		W.Slash("gear model")
		local a = Swap(Item(82012, "NECK", { ITEM_MOD_AGILITY_SHORT = 2 }), 1, profile)
		if a.status and a.score == a.score and math.abs(a.score) < math.huge then total = total + 1 end
	end
end
check(total == 14, "all 14 roles produce finite scores and render their panels")
-- Run every slot, including twins. Ensure every returned alternative belongs
-- to the requested slot, era and faction and can actually replace these hands.
local catalogCount, complete, keys = 0, true, G.Empty()
for id, record in pairs(G.catalog) do
	catalogCount = catalogCount + 1
	local raw = G.DecodeStats(G.Record(id).stats)
	for key, value in pairs(raw) do
		if keys[key] == nil or type(value) ~= "number" then complete = false end
	end
	if record.slot == 16 and record.hand == 3 then complete = false end
end
check(complete and catalogCount == 2662, "catalogue fields and hand restrictions")
W.Slash("gear bear")
local source = G.Snapshot()
local sheet = {}
for k, x in pairs(source) do sheet[k] = x end
local valid, seen = true, 0
for faction, code in pairs({ Alliance = 1, Horde = 2 }) do
	sheet.faction = faction
	for _, slot in ipairs(G.slots) do
		local primary = slot == 12 and 11 or slot == 14 and 13 or slot
		local prior = math.huge
		local list = G.BestInSlot(sheet, "bear", slot, 2)
		for _, row in ipairs(list) do
			local rec = G.Record(row.id)
			if rec.variant or rec.slot ~= primary or rec.level > sheet.level or rec.phase > 2
					or (rec.faction ~= 0 and rec.faction ~= code) or row.rank > prior or row.rank ~= row.rank then valid = false end
			prior, seen = row.rank, seen + 1
		end
	end
end
check(valid and seen > 1000, "all slots, both factions, ranked and filtered (" .. seen .. " rows)")
W.Slash("gear scan")
check(ForeverDruidGearResults:IsShown(), "completed search opens its results")
W.Fire("BAG_UPDATE_DELAYED")
check(not ForeverDruidGearResults:IsShown(), "bag change dismisses obsolete recommendations")
W.Slash("gear bis")
W.state.statsSecret = true
W.Advance(1)
check(not G.Snapshot() and W.printed[#W.printed]:find("search stopped"), "a hidden sheet interrupts the catalogue scan")
W.state.statsSecret = false
W.Fire("UNIT_STATS", "player")
noErrors(W, "independent Forever validation")
