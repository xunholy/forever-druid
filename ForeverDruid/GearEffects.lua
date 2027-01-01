-- Resolve a complete change of equipment against the same pre-swap sheet. Flat stats,
-- temporary effects and conditional bonuses travel separately all the way to the UI.
local _, ns = ...
if not ns.supported then return end
local G, L = ns.gear, ns.L
local min, max = math.min, math.max

local bonuses = {
	[1300942] = { defense = 7 }, [1301076] = { expertise = 12 }, [1300934] = { hasteBonus = 1 },
	[1300943] = { spi = 10 }, [1301077] = { healing = 26, spellDamage = 9 }, [14047] = { healing = 23, spellDamage = 23 },
	[1300940] = { hitBonus = 1 }, [1335846] = { healing = 14, spellDamage = 14 },
	[30772] = { ap = 40 }, [14049] = { ap = 40 }, [9336] = { ap = 30 }, [9140] = { ap = 10 },
	[9142] = { ap = 14 }, [1335843] = { ap = 24 }, [18378] = { mp5 = 8 }, [21618] = { mp5 = 4 },
	[460230] = { hitBonus = 2 }, [432639] = { hitBonus = 1 }, [1299734] = { hitBonus = 0.5 },
	[18384] = { spellCritBonus = 1 }, [18382] = { spellCritBonus = 2 }, [7597] = { critBonus = 1 },
	[15693] = { flatArmor = 150 }, [18196] = { defense = 15 }, [21347] = { hp5 = 15 },
	[9346] = { healing = 18, spellDamage = 18 }, [14799] = { healing = 20, spellDamage = 20 },
	[467550] = { healing = 44, spellDamage = 15 }, [1258494] = { healing = 22, spellDamage = 8 },
	[14467] = { sta = 20 }, [7503] = { sta = 5 }, [1258496] = { spi = 10 }, [9106] = { int = 10 },
	[14668] = { shadow = 5 }, [14707] = { arcane = 5 }, [1324311] = { arcane = 5 }, [1324312] = { spi = 10 },
	[1324673] = { fire = 10 }, [1324674] = { sta = 15 }, [1317038] = { str = 22 },
}
for id, n in pairs({ [18676] = 5, [18679] = 8, [18681] = 10 }) do
	bonuses[id] = {}
	for _, key in ipairs(G.schools) do bonuses[id][key] = n end
end
-- Non-stat changes we can describe exactly, with no assumed use in a sustained damage model.
local utility = { [1301005] = true, [1301249] = true, [1300999] = true, [1301247] = true,
	[1301006] = true, [1301250] = true, [1300975] = true, [1301242] = true, [23218] = true, [1302708] = true }

-- Conditional stats never enter a permanent sheet total or a verification delta.
local conditional = {
	[1301075] = { "demon", 36, 0 }, [1301073] = { "demon", 0, 21 },
	[1292025] = { "humanoid", 15, 0 }, [1298478] = { "humanoid", 30, 0 },
}
local function AddTarget(pair, mob, ap, spell, sign)
	if pair.mob ~= mob then return end
	pair.versusAP = pair.versusAP + sign * ap
	pair.versusSpell = pair.versusSpell + sign * spell
end

-- Gather the bonuses of the current set once so the model uses the same target
-- for its baseline and the proposed loadout, even after changing encounter.
function G.TargetBonuses(links)
	local totals, counts = {}, {}
	local function Include(mob, ap, spell)
		totals[mob] = (totals[mob] or 0) + ap
		totals[mob .. "Spell"] = (totals[mob .. "Spell"] or 0) + spell
	end
	for _, link in pairs(links) do
		local item = G.Item(link)
		if item then
			for _, row in ipairs(G.versus[item.id] or {}) do
				local raw = G.DecodeStats(row[2])
				Include(row[1], raw.ap, raw.spellDamage)
			end
			if item.set and G.sets[item.set] then counts[item.set] = (counts[item.set] or 0) + 1 end
		end
	end
	for id, n in pairs(counts) do
		for _, row in ipairs(G.sets[id][2]) do
			local bonus = conditional[row[2]]
			if bonus and n >= row[1] then Include(bonus[1], bonus[2], bonus[3]) end
		end
	end
	return totals
end

