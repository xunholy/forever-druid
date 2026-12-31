section("Gear Advisor: whole swaps, thresholds, form and hidden values")
local W, ns = fresh(function(w)
	w.state.level, w.state.form = 60, 2
	w.state.talents = { { spell = 16929, rank = 3 }, { spell = 17003, rank = 5 } }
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
local old = Item(1, "HEAD", { ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = 10 })
local new = Item(2, "HEAD", { RESISTANCE0_NAME = 100, ITEM_MOD_STAMINA_SHORT = 10, ITEM_MOD_HIT_RATING_SHORT = 10,
	ITEM_MOD_EXPERTISE_RATING_SHORT = 10 })
W.equipped[1] = old
W.Slash("gear")
check(ns.db.gear.profile == "classic" and ForeverDruidGear:IsShown(), "open the dashboard without changing original tooltips")
W.Slash("gear bear")
noErrors(W, "opens the gear dashboard")
check(ns.db.gear.profile == "bear" and ForeverDruidGear:IsShown(), "profile selected by slash command")
local s, d = G.Snapshot(), Swap(new)
check(s.form == "bear" and s.ap == 955 and s.thick == 3 and s.wild == 5, "sheet and rank-aware passives")
check(d.hp == 120 and d.armor == 460 - 138 and d.after.armor == 12322, "Bear HP and eligible armor with Thick Hide")
check(Near(d.dodge, -0.4) and Near(d.avoid, -0.8) and Near(d.vulnerable, 0.4), "Defense dodge, miss, crit vulnerability")
check(d.status == "warn" and Text(new):find("Loses crit immunity", 1, true), "cap loss wins over threat gains")
check(Near(d.eh, 1120 * (1 + 12322 / 6300) - 1000 * (1 + 12000 / 6300)), "EH calculated at enemy level with client armor curve")
check(Near(d.useHit, 0.2) and Near(d.rear, 0.5) and Near(d.front, 1.5), "caps use only effective Hit and separate front/rear expertise")
check(Text(new):find("above cap by 0.80%", 1, true), "excess hit warning")
local gain = Item(3, "HEAD", { ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = 11 })
local extra = Swap(gain)
check(Near(extra.vulnerable, 0) and Near(extra.armor, 13.8) and Near(extra.avoid, 0.08), "defense above 440 still gives armor and avoidance")
W.sheet.defense = 439
W.Fire("COMBAT_RATING_UPDATE")
check(Text(gain):find("Reaches crit immunity", 1, true), "439 to 440")
W.state.shift = true
check(Text(gain):find("Dodge +0.04%", 1, true), "details retain a single skill point")
W.state.shift = false
W.state.talents[1].rank = 1
W.Fire("TRAIT_CONFIG_UPDATED")
check(Near(Swap(gain).armor, 4.6), "changed talent ranks invalidate snapshot")
W.state.talents[1].rank = 3
W.Fire("PLAYER_TALENT_UPDATE")
W.sheet.hit = 8
W.Fire("UNIT_STATS", "player")
check(Swap(new).useHit == 0, "already capped Hit")
local c = G.Caps(60, 3, 300)
check(c.hit == 8 and c.dodge == 6.5 and c.parry == 14 and c.defense == 440, "raid targets")
check(G.Caps(60, 2, 300).hit == 6 and G.Caps(60, 3, 305).hit == 6, "target and weapon skill matter")
check(Near(G.WhiteCap(c, 1.3, 3.1, true), 38.8) and Near(G.WhiteCap(c, 7.9, 1.1, false), 59.3), "white crit estimates by position")
W.Slash("gear save")
local shared = ns.ExportProfile()
local decoded = shared and ns.DecodeProfile(shared)
check(decoded and decoded.gear and not decoded.gear.sets and not decoded.gear.weights, "sharing keeps snapshots and weights private")
local sanitized = ns.SanitizeProfile({ gear = { offset = 8, details = "hack", profile = "invalid", offspec = "healer" } })
check(sanitized.gear.offset == 3 and sanitized.gear.offspec == "healer" and not sanitized.gear.profile
	and not sanitized.gear.details, "import validates settings")
W.equipped[1] = gain
W.Fire("PLAYER_EQUIPMENT_CHANGED", 1)
W.state.alt = true
check(Text(new):find("Saved Bear progression / Item 1", 1, true), "saved baseline survives equipment change")
W.state.talents[2].rank = 4
W.Fire("PLAYER_TALENT_UPDATE")
check(Text(new):find("uses saved talents", 1, true), "off-spec snapshot retains original talents")
W.state.talents[2].rank = 5
W.Fire("PLAYER_TALENT_UPDATE")
G.Character().sets.bear.level = 59
check(Text(new):find("stale set", 1, true), "reject an old level")
W.state.alt = false
W.Slash("gear delete bear")
check(not G.Character().sets.bear, "saved baseline removed")
W.Slash("gear weights hp=1 armor=0.2")
check(Text(old):find("Custom weights", 1, true), "calibration local to the current set")
W.equipped[1] = old
W.Fire("PLAYER_EQUIPMENT_CHANGED", 1)
check(Text(gain):find("Weights stale", 1, true), "changed equipment suppresses stale score")
check(not G.ImportWeights(s, "bear", "hp=1 hp=2") and not G.ImportWeights(s, "bear", "hp=nan"), "reject malformed calibration")
W.Slash("gear weights clear")
W.bags[0] = { gain, gain, old, new }
local choices = G.Scan(G.Snapshot(), "bear")
check(#choices == 2 and choices[1]:find(new, 1, true) and choices[2]:find(gain, 1, true),
	"bag scan deduplicates, skips equipped and ranks favorable trade-offs")
W.Slash("gear scan")
W.Slash("gear export")
check(G.Export(s):find('"items":[{"id":1}', 1, true) and not G.Export(s):find("Item ", 1, true), "gear export contains IDs without character or item names")
noErrors(W, "weights, sets, panel and bag scan")

local ringA = Item(4, "FINGER", { ITEM_MOD_STAMINA_SHORT = 5 })
local ringB = Item(5, "FINGER", { ITEM_MOD_STAMINA_SHORT = 10 })
local ringC = Item(6, "FINGER", { ITEM_MOD_STAMINA_SHORT = 8 })
W.equipped[11], W.equipped[12] = ringA, ringB
W.Fire("PLAYER_EQUIPMENT_CHANGED", 11)
check(Swap(ringC, 1).status == "up" and Swap(ringC, 2).status == "down", "rings have independent role verdicts")
local unique = Item(5, "FINGER", { ITEM_MOD_STAMINA_SHORT = 10 }, 7)
W.unique[5] = true
check(not Swap(unique, 1) and Swap(unique, 2), "unique conflict checked against remaining gear")
local mh = Item(7, "WEAPON", { ITEM_MOD_STAMINA_SHORT = 10, ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 55 })
local oh = Item(8, "HOLDABLE", { ITEM_MOD_STAMINA_SHORT = 15 })
local staff = Item(9, "2HWEAPON", { ITEM_MOD_STAMINA_SHORT = 20, ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 63 })
W.equipped[16], W.equipped[17] = mh, oh
W.Fire("PLAYER_EQUIPMENT_CHANGED", 16)
check(Swap(staff).hp == -60 and Swap(staff).dps == 8, "staff replaces main and off hand")
W.Slash("gear classic")
check(Text(staff):find("Item 7 + Item 8", 1, true) and Text(staff):find("(-50)", 1, true), "classic tooltip removes both weapons")
W.Slash("gear bear")
local helm = Item(10, "HEAD", { ITEM_MOD_STAMINA_SHORT = 12 }, 22)
local bare = Item(10, "HEAD", { ITEM_MOD_STAMINA_SHORT = 7 })
ns.db.gear.equalEnchants = true
check(Swap(helm).hp == Swap(bare).hp, "equal enchant comparison")
ns.db.gear.equalEnchants = false
check(Swap(helm).hp == 144, "actual enchant comparison")
local exported = G.Export({ links = { [1] = "|Hitem:10:22:::::-14:0|h[Helm]|h", [18] = "item:91:" } })
local _, count = exported:gsub("{}", "")
check(count == 15 and exported:find('"enchant":22,"randomSuffix":-14', 1, true) and exported:find('{"id":91}]}', 1, true),
	"export keeps empty slots, enchant, suffix and relic")

section("Gear Advisor: encounters, forms and incomplete swaps")
local fire = Item(13, "FINGER", { RESISTANCE2_NAME = 30, ITEM_MOD_STAMINA_SHORT = 5 })
W.Slash("gear fire")
check(Swap(fire, 1, "fire").status == "up" and Swap(fire, 1, "bear").status == "same", "resistance goals are encounter specific")
check(Text(fire):find("fire resistance +30  (20 -> 50)", 1, true), "project full resistance after swap")
W.Slash("gear save")
check(G.Character().sets.fire and G.Dashboard(G.Snapshot(), "fire"):find("Current fire resistance 20"), "save encounter set")
W.Slash("gear delete fire")
W.Slash("gear hybrid")
local healer = Item(14, "FINGER", { ITEM_MOD_SPELL_HEALING_DONE_SHORT = 40 })
ns.db.gear.offspec = "healer"
check(Text(healer):find("Restoration - Upgrade", 1, true), "compare second role")
check(G.Dashboard(G.Snapshot(), "balance"):find("Nature 104") and G.Dashboard(G.Snapshot(), "healer"):find("Healing  200"),
	"role-specific caster stats")
ns.db.gear.offspec = "none"
W.Slash("gear auto")
check(G.Profile() == "bear", "follow form")
check(G.OffsetFor("dungeon") == 2 and G.OffsetFor("pvp") == 0 and G.OffsetFor("threat") == 3, "different enemy levels")
local str = Item(15, "WAIST", { ITEM_MOD_STRENGTH_SHORT = 10 })
check(Swap(str).bear == 20 and Swap(str).cat == 22, "Heart of the Wild scales Cat strength only")
W.sheet.armor = 18890
W.Fire("UNIT_RESISTANCES", "player")
check(Text(new):find("armor cap"), "physical reduction reaches cap")
W.sheet.armor = 20000
W.Fire("UNIT_RESISTANCES", "player")
local capped = Item(16, "WAIST", { RESISTANCE0_NAME = 400 })
check(Swap(capped).dr == 0 and Swap(capped).status == "same", "no mitigation credit past 75%")
W.sheet.armor = 12000
W.Fire("UNIT_RESISTANCES", "player")
W.equipped[16], W.equipped[17] = staff, nil
W.Fire("PLAYER_EQUIPMENT_CHANGED", 16)
check(Text(oh):find("one-handed weapon first", 1, true), "an offhand cannot be added to a staff")
W.pending[str] = true
W.Fire("GET_ITEM_INFO_RECEIVED")
check(Swap(str).status == "partial", "incomplete item data cannot be an upgrade")
W.pending[str] = nil
check(Swap(str).status == "up", "retry an incomplete item")
local shield = Item(19, "SHIELD", { RESISTANCE0_NAME = 1000 })
check(Text(shield):find("Cannot equip as a druid", 1, true), "do not suggest a shield")
local exotic = Item(17, "WAIST", { UNKNOWN_STAT = 8, ITEM_MOD_AGILITY_SHORT = 5 })
check(Swap(exotic).status == "partial", "unknown stats suppress verdict")
local exp = Item(18, "WAIST", { ITEM_MOD_EXPERTISE_RATING_SHORT = 10 })
W.sheet.expertise = 6.5
W.Fire("COMBAT_RATING_UPDATE")
check(Swap(exp, 1, "cat").status == "same" and Swap(exp, 1, "bear").status == "up", "expertise above dodge still helps from the front")
W.Slash("gear bear")
W.sets[old] = 36
W.Fire("GET_ITEM_INFO_RECEIVED")
check(Swap(gain).status == "partial" and Text(gain):find("Check bonuses", 1, true), "change in set count")
local trinket = Item(11, "TRINKET", { ITEM_MOD_STAMINA_SHORT = 1 })
W.Slash("gear effect 11 armor 1000 20")
check(Text(trinket):find("Proc average armor +200", 1, true) and Swap(trinket).armor == 0, "proc averages never count as guaranteed armor")
local hidden = Item(12, "HEAD", { ITEM_MOD_STAMINA_SHORT = W.Secret() })
check(not G.Item(hidden), "reject a restricted field")
local armorAPI = C_PaperDollInfo.GetArmorEffectiveness
C_PaperDollInfo.GetArmorEffectiveness = W.Secret
check(Swap(str).status == "partial", "a single hidden defense conversion prevents an upgrade")
C_PaperDollInfo.GetArmorEffectiveness = armorAPI
W.state.statsSecret = true
check(not G.Snapshot() and Text(new):find("Raw sta", 1, true) and not Text(new):find("upgrade"), "restricted stats invalidate cached sheet")
check(Text(new):find("Raw changes only vs Item 1", 1, true), "raw comparison outside combat")
W.state.statsSecret = nil
W.Fire("PLAYER_REGEN_DISABLED")
W.state.inCombat = true
check(not ForeverDruidGear:IsShown() and Text(new):find("Item only") and not G.Snapshot(), "no live projection or saved comparison in combat")
W.state.inCombat = false
W.Fire("PLAYER_REGEN_ENABLED")
check(G.Snapshot() and not G.Item(W.Secret()), "readable again, secret link ignored")
noErrors(W, "advice under restrictions")
