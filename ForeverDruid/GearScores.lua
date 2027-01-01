-- Out-of-combat scenario estimates. Never use incoming averages or proc uptime to pass a floor.
local _, ns = ...
if not ns.supported then return end
local G = ns.gear
local min, max = math.min, math.max
local function Clamp(n) return min(1, max(0, n)) end

-- Swing baselines from WoWSims Forever. Spell cadence, bleed uptime and cleave are editable scenarios.
G.scenarios = {
	raid = { targets = 1, magic = 0, school = "fire" },
	onyxia = { targets = 1, magic = 300, school = "fire" },
	umbrinoth = { targets = 1, magic = 344, school = "fire", splash = 2418 },
	trash = { hit = 1450, swing = 2, targets = 4, magic = 70, school = "nature", mob = "humanoid" },
	magic = { hit = 1800, swing = 2.5, targets = 1, magic = 900, school = "shadow" },
	physical = { hit = 6200, swing = 2.5, targets = 1, magic = 0, school = "fire" },
	farm = { hit = 2500, swing = 2, targets = 1, magic = 0, school = "fire" },
	adds = { hit = 2300, swing = 2.4, targets = 2, magic = 120, school = "arcane" },
}
G.scenarioKeys = { "auto", "raid", "onyxia", "umbrinoth", "physical", "magic", "trash", "farm", "adds" }

function G.Encounter(profile)
	local db = G.Character()
	local name = db.encounter or "auto"
	local school
	for _, key in ipairs(G.schools) do
		if profile == key then school = key end
	end
	if name == "auto" then
		name = school and "magic" or profile == "dungeon" and "trash" or "raid"
	end
	local result = { mob = "unknown", duration = 180, armor = 3731, bleed = 100, splash = 0, piercing = 0, name = name }
	for k, v in pairs(G.scenarios[name]) do result[k] = v end
	for k, v in pairs(G.bossSwings[name] or {}) do result[k] = v end
	result.school = school or result.school
	for k, v in pairs(db.scenario or {}) do result[k] = v end
	if db.scenario and db.scenario.hit then result.peak = db.scenario.peak or result.hit end
	result.peak = max(result.hit, result.peak or result.hit)
	return result
end

function G.Floors(profile)
	local db = G.Character()
	db.floors = db.floors or {}
	db.floors[profile] = db.floors[profile] or {}
	return db.floors[profile]
end

-- Compare percentages of outcomes, not percentages of item stats. A point of hit after cap
-- no longer moves the attack table. Avoidance has no place in guaranteed burst health.
local function Percent(new, old)
	if new and old and old > 0 then return 100 * (new / old - 1) end
	return 0
end

local function Survival(s, d, e, offset, a)
	if not (s.hp and s.armor and s.defense and s.dodge) then return end
	local hp, armor = s.hp + (d.hp or 0), s.armor + (d.armor or 0)
	local level = s.level + offset
	local dr = a.dr and a.dr / 100
	if s.form ~= "bear" or not dr or hp <= 0 then return end
	if (e.magic > 0 and not s[e.school]) or (e.splash > 0 and not s.shadow) then return end
	local miss, crit = G.DefenseTable(s.defense + (d.defense or 0), level)
	local avoid = Clamp((max(0, s.dodge + (d.dodge or 0) - offset * 0.2) + miss) / 100)
	crit = min(1 - avoid, crit / 100)
	local crush = offset >= 3 and min(1 - avoid - crit, (e.crush or 15) / 100) or 0
	local function Magic(school)
		local resist = (s[school] or 0) + (d[school] or 0) - e.piercing
		return 1 - 0.75 * Clamp(resist / (5 * level))
	end
	local fraction = Magic(e.school)
	local physical = e.hit * (1 - dr) * e.targets / e.swing
	a.armor, a.hp, a.avoid, a.crush, a.risk = armor, hp, avoid * 100, crush * 100, crit * 100
	a.physical = physical * (1 - avoid + crit + 0.5 * crush)
	a.magic = e.magic * fraction
	a.magicEH = hp / fraction
	a.dtps = a.physical + a.magic
	a.ttd = hp / max(1, a.dtps)
	a.burst = 2 * e.peak * (1 - dr) * (crit > 0 and 2 or crush > 0 and 1.5 or 1) + e.magic * 2 * fraction
		+ e.splash * Magic("shadow")
	a.margin = hp - a.burst
	a.blended = hp * (e.hit * e.targets / e.swing + e.magic) / max(1, physical + a.magic)
	a.toughness = hp / (1 - dr)
