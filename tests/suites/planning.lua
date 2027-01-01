section("Gear Advisor: Forever planning, combat estimates and calibration")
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
local function Text(link)
	local parts = {}
	for _, line in ipairs(W.ShowItemTooltip(link)) do
		parts[#parts + 1] = line.text
	end
	return table.concat(parts, " / ")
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
W.Slash("gear bear")
Equip(16, Item(18531, "2HWEAPON", {}))
local s = G.Snapshot()
check(Near(s.weapon, 53.0906) and G.Record(18531).source:find("Dire Maul"), "Forever weapon DPS and origin")
check(s.ranks.ferocity == 5 and s.ranks.bloodFrenzy == 2 and G.Export(s):find('"talents":"-5', 1, true),
	"active Forever trees exported in simulator order")
local n = 0
for id in pairs(G.catalog) do
	local r = G.Record(id)
	if r.name and r.phase and r.dps and r.source and r.level and r.slot then n = n + 1 end
end
check(n == 2662 and G.DecodeStats("mp5=5").mp5 == 5, "entire pinned item table decodes, including MP5")
local stats = Item(80000, "CHEST", { ITEM_MOD_STAMINA_SHORT = 4, ITEM_MOD_FERAL_ATTACK_POWER_SHORT = 12 })
local d = Swap(stats)
check(d.model.tps > 0 and d.model.lacerate > 0 and d.model.bite > 0 and d.model.maul > d.model.white
	and d.model.ttd > d.beforeModel.ttd and d.model.crush == 15 and d.model.risk == 0, "bear abilities, crit, crush and survival")
local m = d.model
check(Near(m.tps, m.whiteTPS + m.maulTPS + m.swipeTPS + m.biteTPS + m.lacerateTPS + m.rageTPS), "threat attribution totals")
W.Slash("gear priorities")
check(table.concat(ForeverDruidGearResults.rows, " "):find("Usable Hit +0.20%", 1, true), "stat priorities show effective increments")
check(d.bear == 12 and d.cat == 12 and d.components.threat > 0 and d.components.cat > 0, "feral AP affects both forms")
W.Slash("gear encounter onyxia")
W.Slash("gear scenario magic=1000 targets=2 school=fire duration=120")
local ward = Item(80008, "CHEST", { RESISTANCE2_NAME = 40 })
d = Swap(ward)
check(d.model.magic < 1000 and d.model.magicEH > d.beforeModel.magicEH and d.model.margin > d.beforeModel.margin,
	"resistances reduce the magic share and improve burst margin")
check(not G.Fields("targets=1.5", G.scenarioLimits) and not G.Fields("school=hp", G.scenarioLimits)
	and not G.Fields("swing=0", G.scenarioLimits) and not G.Fields("hit=3 hit=2", G.floorLimits), "invalid scenarios fail closed")
W.Slash("gear encounter auto")
check(G.Encounter("bear").duration == 180 and G.Encounter("dungeon").targets == 4, "reset restores automatic encounter")
Equip(7, Item(273896, "LEGS", {}))
local gloves = Item(273897, "HAND", {})
d = Swap(gloves)
check(d.defense == 7 and #d.notes == 1 and Text(gloves):find("Grovekeeper"), "second Grovekeeper piece activates Defense")
Equip(10, gloves)
d = Swap(Item(80009, "HAND", { ITEM_MOD_STAMINA_SHORT = 30 }))
check(d.status == "warn" and d.after.defense == 433, "losing a set threshold breaks crit protection")
Equip(10)
Equip(7)
local use = Item(13966, "TRINKET", {})
W.Slash("gear minimum hp=1010")
d = Swap(use)
check(d.status == "warn" and d.hp == 0 and Near(d.effects.health, 620 / 12), "temporary health cannot satisfy minimum HP")
W.Slash("gear minimum clear")
check(Swap(Item(17774, "TRINKET", {})).effects.agi > 0 and Swap(Item(19406, "TRINKET", {})).status ~= "partial",
	"known passive and proc trinkets")
check(Swap(Item(11810, "TRINKET", {})).effects.reduction > 0 and Near(Swap(Item(11815, "TRINKET", {})).effects.extra, 1 / 102)
	and Swap(Item(13965, "TRINKET", {})).status == "prefer", "known damage reduction, extra swings and on-use mark")
check(G.Measure(G.Snapshot(), "bear", "proc=21970 uptime=25") and Near(Swap(Item(17774, "TRINKET", {})).effects.agi, 5.25),
	"local matching aura uptime overrides the renewal estimate")
W.Slash("gear measure clear")
local defensive = Item(80001, "HEAD", { ITEM_MOD_HIT_RATING_SHORT = 10, ITEM_MOD_STAMINA_SHORT = 2 })
local power = Item(80002, "HEAD", { ITEM_MOD_HIT_RATING_SHORT = 10, ITEM_MOD_ATTACK_POWER_SHORT = 90 })
local helm = Item(80003, "HEAD", { ITEM_MOD_STAMINA_SHORT = 20 })
local belt = Item(80004, "WAIST", { ITEM_MOD_HIT_RATING_SHORT = 10 })
W.sheet.hit = 8
Equip(1, defensive)
s = G.Snapshot()
check(Swap(power).status == "keep" and Swap(power, 1, "threat").status == "prefer", "different priorities can reverse a trade-off")
check(Swap(helm).status == "warn" and Swap(belt).useHit == 0, "independent swaps lose the cap or waste hit")
W.bags[0] = { helm, belt }
W.Slash("gear minimum hp=1100 hit=8")
local plan = G.Optimize(s, "bear")
check(plan.exact and plan.best and plan.best.gear[1].id == 80003 and plan.best.gear[6].id == 80004
	and plan.best.d.after.hit == 8 and #plan.best.d.changes == 2, "optimizer combines complementary swaps before enforcing caps")
W.Slash("gear minimum hit=99")
check(not G.Optimize(s, "bear").best and not next(G.Floors("cat")), "impossible minimum has no result and is role local")
W.Slash("gear minimum clear")
local a = Item(80005, "FINGER", { ITEM_MOD_STAMINA_SHORT = 14 })
local b = Item(80006, "FINGER", { ITEM_MOD_STAMINA_SHORT = 10 })
W.bags[0], W.limits = { a, b }, { [80005] = 91, [80006] = 91 }
plan = G.Optimize(s, "bear")
check(plan.best.n == 1 and plan.best.d.hp == 168, "unique-equipped groups across twin slots")
W.bags[0], W.limits = { b }, nil
check(G.Optimize(s, "bear").best.n == 1, "never reuse one physical ring")
local mace = Item(80010, "WEAPON", { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 40 })
local book = Item(80011, "HOLDABLE", { ITEM_MOD_STAMINA_SHORT = 22 })
W.bags[0] = { mace, book }
plan = G.Optimize(s, "bear")
check(plan.best.n == 2 and plan.best.gear[16].id == 80010 and plan.best.gear[17].id == 80011,
	"considers replacing a staff with both a weapon and a focus")
local pool = {}
for j, loc in ipairs({ "NECK", "SHOULDER", "CHEST", "LEGS" }) do
	for k = 1, 8 do pool[#pool + 1] = Item(81000 + j * 10 + k, loc, { ITEM_MOD_STAMINA_SHORT = k }) end
end
W.bags[0], W.bags[1] = {}, {}
for k, link in ipairs(pool) do W.bags[math.floor((k - 1) / 16)][(k - 1) % 16 + 1] = link end
plan = G.Optimize(s, "bear")
check(not plan.exact and plan.best.n == 4 and plan.best.d.hp == 384, "larger inventories use bounded search")
W.bags[0], W.bags[1] = { stats }, nil
local list = G.BestInSlot(s, "bear", 1, 1)
check(#list > 1 and list[1].rank >= list[2].rank and G.Record(list[1].id).phase == 1, "phase-filtered ranked alternatives")
check(#G.EnchantList(s, "bear", 1, 1) > 0, "ranks matching enchants")
check(not G.Pawn(s, "bear", "( Pawn: v1: \"X\": Class=Mage,Stamina=1 )") and
	not G.Pawn(s, "bear", "( Pawn: v1: \"X\": Class=Druid,Stamina=loadstring() )"), "only numeric Druid scales")
check(G.Pawn(s, "bear", '( Pawn: v1: "Tank": Class=Druid,Stamina=1.5,HitRating=2,FeralAp=1 )')
	and Swap(stats).ep == 18 and Swap(belt).ep == 0, "raw EP, feral power and capped ratings")
check(Swap(helm).ep == 25 and Swap(helm).status == "warn", "one useful Hit point lost costs 2 EP and still warns")
check(G.Measure(s, "bear", "dtps=400 tps=700 dps=60") and Swap(stats).beforeModel.dtps == 400
	and Swap(stats).beforeModel.tps == 700 and Swap(stats).beforeModel.catDps ~= 60, "calibrated Bear baseline only")
W.Slash("gear encounter physical")
check(not Swap(stats).ep and not Swap(stats).model.adjusted, "encounter changes invalidate both calibrations")
W.Slash("gear encounter auto")
W.Slash("gear weights clear")
W.Slash("gear measure clear")
W.Slash("gear save cat")
ns.db.gear.offspec = "cat"
check(G.Secondary(G.Snapshot(), "cat") == G.Character().sets.cat and Text(stats):find("Saved Cat DPS"), "off-spec uses its own baseline")
W.Slash("gear loot on")
W.rolls = { [1] = stats }
W.Fire("START_LOOT_ROLL", 1)
check(W.printed[#W.printed]:find("Consider Need"), "opt-in loot suggestion")
W.Slash("gear check")
Equip(5, stats)
W.Advance(1)
check(G.Character().history[1].text:find("predicted change") and ForeverDruidGearResults:IsShown(), "post-swap verification")
W.Slash("gear record on")
W.Slash("gear save")
for _, cmd in ipairs({ "model", "talents", "history", "compare", "import", "measure", "scan", "optimize", "enchant head", "bis head 2" }) do
	W.Slash("gear " .. cmd)
	W.Advance(1)
end
check(ForeverDruidGearResults.rows[1]:find("phase 2"), "paged search finishes and displays results")
W.Slash("gear bis")
W.Fire("GET_ITEM_INFO_RECEIVED", 10001)
W.Fire("UNIT_AURA", "player")
W.Advance(0.05)
W.Fire("BAG_UPDATE_DELAYED")
check(W.printed[#W.printed]:find("search stopped"), "stop a running job after bags change")
W.state.threat = 3
W.Fire("PLAYER_REGEN_DISABLED")
W.state.inCombat = true
W.Fire("START_LOOT_ROLL", W.Secret())
W.state.threat = 1
W.Fire("UNIT_THREAT_SITUATION_UPDATE", "player")
W.state.threat = W.Secret()
W.Fire("UNIT_THREAT_SITUATION_UPDATE", "player")
W.Advance(1)
check(not ForeverDruidGear:IsShown() and not ForeverDruidGearResults:IsShown() and not ForeverDruidGearImport:IsShown(),
	"combat closes all planning surfaces")
W.state.inCombat = false
W.Fire("PLAYER_REGEN_ENABLED")
W.Advance(1)
check(Near(G.Character().history[1].values.seconds, 1) and G.Character().history[1].values.losses == 1, "opt-in encounter recorded")
W.Slash("gear history clear")
check(#G.Character().history == 0, "clear local history")
noErrors(W, "all planning events and commands")
