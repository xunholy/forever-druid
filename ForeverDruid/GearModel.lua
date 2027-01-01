-- Read the sheet once outside combat. Apply only the difference between the two items:
-- the sheet already includes the player's gear, form, buffs and passive talents.
local _, ns = ...
if not ns.supported then
	return
end
local G = ns.gear
local Num = G.Num
local min, max = math.min, math.max

local function Number(fn, ...)
	return Num(ns.SafeReadable(fn, ...))
end

local function Defense()
	local base, bonus = UnitDefenseSkill("player")
	if Num(base) and Num(bonus) then
		return base + bonus
	end
end

local function Armor()
	local _, effective = UnitArmor("player")
	return effective
end

local function Resistance(school)
	local _, _, effective = UnitResistance("player", school)
	return effective
end

local function AttackPower()
	local base, pos, neg = UnitAttackPower("player")
	if Num(base) and Num(pos) and Num(neg) then
		return base + pos + neg
	end
end

local function Skill()
	local info = C_SkillInfo and ns.SafeReadable(C_SkillInfo.GetSkillLineInfoByID, 3014)
	if info and Num(info.rank) and Num(info.modifier) then
		return info.rank + info.modifier
	end
end

local cached
function G.Invalidate()
	cached = nil
	if ns.db and ns.db.gear then
		ns.Fire("FD_GEAR_DIRTY")
	end
end

for _, event in ipairs({ "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP", "PLAYER_ENTERING_WORLD",
	"PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "TRAIT_CONFIG_UPDATED", "PLAYER_TALENT_UPDATE",
	"ACTIVE_PLAYER_SPECIALIZATION_CHANGED", "COMBAT_RATING_UPDATE", "SKILL_LINES_CHANGED",
	"UPDATE_SHAPESHIFT_FORM", "PLAYER_DAMAGE_DONE_MODS" }) do
	ns.On(event, G.Invalidate)
end
-- Loading an unrelated item or refreshing an aura must not cancel a long search.
-- The next work batch compares the refreshed sheet with the original one.
local function RefreshSheet()
	cached = nil
	if G.Refresh then G.Refresh() end
end
ns.On("GET_ITEM_INFO_RECEIVED", RefreshSheet)
ns.OnUnit("UNIT_AURA", "player", RefreshSheet)
for _, event in ipairs({ "UNIT_STATS", "UNIT_RESISTANCES", "UNIT_MAXHEALTH", "UNIT_ATTACK_POWER" }) do
	ns.OnUnit(event, "player", G.Invalidate)
end
ns.Listen("FD_FORM_CHANGED", G.Invalidate)
ns.Listen("FD_SPELLS_CHANGED", G.Invalidate)

function G.Restricted()
	return ns.InCombat() or ns.SecretPredicate("ShouldUnitStatsBeSecret") ~= false
end