end

-- EV-0041 rounds the endpoints of the form's damage range before adding
-- attack power and flat weapon damage. Empty weapon slots use base damage 1.
local function Paw(dps, speed)
	local mean = dps * speed
	return (max(1, math.floor(mean * 0.8)) + max(1, math.floor(mean * 1.2 + 0.5))) / 2
end

local function Attacks(s, d, a, e, offset)
	if not (s.ap and s.crit and s.hit and s.exp) then return end
	local r = s.ranks or {}
	local function T(k) return r[k] or 0 end
	local hit, exp = s.hit + (d.hit or 0), s.exp + (d.exp or 0)
	local c = G.Caps(s.level, offset, (s.skill or s.level * 5) + (d.skill or 0))
	local crit = Clamp((s.crit + (d.crit or 0) - c.suppression) / 100)
	local avoid = (max(0, c.hit - hit) + max(0, c.dodge - exp)) / 100
	local behind, front = Clamp(1 - avoid), Clamp(1 - avoid - max(0, c.parry - exp) / 100)
	local haste = max(0.1, 1 + ((s.haste or 0) + (d.haste or 0)) / 100)
	local armor = max(0, e.armor - (s.penetration or 0) - (d.penetration or 0))
	local physical = max(0.25, (400 + 85 * s.level) / (armor + 400 + 85 * s.level)) * (1 + 0.02 * T("naturalist"))
	local weapon = max(0, (s.weapon or 0) + (d.dps or 0))
	local flat = (s.flat or 0) + (d.weaponDamage or 0) + (d.raw and d.raw.flatDamage or 0)
	local ap = s.ap + (s.versus and s.versus[e.mob] or 0)
	local paw = Paw(weapon, 2.5) + max(0, ap + (d.targetBear or 0)) * 2.5 / 14 + flat
	local fury, rt = 1 + 0.05 * T("savageFury"), 1 + 0.03 * T("rendAndTear") * e.bleed / 100
	local special = 1 + crit * (1 + 0.1 * T("naturalInstinct"))
	local glance = c.glance / 100
	local diff = (s.level + offset) * 5 - (s.skill or s.level * 5) - (d.skill or 0)
	local glancing = (min(0.91, max(0.01, 1.3 - 0.05 * diff)) + min(0.99, max(0.2, 1.2 - 0.03 * diff))) / 2
	local function White(land, block)
		return max(0, land - min(glance, land) * (1 - glancing) - block * 0.3
			+ min(crit, max(0, land - glance - block)))
	end
	local land = max(0, front - c.block * 0.003)
	local scale = 2.15 * physical
	local ability = scale * rt * special * land
	a.maul = (paw + 128) * ability * fury * 1.2
	a.swipe = (83 + 0.03 * (ap + (d.targetBear or 0))) * ability * fury * (1 + 0.10 * T("feralInstinct")) * 1.75
	a.bite = T("primalBite") > 0 and (paw + 77) * ability * 2.1 or 0
	a.lacerate = T("lacerate") > 0 and paw * ability * 1.5 or 0
	local dot = T("lacerate") > 0 and 15 * 5 / 3 * 2.3 * 2.15 * rt * special * (1 + 0.02 * T("genesis"))
		* (1 + 0.02 * T("naturalist")) or 0
	local swing = haste / 2.5
	a.white = paw * scale * White(front, c.block / 100)
	a.land = front * 100
	-- Stationary steady state at five stacks. Reserve globals for Bite and maintaining Lacerate.
	local biteRate = a.bite > 0 and 1 / 6 or 0
	local lacRate = a.lacerate > 0 and 1 / 12 or 0
	local swipeRate = max(0, 1 / 1.5 - biteRate - lacRate)
	local idol = (s.idol or 0) + (d.idol or 0)
	local gcdCost = (20 - T("ferocity")) * biteRate + max(0, 15 - T("shreddingAttacks")) * lacRate
		+ (20 - T("ferocity") - idol) * swipeRate
	local level = s.level + offset
	-- Incoming rage uses pre-armor damage after the attack-table outcome. The
	-- simulator interpolates assumed reduction from 38% at 59 to 40% at 63.
	local taken = e.hit * e.targets / e.swing * (1 + ((a.risk or 0) + 0.5 * (a.crush or 0) - (a.avoid or 0)) / 100)
	local assumed = 0.38 + 0.02 * Clamp((level - 59) / 4)
	local conversion = 0.0091107836 * level ^ 2 + 3.225598133 * level + 4.2652911
	local incoming = 2.5 * (1 - assumed) * (taken + 2 * e.magic) / conversion
	local dodges = Clamp(((s.dodge or 0) + (d.dodge or 0) - offset * 0.2) / 100)
	local reaction = dodges * T("naturalReaction") * e.targets / e.swing
	local whiteCrit = min(crit, max(0, front - glance - c.block / 100))
	local whiteRage = swing * 11.25 * (front + whiteCrit)
	local maulCost = swing * (15 - T("ferocity") - idol)
	local queue, uptime, frenzy, income = 0, 1, 0, 0
	-- Estimate crit-triggered income using the same queue share and globals we can afford.
	for _ = 1, 5 do
		local specials = swing * queue + uptime * (swipeRate * min(3, e.targets) + biteRate + lacRate)
		frenzy = 2.5 * T("bloodFrenzy") * (specials * front * crit + swing * (1 - queue) * whiteCrit)
		income = incoming + reaction + frenzy
		queue = Clamp((income + whiteRage - gcdCost) / max(0.1, maulCost + whiteRage))
		uptime = Clamp((income + (1 - queue) * whiteRage - maulCost * queue) / max(0.1, gcdCost))
	end
	a.rage = income + (1 - queue) * whiteRage
	a.maulShare = queue * 100
	a.whiteTPS, a.maulTPS = swing * a.white * (1 - queue), swing * a.maul * queue
	a.swipeTPS, a.biteTPS = uptime * a.swipe * swipeRate * min(3, e.targets), uptime * a.bite * biteRate
	a.lacerateTPS = uptime * (a.lacerate * lacRate + dot)
	-- Only actually gained talent rage creates threat. Blood Frenzy is unscaled
	-- (EV-0035). Approximate overflow by the share of total income we can spend.
	local spent = maulCost * queue + gcdCost * uptime
	a.rageTPS = 5 * (frenzy + 2.15 * reaction) * Clamp(spent / max(0.01, a.rage))
	a.tps = a.whiteTPS + a.maulTPS + a.swipeTPS + a.biteTPS + a.lacerateTPS + a.rageTPS
	local catPaw = Paw(weapon, 1) + max(0, ap + (d.targetCat or 0)) / 14 + flat
	local shred = 2 * (catPaw + 80) * physical * behind * fury * rt * special
	a.builder = shred * 10 / max(1, 60 - 6 * T("shreddingAttacks"))
	a.catDps = catPaw * haste * physical * White(behind, 0) + a.builder
	a.combo = behind * (1 + 0.5 * T("bloodFrenzy") * crit) * 10 / max(1, 60 - 6 * T("shreddingAttacks"))
