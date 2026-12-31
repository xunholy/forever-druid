-- Judge separate outcomes, not the number of green/red tooltip lines. A loss of a
-- threshold or a missing effect takes precedence over a score.
local _, ns = ...
if not ns.supported then
	return
end
local G, L = ns.gear, ns.L

ns.GEAR_PROFILES = { "classic", "auto" }
ns.GEAR_OFFSPECS = { "none" }
local resistance = {}
local function ProfileChoice(key)
	ns.GEAR_PROFILES[#ns.GEAR_PROFILES + 1] = key
	ns.GEAR_OFFSPECS[#ns.GEAR_OFFSPECS + 1] = key
end
for _, key in ipairs({ "bear", "dungeon", "threat", "health", "cat", "hybrid", "healer", "balance", "pvp" }) do
	ProfileChoice(key)
end
ns.GEAR_MODIFIERS = { "SHIFT", "ALT", "CTRL", "always", "never" }
G.names = {
	classic = L["All forms (original)"], auto = L["Follow role"], none = L["None"],
	bear = L["Bear progression"], dungeon = L["Bear dungeon"], threat = L["Bear threat"],
	health = L["Bear effective health"], cat = L["Cat DPS"], hybrid = L["Bear / Cat"],
	healer = L["Restoration"], balance = L["Balance"], pvp = L["Feral PvP"],
}

for _, key in ipairs(G.schools) do
	ProfileChoice(key)
	resistance[key] = true
	G.names[key] = (L["Bear / %s resistance"]):format(L[key])
end

function G.Profile()
	local profile = ns.db.gear.profile
	if profile == "auto" then
		return ({ feral = "hybrid", caster = "classic" })[ns.role] or ns.role
	end
	return profile
end

function G.Tank(profile)
	return resistance[profile] or profile == "bear" or profile == "health"
		or profile == "dungeon" or profile == "threat" or profile == "hybrid"
end

function G.OffsetFor(profile)
	if profile == "dungeon" then
		return math.min(2, G.Offset())
	end
	return profile == "pvp" and 0 or G.Offset()
end

local function KeyDown(key)
	if key == "always" then
		return true
	end
	local fn = ({ SHIFT = IsShiftKeyDown, ALT = IsAltKeyDown, CTRL = IsControlKeyDown })[key]
	return fn and ns.SafeReadable(fn) == true
end

-- Equal enchants uses the unenchanted stats of BOTH links. Preserve suffixes and bonuses.
local function Bare(item)
	local link = item.link:gsub("(item:%d+:)%d+", "%1", 1)
	if link == item.link then
		return item
	end
	return G.Item(link)
end

local function UniqueConflict(item, swap, links)
	local ok, unique, _, limit, group = pcall(C_Item.GetItemUniquenessByID, item.id)
	if not ok or ns.IsSecret(unique) or ns.IsSecret(group) or ns.IsSecret(limit) then
		return nil
	end
	if unique == nil then
		return nil
	end
	group = group and group > 0 and group or nil
	if not unique and not group then
		return false
	end
	local count = 0
	for slot, link in pairs(links) do
		if slot ~= swap.slot and not (item.loc == "INVTYPE_2HWEAPON" and slot == 17) then
			local id = ns.SafeReadable(C_Item.GetItemInfoInstant, link)
			if not id then
				return nil
			end
			local other
			if group then
				local good, known, _, _, category = pcall(C_Item.GetItemUniquenessByID, id)
				if not good or ns.IsSecret(category) or ns.Readable(known) == nil then
					return nil
				end
				other = category
			end
			if id == item.id or (group and group == other) then
				count = count + 1
			end
		end
	end
	return count >= math.max(1, limit or 1)
end

-- Never compute a projected total with missing gear. User-entered effect averages stay
-- separate from permanent stats: an armor proc cannot establish crit immunity or EH.
local function Inspect(item, sign, flags, effects)
	if item.pending or item.unknown then
		flags.partial = L["Some item stats are unavailable"]
	end
	if item.raw.bonusArmor ~= 0 then
		flags.extra = L["Extra armor counted once, scaling unverified"]
	end
	if item.slot == 16 and item.raw.dps == 0 then
		flags.weapon = L["Weapon DPS unavailable"]
	end
	if item.slot == 13 or ns.SafeReadable(C_Item.GetItemSpell, item.link) then
		flags.proc = L["Check use and proc effects separately"]
	end
	local effect = G.Character().effects[item.id]
	if effect then
		flags.proc = L["Check use and proc effects separately"]
		local key = effect.key
		effects[key] = (effects[key] or 0) + sign * effect.amount * effect.uptime / 100
	end
end

local function CheckSet(s, item, swap, flags)
	local change = {}
	local function Add(piece, sign)
		local set = piece.set
		if set and set > 0 then
			change[set] = (change[set] or 0) + sign
		end
	end
	Add(item, 1)
	for _, other in ipairs(swap.old) do
		Add(other, -1)
	end
	for set, delta in pairs(change) do
		if delta ~= 0 then
			local n = 0
			for _, link in pairs(s.links) do
				local piece = G.Item(link)
				if not piece or piece.pending then
					flags.set = L["Check set bonuses"]
					return
				end
				if piece.set == set then
					n = n + 1
				end
			end
			flags.set = (L["Set %d: %d -> %d pieces. Check bonuses"]):format(set, n, n + delta)
			if delta < 0 then
				return
			end
		end
	end
end

local function CompareItems(s, item, swap)
	if item.unwearable then
		return nil, L["Cannot equip as a druid"]
	end
	if swap.missing or swap.needsMain then
		return nil, swap.needsMain and L["Choose a one-handed weapon first"] or L["Equipped item unavailable"]
	end
	local conflict = UniqueConflict(item, swap, s.links)
	if conflict then
		return nil, L["Unique item conflict"]
	end
	local flags, effects = {}, {}
	if conflict == nil then
		flags.unique = L["Check unique restrictions"]
	end
	Inspect(item, 1, flags, effects)
	CheckSet(s, item, swap, flags)
	local candidate, old = item, swap.raw
	local equal = ns.db.gear.equalEnchants
	if equal then
		candidate, old = Bare(item), G.Empty()
	end
	for _, piece in ipairs(swap.old) do
		Inspect(piece, -1, flags, effects)
		if equal then
			local bare = Bare(piece)
			if not bare then
				return nil, L["Unenchanted stats unavailable"]
			end
			if bare.pending or bare.unknown then
				flags.partial = L["Some item stats are unavailable"]
			end
			G.Add(old, bare.raw, 1)
		end
	end
	if not candidate then
		return nil, L["Unenchanted stats unavailable"]
	end
	if candidate.pending or candidate.unknown then
		flags.partial = L["Some item stats are unavailable"]
	end
	return { raw = candidate.raw, old = old, flags = flags, effects = effects }
end

local function Cross(a, b, cap, newCap)
	return a and b and a >= cap - 1e-6 and b < (newCap or cap) - 1e-6
end

local function Thresholds(s, d, profile)
	local a, c = d.after, d.caps
	local lost, gained = {}, {}
	local function Check(field, label, oldCap, cap)
		if Cross(s[field], a[field], oldCap, cap) then
			lost[#lost + 1] = label
		elseif Cross(a[field], s[field], cap, oldCap) then
			gained[#gained + 1] = label
		end
	end
	if G.Tank(profile) then
		Check("defense", L["crit immunity"], c.defense, a.caps.defense)
		if Cross(d.oldDR, a.dr, 75) then
			lost[#lost + 1] = L["armor cap"]
		elseif Cross(a.dr, d.oldDR, 75) then
			gained[#gained + 1] = L["armor cap"]
		end
		Check("exp", L["parry cap"], c.parry, a.caps.parry)
	end
	if G.Tank(profile) or profile == "cat" then
		Check("hit", L["Hit cap"], c.hit, a.caps.hit)
		Check("exp", L["dodge cap"], c.dodge, a.caps.dodge)
	end
	d.lost, d.gained = lost, gained
end

-- Each group is a partial order. No pretending that an extra point of crit pays
-- for a lost point of avoidance. Mixed outcomes are left to the player.
local survival = { "hp", "mitigation", "avoid", "safety" }
local threat = { "bear", "dps", "crit", "haste", "useHit", "front" }
local cat = { "cat", "dps", "crit", "haste", "useHit", "rear" }
local groups = {
	bear = { survival, threat }, dungeon = { survival, threat }, threat = { threat, survival },
	hybrid = { survival, threat, cat }, cat = { cat }, health = { { "eh", "hp", "safety" }, survival },
	healer = { { "healing", "spellCrit", "haste" }, { "mana", "mp5", "spi" } },
	balance = { { "damage", "spellCrit", "spellHit", "haste" }, { "mana", "mp5", "spi" } },
	pvp = { { "hp", "armor", "dodge" }, { "cat", "dps", "crit", "hit", "exp" } },
}
local priorities = {
	bear = L["Mitigation"], dungeon = L["Mitigation"], health = L["Effective health"], threat = L["Threat"],
	cat = L["Cat DPS"], hybrid = L["Mitigation"], healer = L["Healing"], balance = L["Spell damage"], pvp = L["Survival"],
}

for _, key in ipairs(G.schools) do
	groups[key], priorities[key] = { { key }, survival, threat }, G.names[key]
end

local function Direction(d, keys)
	local up, down = false, false
	for _, key in ipairs(keys) do
		local value = d[key]
		if value == nil then
			return "unknown"
		end
		up, down = up or value > 1e-6, down or value < -1e-6
	end
	if up and down then
		return "mixed"
	end
	return up and "up" or down and "down" or "same"
end

local function Verdict(d, profile)
	if #d.lost > 0 then
		return "warn", L["Threshold lost"]
	end
	if next(d.flags) or d.missing then
		return "partial", L["Incomplete comparison"]
	end
	local up, down, mixed = 0, 0, false
	for _, keys in ipairs(groups[profile]) do
		local direction = Direction(d, keys)
		if direction == "unknown" then
			return "partial", L["Incomplete comparison"]
		end
		if direction == "up" then
			up = up + 1
		elseif direction == "down" then
			down = down + 1
		elseif direction == "mixed" then
			mixed = true
		end
	end
	if mixed or (up > 0 and down > 0) then
		if Direction(d, groups[profile][1]) == "up" then
			return "mixed", priorities[profile] .. L[" up, trade-off"]
		end
		if G.Tank(profile) and Direction(d, threat) == "up" then
			return "mixed", L["Threat up, trade-off"]
		end
		return "mixed", L["Trade-off"]
	elseif up > 0 then
		return "up", (up > 1 or #d.gained > 0) and L["Strong upgrade"] or L["Upgrade"]
	elseif down > 0 then
		return "down", L["Downgrade"]
	end
	return "same", L["Sidegrade"]
end

function G.Evaluate(s, item, swap, profile)
	local pair, reason = CompareItems(s, item, swap)
	if not pair then
		return nil, reason
	end
	local d = G.Project(s, pair.raw, pair.old, G.OffsetFor(profile))
	d.flags, d.effects, d.profile = pair.flags, pair.effects, profile
	if G.Tank(profile) and s.form == "bear" and (not d.dr or not d.eh or not s.dodge) then
		d.flags.sheet = L["Bear defenses unavailable"]
	end
	if (G.Tank(profile) or profile == "cat") and not s.skill then
		d.flags.skill = L["Assumes trained Feral skill at this level."]
	end
	d.mitigation = d.dr or d.armor
	d.safety = d.vulnerable and -d.vulnerable
	Thresholds(s, d, profile)
	d.status, d.verdict = Verdict(d, profile)
	return d
end

local colors = {
	up = { 0.3, 1, 0.3 }, down = { 1, 0.4, 0.4 }, warn = { 1, 0.45, 0.15 }, partial = { 1, 0.78, 0.4 },
	mixed = { 1, 0.82, 0 }, same = { 0.75, 0.75, 0.75 }, info = { 0.55, 0.85, 1 },
}
local function Add(out, text, color)
	local rgb = colors[color or "same"]
	out[#out + 1] = { text, rgb[1], rgb[2], rgb[3] }
end

local labels = {
	hp = L["Bear health"], armor = L["Bear armor"], defense = L["Defense"], dodge = L["Dodge"],
	miss = L["Enemy miss"], vulnerable = L["Incoming crit"], avoid = L["Avoidance"], dr = L["Physical reduction"],
	eh = L["Physical EH"], hit = L["Melee hit"], exp = L["Expertise"], bear = L["Bear AP"], cat = L["Cat AP"],
	dps = L["Weapon DPS"], crit = L["Crit"], haste = L["Haste"], skill = L["Feral skill"],
	spellHit = L["Spell hit"], spellCrit = L["Spell crit"], mana = L["Mana"], mp5 = L["MP5"], spi = L["Spirit"],
	damage = L["Spell damage"], healing = L["Healing"], front = L["Frontal avoidance removed"], rear = L["Dodge removed"],
	useHit = L["Usable hit"], parry = L["Parry removed"],
}
local pct = { dodge = true, miss = true, vulnerable = true, avoid = true, dr = true, hit = true, exp = true,
	crit = true, haste = true, spellHit = true, spellCrit = true, front = true, rear = true, parry = true, useHit = true }
local tankLines = { "hp", "armor", "defense", "avoid", "vulnerable", "eh", "hit", "exp", "bear", "dps", "crit", "haste", "skill" }
local formLines = {
	threat = { "hit", "exp", "bear", "dps", "crit", "haste", "skill", "hp", "armor", "defense", "avoid", "vulnerable", "eh" },
	health = { "eh", "hp", "armor", "defense", "vulnerable", "avoid", "hit", "exp", "bear", "dps", "crit", "haste", "skill" },
	cat = { "cat", "dps", "hit", "exp", "crit", "haste", "skill" },
	pvp = { "hp", "armor", "dodge", "cat", "crit", "hit", "exp", "dps" },
	balance = { "damage", "spellHit", "spellCrit", "haste", "mana", "mp5", "spi" },
	healer = { "healing", "spellCrit", "haste", "mana", "mp5", "spi" },
}
local function Detail(out, d, key, full)
	local delta = d[key]
	if not delta or math.abs(delta) < 0.005 or (key == "eh" and not ns.db.gear.effectiveHealth) then
		return
	end
	local better = delta > 0
	if key == "vulnerable" then
		better = not better
	end
	local effective
	if d.profile ~= "pvp" then
		if key == "hit" then
			effective = d.useHit
		elseif key == "exp" then
			effective = d.profile == "cat" and d.rear or d.front
		elseif key == "armor" then
			effective = d.dr
		end
	end
	local neutral = effective and math.abs(effective) < 1e-6
	local fmt = pct[key] and "%+.2f%%" or (key == "dps" and "%+.2f" or "%+.0f")
	local text = labels[key] .. " " .. fmt:format(delta)
	if key == "eh" then
		text = text .. (" (%+.2f%%)"):format(d.ehPct)
	end
	local value = d.after[key]
	if value and (full or key == "defense" or key == "hit" or key == "exp") then
		local num = pct[key] and "%.2f%%" or "%.0f"
		text = text .. ("  (" .. num .. " -> " .. num .. ")"):format(value - delta, value)
	end
	Add(out, text, neutral and "same" or better and "up" or "down")
end

local function Advice(out, s, item, swap, profile, full, saved)
	local d, reason = G.Evaluate(s, item, swap, profile)
	local title = G.names[profile] .. " / " .. G.SwapName(swap)
	if not d then
		Add(out, title .. " - " .. reason, "partial")
		return
	end
	local cfg = ns.db.gear
	Add(out, title .. (cfg.summary and (" - " .. d.verdict) or ""), d.status)
	if #d.lost > 0 then
		Add(out, L["Loses "] .. table.concat(d.lost, ", "), "warn")
	end
	if cfg.warnings and #d.gained > 0 then
		Add(out, L["Reaches "] .. table.concat(d.gained, ", "), "up")
	end
	for _, warning in pairs(d.flags) do
		Add(out, warning, "partial")
	end
	if d.missing then
		Add(out, L["Hidden conversion. Check raw stats"], "partial")
	end
	local tank = G.Tank(profile)
	local melee = tank or profile == "cat"
	for _, key in ipairs(formLines[profile] or tankLines) do
		Detail(out, d, key, full)
	end
	if profile == "hybrid" then
		Detail(out, d, "cat", full)
	end
	if full then
		if tank then
			for _, key in ipairs({ "dodge", "miss", "dr" }) do
				Detail(out, d, key, full)
			end
		end
		if melee then
			Detail(out, d, "useHit", true)
			Detail(out, d, "rear", true)
			if tank then
				Detail(out, d, "parry", true)
			end
		end
	end
	if melee and (s.form == "bear" and tank or s.form == "cat" and not tank) then
		local a = d.after
		local cap = G.WhiteCap(a.caps, a.hit, a.exp, tank)
		if cap and a.crit and (full or cfg.warnings and a.crit > cap) then
			Add(out, (L["White crit %.2f%% / ~%.2f%%"]):format(a.crit, cap), a.crit > cap and "mixed" or "info")
		end
	end
	if cfg.warnings and melee then
		local a = d.after
		for _, field in ipairs({ "hit", "exp" }) do
			local cap = field == "hit" and a.caps.hit or (tank and a.caps.parry or a.caps.dodge)
			if a[field] and a[field] > cap + 1e-6 and d[field] ~= 0 then
				Add(out, (L["%s above cap by %.2f%%"]):format(labels[field], a[field] - cap), "mixed")
			end
		end
	end
	for _, name in ipairs(G.schools) do
		if d.raw[name] ~= 0 then
			local delta, after = d.raw[name], d.after[name]
			local line = (L["%s resistance %+.0f"]):format(L[name], delta)
			if after then
				line = line .. ("  (%.0f -> %.0f)"):format(after - delta, after)
			end
			Add(out, line, delta > 0 and "up" or "down")
		end
	end
	if (full and cfg.raw) or d.missing then
		for key, delta in pairs(d.raw) do
			if delta ~= 0 then
				Add(out, (L["Raw %s %+.2f"]):format(key, delta))
			end
		end
	end
	for key, value in pairs(d.effects) do
		Add(out, (L["Proc average %s %+.2f (manual)"]):format(key, value), "info")
	end
	if not saved then
		local estimate = G.Estimate(s, profile, d)
		if estimate then
			Add(out, estimate, "info")
		end
	end
end

function G.Lines(item, s, profile)
	local cfg, out = ns.db.gear, {}
	local full = KeyDown(cfg.details)
	local swaps = G.Swaps(item, s.links)
	local sets = G.Character().sets
	if #swaps > 0 then
		local context = (L["Estimated vs level %d"]):format(s.level + G.OffsetFor(profile))
		if G.Tank(profile) and s.form ~= "bear" then
			context = context .. L[" / shift to Bear for totals"]
		end
		if profile == "pvp" then
			context = L["PvP stat trade-offs / Bear survival and Cat pressure"]
		end
		if cfg.equalEnchants then
			context = context .. L[" / equal enchants"]
		end
		Add(out, context, "info")
		for _, swap in ipairs(swaps) do
			Advice(out, s, item, swap, profile, full)
			local second = cfg.offspec
			if cfg.summary and second ~= "none" and second ~= profile then
				local d = G.Evaluate(s, item, swap, second)
				if d then
					Add(out, G.names[second] .. " - " .. d.verdict, d.status)
				end
			end
		end
	end
	if KeyDown(cfg.secondary) then
		for _, key in ipairs(ns.GEAR_OFFSPECS) do
			local saved = sets[key]
			if saved then
				if saved.level ~= s.level or saved.build ~= s.build then
					Add(out, G.names[key] .. L[" - stale set, save again"], "partial")
				else
					if saved.talents ~= s.talents then
						Add(out, G.names[key] .. L[" uses saved talents"], "info")
					end
					for _, swap in ipairs(G.Swaps(item, saved.links)) do
						if full then
							Add(out, L["Saved baseline"], "info")
							Advice(out, saved, item, swap, key, true, true)
						else
							local d, reason = G.Evaluate(saved, item, swap, key)
							Add(out, L["Saved "] .. G.names[key] .. " / " .. G.SwapName(swap) .. " - " .. (d and d.verdict or reason), d and d.status)
						end
					end
				end
			end
		end
	end
	return out
end

function G.RawLines(item)
	local out = {}
	if not ns.InCombat() then
		for _, swap in ipairs(G.Swaps(item, G.Inventory())) do
			if not swap.missing and not swap.needsMain and #swap.old > 0 then
				Add(out, L["Raw changes only vs "] .. G.SwapName(swap), "partial")
				for key, value in pairs(item.raw) do
					local delta = value - swap.raw[key]
					if delta ~= 0 then
						Add(out, (L["Raw %s %+.2f"]):format(key, delta))
					end
				end
			end
		end
		if #out > 0 then
			return out
		end
	end
	Add(out, L["Stats restricted or unavailable. Item only"], "partial")
	for key, value in pairs(item.raw) do
		if value ~= 0 then
			Add(out, (L["Raw %s %+.2f"]):format(key, value))
		end
	end
	return out
end
