-- Local, bounded records. Inputs are numbers or WoWSims Pawn v1 scales, never Lua.
local _, ns = ...
if not ns.supported then return end
local G, L = ns.gear, ns.L
local min, max = math.min, math.max
local pawn = {
	Strength = "str", Agility = "agi", Stamina = "sta", Intellect = "int", Spirit = "spi", Mp5 = "mp5",
	Ap = "ap", FeralAp = "feral", ExpertiseRating = "expertise", Armor = "armor", DodgeRating = "dodge",
	Healing = "healing", SpellDamage = "spellDamage", ArcaneSpellDamage = "arcanePower", NatureSpellDamage = "naturePower",
	HitRating = "hit", CritRating = "crit", HasteRating = "haste", SpellPenetration = "pierce", ArmorPenetration = "penetration",
	DefenseRating = "defense", ArcaneResist = "arcane", FireResist = "fire", FrostResist = "frost", NatureResist = "nature",
	ShadowResist = "shadow", MeleeDps = "dps", BonusArmor = "bonusArmor", Health = "health", Mana = "mana",
}
local function Bound(v, limit)
	local n = tonumber(v)
	if n and n == n and math.abs(n) <= limit then return n end
end

function G.Pawn(s, profile, text)
	if #text > 4096 then return false end
	local body = text:match('^%s*%(%s*Pawn:%s*v1:%s*"[^"]+"%s*:%s*Class=Druid,(.+)%)%s*$')
	if not body then return false end
	if body:match("^%s*,") or body:match(",%s*$") or body:match(",%s*,") then return false end
	local weights, seen = {}, {}
	for part in body:gmatch("[^,]+") do
		local name, v = part:match("^%s*([%a%d]+)%s*=%s*([+-]?[%d%.]+)%s*$")
		local key, n = pawn[name], Bound(v, 100000)
		if not key or not n or seen[key] then return false end
		seen[key] = true
		if n ~= 0 then weights[key] = n end
	end
	if not next(weights) then return false end
	G.Character().weights[profile] = { source = G.Fingerprint(s, profile), raw = true, values = weights }
	return true
end

-- WoWSims exports these Pawn coefficients per displayed percentage point, not per
-- rating. Convert just the rating itself, so Agility and Defense cannot be counted twice.
local percentRating = { hit = true, crit = true, haste = true, expertise = true, dodge = true }
function G.Points(entry, d)
	local total = 0
	for key, weight in pairs(entry.values) do
		local value = d[key]
		if entry.raw then
			local casting = d.profile == "balance" or d.profile == "healer"
			local stat = casting and (key == "hit" and "spellHit" or key == "crit" and "spellCrit") or key
			value = d.raw[stat]
			if percentRating[key] then
				local pct = G.FromRating(stat, math.abs(value))
				if not pct then return nil end
				value = (value < 0 and -pct or pct) + (d.raw[stat .. "Bonus"] or 0)
			end
			if key == "hit" and d.profile == "balance" then
				value = d.useSpellHit
			elseif key == "hit" and d.hit and d.hit ~= 0 and d.useHit and d.profile ~= "pvp" and not casting then
				value = value * min(1, math.abs(d.useHit / d.hit))
			elseif key == "expertise" and d.exp and d.exp ~= 0 and d.rear and d.profile ~= "pvp" then
				local effective = G.Tank(d.profile) and max(math.abs(d.rear), math.abs(d.parry)) or math.abs(d.rear)
				value = value * min(1, effective / math.abs(d.exp))
			elseif key == "ap" and not entry.values.feral then
				value = value + d.raw.feral
			elseif key == "armor" and not entry.values.bonusArmor then
				value = value + d.raw.bonusArmor
			end
			if (key == "bonusArmor" or key == "armor") and d.dr == 0 then value = 0 end
		end
		if key == "spellHit" and d.profile == "balance" then value = d.useSpellHit end
		if not value then return nil end
		if key == "ap" or key == "bear" or key == "cat" then value = value + d.versusAP end
		if key == "spellDamage" or key == "damage" then value = value + d.versusSpell end
		total = total + value * weight
	end
	return total