end

function G.Metrics(s, d, profile)
	local e, offset = G.Encounter(profile), G.OffsetFor(profile)
	local a = { dr = d.after.dr }
	Survival(s, d, e, offset, a)
	Attacks(s, d, a, e, offset)
	return a
end

local function Base(s, d, profile)
	local zero = { after = { dr = d.oldDR } }
	return G.Metrics(s, zero, profile)
end

local roleWeights = {
	bear = { 0.5, 0.35, 0.15, 0 }, dungeon = { 0.25, 0.25, 0.5, 0 }, threat = { 0.1, 0.1, 0.8, 0 },
	health = { 0.85, 0.15, 0, 0 }, hybrid = { 0.28, 0.22, 0.20, 0.30 }, cat = { 0, 0, 0, 1 },
	pvp = { 0.5, 0.1, 0, 0.4 }, farm = { 0.15, 0.1, 0.75, 0 }, adds = { 0.25, 0.20, 0.25, 0.30 },
}
local function EffectValue(d, profile)
	if d.manual then return 0 end
	local stats = G.Empty()
	local shield, reduction, extra = 0, 0, 0
	for k, v in pairs(d.effects) do
		if k == "shield" then shield = v
		elseif k == "reduction" then reduction = v
		elseif k == "extra" then extra = v
		elseif k == "armor" then stats.flatArmor = stats.flatArmor + v
		elseif stats[k] then stats[k] = stats[k] + v end
	end
	local v = G.Values(stats)
	if profile == "healer" or profile == "balance" then
		return (profile == "healer" and v.healing or v.spellDamage) / 10 + v.mp5 / 5 + (v.spellCritPct or 0)
			+ (profile == "balance" and v.spellHitPct or 0)
	end
	local offense = extra * 100 + (profile == "cat" and v.cat or v.bear) / 20 + (v.critPct or 0) * 0.7 + (v.hastePct or 0)
	local defense = ((v.health or 0) + shield + reduction * 2) / 100 + v.armor / 200 + (v.dodgePct or 0)
	return profile == "cat" and offense or defense + 0.3 * offense
