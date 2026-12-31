-- Item tooltips: what an item's stats come to for a druid, and the change against what you're
-- wearing in that slot. Primary stats and ratings are turned into what they do: Agility into crit,
-- dodge, armor and Cat attack power; Intellect into mana and spell crit; Stamina into health;
-- crit, hit, haste, dodge and defense ratings into their percentages. Cat attack power is 2 per
-- Strength plus 1 per Agility, Bear is 2 per Strength (the Classic druid formulas), plus any attack
-- power the item gives in forms.
--
-- The conversions come from the client (the same calls the character sheet uses), so they follow
-- your level. Item stats are always readable; the conversions are hidden whenever Forever restricts
-- unit stats, and then the raw stat is shown instead (Agility +6 rather than its crit).

local _, ns = ...
if not ns.supported then
	return
end
local G = {}
ns.gear = G

local M = {}
ns.tooltips = M

-- equip location -> inventory slot to compare against
local SLOT_FOR = {
	INVTYPE_HEAD = 1, INVTYPE_NECK = 2, INVTYPE_SHOULDER = 3, INVTYPE_CHEST = 5, INVTYPE_ROBE = 5,
	INVTYPE_WAIST = 6, INVTYPE_LEGS = 7, INVTYPE_FEET = 8, INVTYPE_WRIST = 9, INVTYPE_HAND = 10,
	INVTYPE_FINGER = 11, INVTYPE_TRINKET = 13, INVTYPE_CLOAK = 15, INVTYPE_WEAPON = 16,
	INVTYPE_2HWEAPON = 16, INVTYPE_WEAPONMAINHAND = 16, INVTYPE_WEAPONOFFHAND = 17, INVTYPE_HOLDABLE = 17,
	INVTYPE_SHIELD = 17, INVTYPE_RELIC = 18, INVTYPE_RANGED = 18,
}

-- GetItemStats keys summed into each raw stat.
local RAW = {
	str = { "ITEM_MOD_STRENGTH_SHORT" },
	agi = { "ITEM_MOD_AGILITY_SHORT" },
	sta = { "ITEM_MOD_STAMINA_SHORT" },
	int = { "ITEM_MOD_INTELLECT_SHORT" },
	spi = { "ITEM_MOD_SPIRIT_SHORT" },
	ap = { "ITEM_MOD_ATTACK_POWER_SHORT", "ITEM_MOD_FERAL_ATTACK_POWER_SHORT", "ITEM_MOD_MELEE_ATTACK_POWER_SHORT" },
	crit = { "ITEM_MOD_CRIT_RATING_SHORT", "ITEM_MOD_CRIT_MELEE_RATING_SHORT" },
	spellCrit = { "ITEM_MOD_CRIT_RATING_SHORT", "ITEM_MOD_CRIT_SPELL_RATING_SHORT" },
	hit = { "ITEM_MOD_HIT_RATING_SHORT", "ITEM_MOD_HIT_MELEE_RATING_SHORT" },
	spellHit = { "ITEM_MOD_HIT_RATING_SHORT", "ITEM_MOD_HIT_SPELL_RATING_SHORT" },
	haste = { "ITEM_MOD_HASTE_RATING_SHORT" },
	dodge = { "ITEM_MOD_DODGE_RATING_SHORT" },
	defense = { "ITEM_MOD_DEFENSE_SKILL_RATING_SHORT" },
	armor = { "RESISTANCE0_NAME" },
	bonusArmor = { "ITEM_MOD_EXTRA_ARMOR_SHORT" },
	expertise = { "ITEM_MOD_EXPERTISE_RATING_SHORT" },
	dps = { "ITEM_MOD_DAMAGE_PER_SECOND_SHORT" },
	skill = { "ITEM_MOD_FERAL_COMBAT_SKILL_SHORT" },
	fire = { "RESISTANCE2_NAME" }, nature = { "RESISTANCE3_NAME" },
	frost = { "RESISTANCE4_NAME" }, shadow = { "RESISTANCE5_NAME" }, arcane = { "RESISTANCE6_NAME" },
	health = { "ITEM_MOD_HEALTH_SHORT" },
	mana = { "ITEM_MOD_MANA_SHORT" },
	healing = { "ITEM_MOD_SPELL_HEALING_DONE_SHORT", "ITEM_MOD_SPELL_POWER_SHORT" },
	spellDamage = { "ITEM_MOD_SPELL_DAMAGE_DONE_SHORT", "ITEM_MOD_SPELL_POWER_SHORT" },
	mp5 = { "ITEM_MOD_MANA_REGENERATION_SHORT" },
}