local function TraitData()
	local points, digits = {}, {}
	for tree, nodes in ipairs(G.trees) do
		local row = {}
		for _, v in ipairs(nodes) do
			local rank = ns.TalentRank(v[5], v[2], v[3])
			if not rank or rank < 0 or rank > v[4] then
				return nil
			end
			points[v[1]], row[#row + 1] = rank, rank
		end
		digits[tree] = table.concat(row):gsub("0+$", "")
	end
	return points, (table.concat(digits, "-"):gsub("-+$", ""))
end

function G.Snapshot()
	if G.Restricted() then
		G.Invalidate()
		return nil
	end
	if cached then
		return cached
	end
	local level, links = Number(UnitLevel, "player"), G.Inventory()
	if not level or not links then
		return nil
	end
	local signature = ns.TalentSignature()
	local ranks, talentString = TraitData()
	if not signature or not ranks then
		return nil
	end
	local rating, modifier = Number(GetCombatRatingBonus, 6), Number(GetHitModifier)
	local _, build = GetBuildInfo()
	local s = {
		level = level, build = build, links = links, form = ns.GetForm(),
		thick = ranks.thickHide, wild = ranks.heartOfTheWild, talents = signature,
		ranks = ranks, talentString = talentString, haste = Number(GetMeleeHaste),
		mana = Number(UnitPowerMax, "player", Enum.PowerType.Mana), healing = Number(GetSpellBonusHealing),
		spellCrit = Number(GetSpellCritChance), spellPower = Number(GetSpellBonusDamage, 4),
		arcanePower = Number(GetSpellBonusDamage, 7), faction = ns.SafeReadable(UnitFactionGroup, "player"),
		hp = Number(UnitHealthMax, "player"), armor = Number(Armor), defense = Number(Defense),
		dodge = Number(GetDodgeChance), hit = rating and modifier and rating + modifier,
		exp = Number(GetExpertise), crit = Number(GetCritChance), ap = Number(AttackPower), skill = Skill(),
	}
	local spellRating, spellMod = Number(GetCombatRatingBonus, 8), Number(GetSpellHitModifier)
	s.spellHit = spellRating and spellMod and spellRating + spellMod
	local main = links[16] and G.Item(links[16])
	local relic = links[18] and G.Item(links[18])
	s.idol = relic and relic.id == 23198 and 2 or 0
	s.penetration, s.versus, s.flat = 0, G.TargetBonuses(links), 0
	for _, link in pairs(links) do
		local item = G.Item(link)
		if item then
			s.penetration = s.penetration + item.raw.penetration
			s.flat = s.flat + item.raw.flatDamage
		end
	end
	s.weapon = main and main.raw.dps
	s.flat = s.flat + (main and main.raw.weaponDamage or 0)
	for i, key in ipairs(G.schools) do
		s[key] = Number(Resistance, i + 1)
	end
	if s.hp and s.armor and s.defense and s.dodge and s.hit and s.exp and s.crit then
		cached = s
	end
	return s
end

-- The baseline is kept separate from settings, so sharing a profile never shares equipment.
function G.Character()
	local db = ns.global
	db.gear = db.gear or {}
	db.gear[ns.charKey] = db.gear[ns.charKey] or { sets = {}, weights = {}, effects = {} }
	return db.gear[ns.charKey]
end

function G.Offset()
	return math.floor(ns.db.gear.offset + 0.5)
end

-- PaperDollFrameStats (Camelot) and WoWSims Forever's newAttackTableHand. The profile
-- chooses front or rear attacks. These are PvE estimates, not a boss-specific combat log.
function G.Caps(level, offset, skill)
	local diff = (level + offset) * 5 - skill
	local base = max(offset * 5, diff)
	return {
		defense = (level + offset) * 5 + 125, spellHit = offset >= 3 and 17 or 4 + offset,
		hit = max(0, 5 + diff * (diff > 10 and 0.2 or 0.1)),
		dodge = max(0, 5 + diff * 0.1),
		parry = 5 + base * (base > 10 and 0.6 or 0.1),
		glance = min(100, 10 + base * 2), block = min(5, max(0, 5 + diff * 0.1)),
		-- Estimate the ceiling with the full aura-crit suppression against bosses.
		suppression = base * 0.2 + (offset >= 3 and 1.8 or 0),
	}
end

function G.WhiteCap(caps, hit, exp, front)
	if hit and exp then
		local frontal = front and (max(0, caps.parry - exp) + caps.block) or 0
		return max(0, 100 - caps.glance - max(0, caps.hit - hit) - max(0, caps.dodge - exp) - frontal + caps.suppression)
	end
end

local function Reduction(armor, target)
	local fraction = C_PaperDollInfo and Number(C_PaperDollInfo.GetArmorEffectiveness, armor, target)
	if fraction and fraction >= 0 and fraction <= 1 then
		return min(0.75, fraction)
	end
end

local function Total(value, change)
	if value and change then
		return value + change
	end
end

local function Difference(a, b)
	if a and b then
		return a - b
	end
end

function G.DefenseTable(skill, target)
	local diff = (skill - target * 5) * 0.04
	return min(100, max(0, 5 + diff)), min(100, max(0, 5 - diff))
end

local function DefenseChanges(s, d, after, offset)
	local target = s.level + offset
	local base = 5 * s.level
	local thick
	if s.defense and d.defense then
		after.defense = s.defense + d.defense
		thick = s.thick * (max(0, after.defense - base) - max(0, s.defense - base))
		local oldMiss, oldCrit = G.DefenseTable(s.defense, target)
		after.miss, after.vulnerable = G.DefenseTable(after.defense, target)
		d.miss, d.vulnerable = after.miss - oldMiss, after.vulnerable - oldCrit
		d.dodge = Total(d.dodge, d.defense * 0.04)
		d.avoid = Total(d.dodge, d.miss)
		after.dodge = Total(s.dodge, d.dodge)
		local dodge = after.dodge and max(0, after.dodge - offset * 0.2)
		after.avoid = Total(dodge, after.miss)
		if s.dodge then
			d.avoid = Difference(after.avoid, max(0, s.dodge - offset * 0.2) + oldMiss)
		end
	elseif d.defense == 0 or s.thick == 0 then
		thick = 0
	else
		d.dodge = nil
	end
	-- EV-0037: scale base and bonus item armor once. Agility and temporary buffs are separate.
	if thick and s.level >= 10 then
		local scale = s.level >= 40 and 4.6 or 2.8
		d.armor = (d.raw.armor + d.raw.bonusArmor + thick) * scale + d.raw.agi * 2 + d.raw.flatArmor
	end
	if s.form ~= "bear" or not d.armor then
		return
	end
	after.armor, after.hp = Total(s.armor, d.armor), Total(s.hp, d.hp)
	if after.armor and after.armor > 0 then
		local before, projected = Reduction(s.armor, target), Reduction(after.armor, target)
		if before and projected then
			d.oldDR = before * 100
			after.dr, d.dr = projected * 100, (projected - before) * 100
			if after.hp and s.hp > 0 then
				after.eh = after.hp / (1 - projected)
				d.eh = after.eh - s.hp / (1 - before)
				d.ehPct = 100 * d.eh / (after.eh - d.eh)
			end
		end
	end
end

-- Compare the usable parts, even if the cap itself moved (e.g. a weapon skill change).
local function Usable(before, after, oldCap, newCap)
	if before and after then
		return max(0, oldCap - before) - max(0, newCap - after)
	end
end

function G.Project(s, candidate, old, offset)
	local intScale = 1 + 0.02 * s.wild
	local a, b = G.Values(candidate, intScale), G.Values(old, intScale)
	local raw = G.Add(G.Add(G.Empty(), candidate, 1), old, -1)
	local after = {}
	local d = { raw = raw, after = after, missing = next(a.raw) ~= nil or next(b.raw) ~= nil }
	for key, field in pairs({ hit = "hitPct", exp = "expertise", crit = "critPct", dodge = "dodgePct",
		defense = "defense", haste = "hastePct", spellCrit = "spellCritPct", spellHit = "spellHitPct" }) do
		d[key] = Difference(a[field], b[field])
	end
	d.hp = Difference(a.health, b.health)
	if d.hp then
		d.hp = (d.hp - raw.health) * (1 + 0.04 * s.wild) + raw.health
	end
	d.bear = a.bear - b.bear
	d.cat = a.cat - b.cat + 2 * raw.str * 0.02 * s.wild
	d.mana, d.healing, d.damage = a.mana - b.mana, a.healing - b.healing, a.spellDamage - b.spellDamage
	for _, key in ipairs(G.schools) do
		d[key] = raw[key]
		after[key] = Total(s[key], raw[key])
	end
	local ranks = s.ranks or {}
	local intellect = raw.int * intScale
	d.healing = d.healing + intellect * (({ 0.12, 0.25 })[ranks.naturalInstinct] or 0)
	d.dps, d.skill, d.mp5 = raw.dps, raw.skill, raw.mp5
	d.spi = raw.spi * (1 + 0.05 * (ranks.livingSpirit or 0))
	d.penetration, d.weaponDamage = raw.penetration, raw.weaponDamage
	after.haste, after.mana = Total(s.haste, d.haste), Total(s.mana, d.mana)
	after.healing, after.spellCrit = Total(s.healing, d.healing), Total(s.spellCrit, d.spellCrit)
	after.spellHit, after.weapon = Total(s.spellHit, d.spellHit), Total(s.weapon, d.dps)
	if s.form == "bear" then
		after.bear = Total(s.ap, d.bear)
	elseif s.form == "cat" then
		after.cat = Total(s.ap, d.cat)
	end
	DefenseChanges(s, d, after, offset)
	local skill = s.skill or 5 * s.level
	local caps = G.Caps(s.level, offset, skill)
	local new = G.Caps(s.level, offset, skill + raw.skill)
	d.caps, after.caps, after.skill = caps, new, Total(s.skill, d.skill)
	d.useSpellHit = Usable(s.spellHit, after.spellHit, caps.spellHit, new.spellHit)
	if not d.useSpellHit and d.spellHit == 0 then d.useSpellHit = 0 end
	after.hit, after.exp, after.crit = Total(s.hit, d.hit), Total(s.exp, d.exp), Total(s.crit, d.crit)
	d.useHit = Usable(s.hit, after.hit, caps.hit, new.hit)
	d.rear = Usable(s.exp, after.exp, caps.dodge, new.dodge)
	d.parry = Usable(s.exp, after.exp, caps.parry, new.parry)
	d.front = Total(d.rear, d.parry)
	return d
end