end

function G.Score(s, d, profile)
	local before, after = Base(s, d, profile), G.Metrics(s, d, profile)
	d.beforeModel, d.model = before, after
	local a = d.after
	local e = G.Encounter(profile)
	local hp = Percent(s.hp and s.hp + (d.hp or 0), s.hp)
	local burst = Percent(after.blended, before.blended)
	if not after.blended then burst = hp + (d.armor or 0) / 200 end
	local survival = Percent(after.ttd, before.ttd)
	if not after.ttd then survival = (d.avoid or 0) + hp end
	local threat, cat = Percent(after.tps, before.tps), Percent(after.catDps, before.catDps)
	local mode = profile == "bear" and (e.name == "farm" or e.name == "adds") and e.name or profile
	local w = roleWeights[mode] or roleWeights.bear
	local score = burst * w[1] + survival * w[2] + threat * w[3] + cat * w[4]
	if profile == "healer" or profile == "balance" then
		local r = s.ranks or {}
		local sustain = (d.mp5 + d.spi * (r.reflection or 0) / 18 + d.mana * 5 / e.duration) / 5
		local throughput = (d.spellCrit or 0) * (0.5 + (r.vengeance or 0) / 10) + (d.haste or 0)
		if profile == "healer" then
			score = d.healing * (1 + 0.02 * (r.giftOfNature or 0)) / 10 + sustain + (d.spellCrit or 0) * 0.4 + (d.haste or 0)
		else
			local hit = d.useSpellHit or 0
			score = (d.targetDamage + 0.5 * (d.raw.arcanePower + d.raw.naturePower)) / 10 + throughput + sustain * 0.4 + hit
		end
	elseif profile == "pvp" then
		score = hp * 0.6 + (d.armor or 0) / 350 + (d.cat or 0) / 30 + (d.crit or 0) + (d.dodge or 0)
	elseif not roleWeights[profile] then
		score = score + 0.5 * Percent(after.magicEH, before.magicEH)
	end
	local proc = next(d.effects) and EffectValue(d, profile) or 0
	d.score = score + proc
	d.components = { burst = burst, survival = survival, threat = threat, cat = cat,
		mitigation = Percent(100 - (d.oldDR or 0), 100 - (a.dr or 0)), avoidance = d.avoid or 0, proc = proc }
	d.violations, d.shortfall = {}, 0
	for key, n in pairs(G.Floors(profile)) do
		if n > 0 and (not a[key] or a[key] + 1e-6 < n) then
			d.violations[#d.violations + 1] = key
			d.shortfall = d.shortfall + (n - (a[key] or 0)) / n
		end
	end
	local entry = G.Character().weights[profile]
	if entry and not d.missing and not next(d.flags) and entry.source == G.Fingerprint(s, profile) then
		d.ep = G.Points(entry, d)
		-- Keep EP and percent scores on distinct scales. Resolve mixed swaps with the imported weights.
		if d.ep then d.score = d.ep end
	end
	G.ApplyMeasurements(s, profile, before, after)
end