-- Character-sheet constants (Camelot PaperDollFrameConstants / PaperDollFrameStats).
local STAT_AGI, STAT_INT = 2, 4
local ARMOR_PER_AGILITY = 2
local CR = { crit = 9, spellCrit = 11, hit = 6, spellHit = 8, haste = 18, dodge = 3, defense = 2, expertise = 24 }

local function Num(v)
	if ns.IsSecret(v) or type(v) ~= "number" then
		return nil
	end
	return v
end

G.Num = Num
G.schools = { "fire", "nature", "frost", "shadow", "arcane" }

-- Only immutable item data is cached, never restricted values or a failed lookup.
local cache, count = {}, 0
local function ClearItems()
	cache, count = {}, 0
end
ns.On("GET_ITEM_INFO_RECEIVED", ClearItems)
ns.On("PLAYER_LEVEL_UP", ClearItems)
ns.On("PLAYER_EQUIPMENT_CHANGED", ClearItems)

function G.Empty()
	local t = {}
	for key in pairs(RAW) do
		t[key] = 0
	end
	return t
end

function G.Add(total, raw, sign)
	for key in pairs(RAW) do
		total[key] = total[key] + sign * raw[key]
	end
	return total
end

local recognised = {}
for _, keys in pairs(RAW) do
	for _, key in ipairs(keys) do
		recognised[key] = true
	end
end

local function ItemInfo(link)
	local name, _, _, _, _, _, _, _, _, _, _, _, _, _, _, set = C_Item.GetItemInfo(link)
	if ns.Readable(name) and not ns.IsSecret(set) then
		return set or 0
	end
end

function G.Item(link)
	if ns.IsSecret(link) or type(link) ~= "string" then
		return nil
	end
	if cache[link] then
		return cache[link]
	end
	local stats = ns.SafeReadable(C_Item.GetItemStats, link)
	if type(stats) ~= "table" then
		return nil
	end
	local raw, unknown = G.Empty(), false
	for key, value in pairs(stats) do
		if ns.IsSecret(key) or ns.IsSecret(value) then
			return nil
		end
		if not recognised[key] and value ~= 0 then
			unknown = true
		end
	end
	for name, keys in pairs(RAW) do
		for _, key in ipairs(keys) do
			local value = stats[key]
			if ns.IsSecret(value) or (value ~= nil and not Num(value)) then
				return nil
			end
			raw[name] = raw[name] + (value or 0)
		end
	end
	local ok, id, _, _, loc, _, class, subclass = pcall(C_Item.GetItemInfoInstant, link)
	if not ok or not Num(id) or ns.IsSecret(loc) then
		return nil
	end
	local item = { id = id, link = link, loc = loc, slot = SLOT_FOR[loc], raw = raw, unknown = unknown }
	-- A druid cannot wear mail, plate, shields or a second weapon.
	local armor = Num(class) == 4 and Num(subclass)
	item.unwearable = loc == "INVTYPE_SHIELD" or loc == "INVTYPE_WEAPONOFFHAND"
		or armor == 3 or armor == 4
	item.set = ns.SafeReadable(ItemInfo, link)
	if item.set then
		if count >= 256 then
			ClearItems()
		end
		cache[link], count = item, count + 1
	else
		item.pending = true
	end
	return item
end

function M.Stats(link)
	local item = G.Item(link)
	return item and G.Add(G.Empty(), item.raw, 1)
end

-- The client's conversion of `amount` of a stat or rating, as the change from zero; nil when hidden.
local function FromStat(fn, index, amount, scale)
	if amount == 0 then
		return 0
	end
	local at = Num(ns.SafeReadable(fn, index, amount))
	local zero = Num(ns.SafeReadable(fn, index, 0))
	if at == nil or zero == nil then
		return nil
	end
	return (at - zero) * (scale or 1)
end

local function FromRating(rating, amount)
	if amount == 0 then
		return 0
	end
	return Num(ns.SafeReadable(GetCombatRatingBonusForCombatRatingValue, CR[rating], amount))
end

-- Dodge per point of Agility, from your current dodge-from-Agility and Agility (the client has no
-- "dodge from N Agility" call). nil when hidden or you have no Agility.
local function DodgePerAgility()
	local fromAgi = Num(ns.SafeReadable(GetDodgeChanceFromAttribute))
	if not fromAgi then
		return nil
	end
	local ok, _, effective = pcall(UnitStat, "player", STAT_AGI)
	effective = ok and Num(effective)
	if not effective or effective <= 0 then
		return nil
	end
	return fromAgi * 100 / effective
end