local function SetChange(pair, s, set, delta)
	if set == 0 or delta == 0 then return end
	local n = 0
	for _, link in pairs(s.links) do
		local piece = G.Item(link)
		if not piece or piece.pending then
			pair.flags.set = L["Check set bonuses"]
			return
		end
		if piece.set == set then n = n + 1 end
	end
	local data = G.sets[set]
	if not data or #data[2] == 0 then
		pair.flags.set = (L["Set %d: %d -> %d pieces. Check bonuses"]):format(set, n, n + delta)
		return
	end
	for _, row in ipairs(data[2]) do
		local threshold, spell, text = row[1], row[2], row[3]
		local was, now = n >= threshold, n + delta >= threshold
		if was ~= now then
			local raw = now and pair.raw or pair.old
			local bonus = bonuses[spell]
			local target = conditional[spell]
			if target then
				AddTarget(pair, target[1], target[2], target[3], now and 1 or -1)
			elseif bonus then
				for key, v in pairs(bonus) do raw[key] = raw[key] + v end
			elseif not utility[spell] then
				pair.flags.conditional = L["Conditional set effect excluded from score"]
			end
			pair.notes[#pair.notes + 1] = ("%s %s (%d) %s"):format(now and "+" or "-", data[1], threshold, text)
		end
	end
end

-- Expected time active over a finite fight for on-use items, renewal approximation for procs.
function G.Uptime(row, encounter)
	local duration, cd, ppm, chance = row[2], row[3], row[4], row[5]
	if duration <= 0 then return nil end
	if ppm > 0 or chance > 0 then
		local incoming = row[1] == 21970 or row[1] == 18946 or row[1] == 15595
		local rate = ppm > 0 and ppm / 60 or chance * (incoming and encounter.targets / encounter.swing or 1)
		if cd >= duration then return duration / (cd + 1 / rate) end
		return min(1, (cd + (1 - math.exp(-rate * (duration - cd))) / rate) / (cd + 1 / rate))
	elseif cd > 0 and row[9] == 1 then
		local fight = encounter.duration
		return min(1, (math.floor(fight / cd) * duration + min(duration, fight % cd)) / fight)
	end
end

local function Account(pair, row, sign)
	local encounter = G.Encounter(pair.profile)
	local uptime = G.Uptime(row, encounter)
	local stats = G.DecodeStats(row[6])
	local label = row[8]
	local measured = pair.sample and pair.sample.proc == row[1] and pair.sample.uptime
	if measured then uptime = measured / 100 end
	if row[1] == 1318945 then
		return -- Blackhand's Breadth equip dummy. The on-use mark carries the effect.
	elseif row[1] == 15595 then
		stats.reduction = 51
	elseif row[1] == 15601 and row[5] > 0 then
		-- One eligible landed attack a second. The Dwarf-only multiplier is excluded.
		local perSecond = 1 / (row[3] + 1 / row[5])
		pair.effects.extra = (pair.effects.extra or 0) + sign * perSecond
		pair.notes[#pair.notes + 1] = (L["Hand of Justice / %+.2f extra attacks per minute"]):format(sign * perSecond * 60)
		return
	elseif row[1] == 28855 then
		pair.idol = pair.idol + 2 * sign
		pair.notes[#pair.notes + 1] = (L["Maul / Swipe rage cost %+.0f"]):format(-2 * sign)
		return
	elseif row[1] == 1291097 then
		stats.shield = 450
	elseif row[1] == 1287840 then
		stats.spellHitBonus = 7
	elseif row[1] == 1318944 then
		stats.critBonus = 5
	end
	local modelled = false
	if uptime then
		for k, v in pairs(stats) do
			if v ~= 0 then
				modelled = true
				pair.effects[k] = (pair.effects[k] or 0) + sign * uptime * v
			end
		end
	end
	if modelled then
		local cadence = measured and L["measured"] or row[4] > 0 and (L["%.2g PPM"]):format(row[4]) or
			(row[5] > 0 and (L["%.1f%% proc"]):format(row[5] * 100) or L["on use"])
		pair.notes[#pair.notes + 1] = (L["%s %s / %s / %.0fs CD / ~%.1f%% uptime"]):format(
			sign > 0 and "+" or "-", label, cadence, row[3], uptime * 100)
		if row[7] > 0 then
			pair.notes[#pair.notes + 1] = L["Shared cooldown. Assumes used when ready."]
		end
	else
		pair.flags["proc" .. row[1]] = L["Review unpriced effect"] .. " - " .. label
	end
end

local function Inspect(pair, item, sign)
	local flags = pair.flags
	if item.pending or item.unknown then flags.partial = L["Some item stats are unavailable"] end
	if item.slot == 16 and item.raw.dps == 0 then flags.weapon = L["Weapon DPS unavailable"] end
	if item.tableDps then pair.notes[#pair.notes + 1] = L["Using Forever weapon table DPS"] end
	for _, row in ipairs(G.versus[item.id] or {}) do
		local raw = G.DecodeStats(row[2])
		AddTarget(pair, row[1], raw.ap, raw.spellDamage, sign)
		if pair.mob == "unknown" then
			pair.flags.target = L["Choose a creature type with /fd gear scenario mob=..."]
		end
	end
	local effect = G.Character().effects[item.id]
	if effect then
		local key = effect.key
		pair.manual = true
		pair.effects[key] = (pair.effects[key] or 0) + sign * effect.amount * effect.uptime / 100
		flags.manual = L["Manual effect excluded from permanent stats"]
	elseif G.itemEffects[item.id] then
		for _, row in ipairs(G.itemEffects[item.id]) do Account(pair, row, sign) end
	elseif not item.preview and ns.SafeReadable(C_Item.GetItemSpell, item.link) then
		flags.proc = L["Check use and proc effects separately"]
	elseif item.slot == 13 and not G.catalog[item.id] and not item.preview then
		-- A new trinket may have a passive equip effect the use-spell API cannot see.
		flags.trinket = L["Uncatalogued trinket. Verify passive effects."]
	end
	for _, row in ipairs(item.enchantEffects or {}) do Account(pair, row, sign) end
	if item.set and item.set > 0 then
		pair.sets[item.set] = (pair.sets[item.set] or 0) + sign
	end
	local raw = sign == 1 and pair.raw or pair.old
	G.Add(raw, item.raw, 1)
end

function G.Pair(s, add, remove, profile)
	local pair = { raw = G.Empty(), old = G.Empty(), flags = {}, effects = {}, sets = {}, notes = {}, profile = profile, idol = 0 }
	pair.versusAP, pair.versusSpell, pair.mob = 0, 0, G.Encounter(profile).mob or "unknown"
	local db = G.Character()
	local sample = db.measured and db.measured[profile]
	if sample and sample.values.proc and sample.source == G.Fingerprint(s, profile) then pair.sample = sample.values end
	for _, item in ipairs(add) do Inspect(pair, item, 1) end
	for _, item in ipairs(remove) do Inspect(pair, item, -1) end
	for set, delta in pairs(pair.sets) do SetChange(pair, s, set, delta) end
	if pair.versusAP ~= 0 or pair.versusSpell ~= 0 then
		pair.notes[#pair.notes + 1] = (L["Against %s / AP %+.0f / spell damage %+.0f"]):format(pair.mob, pair.versusAP, pair.versusSpell)
	end
	return pair
end

-- Enforce unique categories on the final equipment, including swaps spanning two slots.
function G.Legal(items)
	local count, limit, seen = {}, {}, {}
	for _, item in pairs(items) do
		if item.unwearable then return false end
		local unique, n, group
		local rec = G.Record(item.id)
		if item.preview and rec then
			unique, n, group = rec.unique, rec.limit, rec.group
		else
			local ok, isUnique, _, quantity, category = pcall(C_Item.GetItemUniquenessByID, item.id)
			if not ok or ns.Readable(isUnique) == nil or ns.IsSecret(quantity) or ns.IsSecret(category) then return nil end
			unique, n, group = isUnique, quantity, category
			if not group and rec then group, n = rec.group, rec.limit end
			unique = unique or (rec and rec.unique)
		end
		if unique and seen[item.id] then return false end
		seen[item.id] = true
		if group and group > 0 then
			count[group] = (count[group] or 0) + 1
			limit[group] = min(limit[group] or math.huge, max(1, n or 1))
			if count[group] > limit[group] then return false end
		end
	end
	return true
end

function G.Bare(item)
	if item.preview or not ns.db.gear.equalEnchants then return item end
	local link = item.link:gsub("(item:%d+:)%d+", "%1", 1)
	return link == item.link and item or G.Item(link)
end