end

G.floorLimits = { hp = 1000000, armor = 1000000, defense = 5000, hit = 100, exp = 100, avoid = 100,
	dodge = 100, eh = 10000000, fire = 5000, frost = 5000, arcane = 5000, shadow = 5000, nature = 5000 }
G.scenarioLimits = { hit = 1000000, peak = 1000000, crush = 100, targets = 40, swing = 60, magic = 100000, armor = 100000, bleed = 100,
	duration = 3600, splash = 100000, piercing = 1000 }
local measures = { tps = 1000000, dtps = 1000000, dps = 1000000, rage = 1000, dodge = 100, miss = 100,
	crit = 100, uptime = 100, seconds = 86400, swings = 1000000, hits = 1000000, proc = 100000000 }

local creatures = { beast = true, demon = true, dragonkin = true, elemental = true, giant = true,
	humanoid = true, mechanical = true, undead = true, unknown = true }
function G.Fields(text, limits)
	if #text > 1024 then return nil end
	local fields = {}
	for token in text:gmatch("%S+") do
		local k, v = token:match("^(%a+)=([%w%.]+)$")
		if not k or fields[k] then return nil end
		if limits == G.scenarioLimits and k == "mob" and creatures[v] then
			fields[k] = v
		elseif limits == G.scenarioLimits and k == "school" and G.floorLimits[v] and G.Tank(v) then
			fields[k] = v
		else
			local n = limits[k] and Bound(v, limits[k])
			if not n or n < 0 or (k == "swing" and n < 0.1) or ((k == "duration" or k == "targets") and n < 1)
				or (k == "targets" and n % 1 ~= 0) then return nil end
			fields[k] = n
		end
	end
	if next(fields) then return fields end
end

local function Record(row)
	local db = G.Character()
	db.history = db.history or {}
	row.when = ns.SafeReadable(GetServerTime) or math.floor(GetTime())
	table.insert(db.history, 1, row)
	db.history[31] = nil
end

function G.Measure(s, profile, text)
	local values = G.Fields(text, measures)
	if not values or (values.proc and (values.proc < 1 or values.proc % 1 ~= 0 or not values.uptime))
			or (values.uptime and not values.proc) then return false end
	if (values.seconds and values.seconds <= 0) or (values.hits and values.swings and values.hits > values.swings)
			or ((values.dodge or 0) + (values.miss or 0) + (values.crit or 0) > 100.001) then return false end
	local db = G.Character()
	db.measured = db.measured or {}
	db.measured[profile] = { source = G.Fingerprint(s, profile), values = values }
	Record({ label = G.names[profile] .. " / " .. L["Imported"], values = values })
	return true
end

function G.ApplyMeasurements(s, profile, before, after)
	local db = G.Character()
	local sample = db.measured and db.measured[profile]
	if not sample or sample.source ~= G.Fingerprint(s, profile) then return end
	for key, stat in pairs({ tps = "tps", dtps = "dtps", rage = "rage", dps = "catDps" }) do
		local relevant = key == "dps" and s.form == "cat" or key ~= "dps" and s.form == "bear"
		if relevant and after[stat] and sample.values[key] and sample.values[key] > 0 and before[stat] and before[stat] > 0 then
			local scale = sample.values[key] / before[stat]
			after[stat] = after[stat] * scale
			before[stat] = sample.values[key]
			after.adjusted = true
			if stat == "dtps" and before.hp and after.hp then
				after.ttd, before.ttd = after.hp / max(1, after.dtps), before.hp / max(1, before.dtps)
			end
		end
	end
end