-- What an item's stats come to: { cat=, bear=, critPct=, ... } plus raw.<stat> for any stat whose
-- conversion was hidden. nil if the item has no readable stats.
function G.Values(r)
	if not r then
		return nil
	end
	local v, rawShown = {}, {}
	local function Need(stat)
		rawShown[stat] = r[stat]
	end
	local function Sum(...)
		local total = 0
		for i = 1, select("#", ...) do
			local part = select(i, ...)
			if part == nil then
				return nil
			end
			total = total + part
		end
		return total
	end

	v.cat = 2 * r.str + r.agi + r.ap
	v.bear = 2 * r.str + r.ap

	local agiCrit = FromStat(GetCritChanceFromStat, STAT_AGI, r.agi, 100)
	local critFromRating = FromRating("crit", r.crit)
	v.critPct = Sum(agiCrit, critFromRating)
	v.hitPct = FromRating("hit", r.hit)
	v.hastePct = FromRating("haste", r.haste)

	local hpPer = Num(ns.SafeReadable(UnitHPPerStamina, "player"))
	v.health = r.sta == 0 and r.health or (hpPer and r.sta * hpPer + r.health)

	v.armor = r.armor + r.bonusArmor + r.agi * ARMOR_PER_AGILITY
	local perAgi = r.agi == 0 and 0 or DodgePerAgility()
	local dodgeRating = FromRating("dodge", r.dodge)
	v.dodgePct = Sum(perAgi and r.agi * perAgi, dodgeRating)
	v.defense = FromRating("defense", r.defense)
	v.expertise = FromRating("expertise", r.expertise)
	v.dps = r.dps
	if not v.expertise then
		Need("expertise")
	end

	local manaPerInt = type(MANA_PER_INTELLECT) == "number" and MANA_PER_INTELLECT > 0 and MANA_PER_INTELLECT or 15
	v.mana = r.int * manaPerInt + r.mana
	local intCrit = FromStat(GetSpellCritChanceFromStat, STAT_INT, r.int, 100)
	local spellCritFromRating = FromRating("spellCrit", r.spellCrit)
	v.spellCritPct = Sum(intCrit, spellCritFromRating)
	v.spellHitPct = FromRating("spellHit", r.spellHit)

	v.healing, v.spellDamage, v.mp5, v.spi = r.healing, r.spellDamage, r.mp5, r.spi

	-- Hidden conversions: show the stat behind them instead.
	if agiCrit == nil or (r.agi ~= 0 and perAgi == nil) then
		Need("agi")
	end
	if critFromRating == nil or spellCritFromRating == nil then
		Need("crit")
	end
	if v.hitPct == nil or v.spellHitPct == nil then
		Need("hit")
	end
	if v.hastePct == nil then
		Need("haste")
	end
	if v.health == nil then
		Need("sta")
	end
	if dodgeRating == nil then
		Need("dodge")
	end
	if v.defense == nil then
		Need("defense")
	end
	if intCrit == nil then
		Need("int")
	end
	v.raw, v.source = rawShown, r
	return v
end

function M.Values(link)
	return G.Values(M.Stats(link))
end

-- A comparison removes a group of items. Keep the two possible ring/trinket swaps independent.
local TWIN = { [11] = 12, [13] = 14 }
G.slots = { 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18 }

function G.Inventory()
	local links = {}
	for _, slot in ipairs(G.slots) do
		local ok, link = pcall(GetInventoryItemLink, "player", slot)
		if not ok or ns.IsSecret(link) then
			return nil
		end
		if not link then
			local known, id = pcall(GetInventoryItemID, "player", slot)
			if not known or ns.IsSecret(id) or id then
				return nil
			end
		elseif type(link) ~= "string" then
			return nil -- unavailable or still loading
		end
		links[slot] = link
	end
	return links
end

function G.Swaps(item, links)
	local result, slot = {}, item.slot
	if not slot or not links then
		return result
	end
	for _, index in ipairs({ slot, TWIN[slot] }) do
		local old = links[index]
		if old == item.link then
			return {}
		end
		local swap = { slot = index, old = {}, raw = G.Empty() }
		local function Remove(link)
			if link then
				local other = G.Item(link)
				if other then
					swap.old[#swap.old + 1] = other
					G.Add(swap.raw, other.raw, 1)
				else
					swap.missing = true
				end
			end
		end
		Remove(old)
		if item.loc == "INVTYPE_2HWEAPON" then
			Remove(links[17])
		elseif slot == 17 and links[16] then
			local main = G.Item(links[16])
			if not main or main.loc == "INVTYPE_2HWEAPON" then
				swap.needsMain = true
			end
		end
		result[#result + 1] = swap
	end
	return result
end

function G.SwapName(swap)
	local names = {}
	for _, item in ipairs(swap.old) do
		names[#names + 1] = item.link:match("%[(.-)%]") or ns.L["what you're wearing"]
	end
	return #names > 0 and table.concat(names, " + ") or ns.L["empty slot"]
end