local function Summary(values)
	local parts = {}
	for k, n in pairs(values) do
		if type(n) == "number" then parts[#parts + 1] = ("%s %.2f"):format(L[k], n) end
	end
	table.sort(parts)
	return table.concat(parts, " / ")
end
G.Summary = Summary

function G.History()
	local rows = {}
	for _, row in ipairs(G.Character().history or {}) do
		rows[#rows + 1] = date("%d %b %H:%M", row.when) .. "  " .. row.label
		rows[#rows + 1] = row.text or Summary(row.values)
	end
	if #rows == 0 then rows[1] = L["Enable local history, use /fd gear check or import a measurement."] end
	return rows
end

local reference, pending, fight
local tracked = { "hp", "armor", "defense", "hit", "exp", "crit", "dodge", "ap" }
local function Compare(old, s, profile)
	if old.form ~= s.form or old.talents ~= s.talents or old.level ~= s.level then
		return { L["Form, level or talents changed. Repeat the check with matching conditions."] }
	end
	local before, current = {}, {}
	for _, slot in ipairs(G.slots) do
		local b, a = old.links[slot], s.links[slot]
		before[slot], current[slot] = G.Item(b), G.Item(a)
		if (b and not before[slot]) or (a and not current[slot]) then return { L["Items still loading"] } end
	end
	local d = G.Loadout(old, before, current, profile)
	if not d then return { L["Cannot verify this swap"] } end
	local rows = { L["Stat / predicted change / measured change / error"] }
	if next(d.flags) or d.missing then rows[#rows + 1] = L["Some item effects are unknown."] end
	for _, k in ipairs(tracked) do
		local delta = k == "ap" and (s.form == "cat" and d.cat or s.form == "bear" and d.bear) or d[k]
		if old[k] and s[k] and delta and (k ~= "armor" and k ~= "hp" or s.form == "bear") then
			local actual = s[k] - old[k]
			rows[#rows + 1] = ("%s / %+.2f / %+.2f / %+.2f"):format(L[k], delta, actual, actual - delta)
		end
	end
	return rows
end

function G.Track(s, profile, watch)
	reference, pending = s, watch and profile or nil
	if watch then ns.Print(L["Equip the item out of combat with matching form and buffs."]) end
end

local function EquipmentChanged()
	if not ns.db or not (ns.db.gear.record or pending) or G.Restricted() then return end
	local s = G.Snapshot()
	if not s then return end
	local profile = pending or G.Profile()
	if profile == "classic" then profile = "bear" end
	if reference then
		local changed = false
		for _, slot in ipairs(G.slots) do
			if reference.links[slot] ~= s.links[slot] then changed = true break end
		end
		if not changed then return end
		local rows = Compare(reference, s, profile)
		Record({ label = G.names[profile] .. " / " .. L["Swap"], text = table.concat(rows, "\n") })
		if pending then G.Results(L["Verify equipment"], rows) end
	end
	G.Track(s, profile)
end
ns.On("PLAYER_EQUIPMENT_CHANGED", function()
	ns.Debounce("gear-history", 0.6, EquipmentChanged)
end)
ns.Listen("FD_LOGIN", function()
	if ns.db.gear.record then ns.Debounce("gear-start", 1, function() reference = G.Snapshot() end) end
end)

-- Count readable threat transitions. Never sample hidden combat resources or aura lists.
local function Threat()
	if not fight then return end
	local status = G.Num(ns.SafeReadable(UnitThreatSituation, "player", "target"))
	if not status then fight.last = nil return end
	if fight.last and fight.last >= 2 and status < 2 then fight.losses = fight.losses + 1 end
	fight.last, fight.samples = status, fight.samples + 1
end
ns.On("PLAYER_REGEN_DISABLED", function()
	pending, reference = nil, nil
	if ns.db.gear.record then
		fight = { start = GetTime(), samples = 0, losses = 0 }
		Threat()
	end
end)
ns.On("UNIT_THREAT_SITUATION_UPDATE", Threat)
ns.On("PLAYER_TARGET_CHANGED", function() if fight then fight.last = nil end end)
ns.On("PLAYER_REGEN_ENABLED", function()
	if fight and ns.db.gear.record then
		local stats = { seconds = GetTime() - fight.start, samples = fight.samples }
		if fight.samples > 0 then stats.losses = fight.losses end
		Record({ label = L["Target threat"], values = stats })
		ns.Debounce("gear-start", 1, function() reference = G.Snapshot() end)
	end
	fight = nil
end)
