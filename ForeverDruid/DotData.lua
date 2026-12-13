-- Tracks your damage-over-time effects on enemies and what they still have to deal, for the Kill
-- marker part (Modules/KillMarker.lua).
--
-- Forever hides a mob's health and its auras from addons in combat, so nothing here reads either.
-- What stays readable: your own casts (which spell, on which mob), the spell's tooltip (damage and
-- duration) and UNIT_COMBAT (a hit landed on a unit, its school, and out of combat its size). A DoT
-- is started from the cast, kept honest by its ticks (one in its school, on its rhythm), and sized
-- from what its ticks really did: read directly when the game shows the amount, else worked out
-- after the fight from the game's damage meter.
--
-- The method, its timings and the cases it handles are ported from DoesItDie by Joe Greive
-- (github.com/swirllyman/DoesItDie, MIT License; see NOTICE), cut down to a druid's spells. Where
-- a number below was measured in game, it was measured there, not here.
--
-- Everything errs low: a DoT that might not have landed isn't counted, and a size that can't be
-- trusted isn't learned. A missing marker costs a cast; a wrong one gets you killed.

local _, ns = ...
if not ns.supported then
	return
end

local D = {}
ns.dots = D

local DEFAULT_INTERVAL = 3
-- Seconds either side of an expected tick. The first tick lands within about 0.1s of one interval
-- after the cast and later ones keep its rhythm; tight windows keep a cat's white hits (Physical,
-- like a bleed, and about as big) from passing as ticks.
local MATCH_WINDOW, MATCH_WINDOW_ANCHORED = 0.45, 0.25
local MISSED_BEFORE_DROP = 2 -- a DoT that never ticks was resisted or the mob is immune
local IMMUNE_DROPS = 2 -- such drops on one kind of mob before that spell waits for its first tick there
local AMOUNT_TOLERANCE, FIRST_AMOUNT_TOLERANCE = 0.25, 0.3
local CRIT_MIN, CRIT_MAX = 1.3, 2.3
local SAME_SLOT_SECONDS = 0.2
-- A cast's own result (hit, dodge, resist) arrives with it or just before it.
local OUTCOME_WINDOW, OUTCOME_LOOKBACK = 0.4, 0.25
local COMBO_CAP, COMBO_CHECK_DELAY = 5, 0.5
local SENT_SECONDS = 10
local LEARN_MIN_TICKS = 2
local LEARN_RATIO_MIN, LEARN_RATIO_MAX = 0.5, 2.5 -- further from the tooltip than this: something else got mixed in
local LEARN_WEIGHT_CAP = 20 -- older fights count as at most this many ticks, so new gear catches up
local METER_TRIES, METER_RETRY = 20, 0.5
local LOG_LINES = 200
local STORE_VERSION = 1
local PHYSICAL = 1
local SCHOOLS = { Physical = 1, Holy = 2, Fire = 4, Nature = 8, Frost = 16, Shadow = 32, Arcane = 64 }
local AVOIDS = { MISS = true, DODGE = true, PARRY = true, EVADE = true, IMMUNE = true, DEFLECT = true, RESIST = true,
	REFLECT = true }
local MELEE_AVOIDS = { DODGE = true, PARRY = true, DEFLECT = true } -- a spell can't be dodged or parried

-- The druid spells that leave damage ticking, by Spells.lua key. interval: seconds between ticks
-- when it isn't 3. stacks: each cast adds an application, up to this many, on the running rhythm.
-- root: the damage ends when the root breaks.
local TRACKED = {
	rake = {},
	rip = { interval = 2 },
	pounce = {},
	lacerate = { stacks = 5 },
	moonfire = {},
	insectSwarm = { interval = 2 },
	entanglingRoots = { root = true },
}

local byMob = {} -- mob key -> { [spell name] = dot }
local sent = {} -- cast GUID -> { key, at }: the mob each cast was aimed at when it was sent
local lastCast -- the DoT cast whose outcome isn't known yet
local lastOutcome -- the most recent hit or avoid on a mob
local comboCheck -- a finisher or builder dropped for an avoid, until the combo points say whose avoid it was
local comboAtSend, builderAtSend
local tally, untracked, taught = {}, {}, {} -- this combat: what was counted, for the damage meter to size
local frameAt, frameHits
local log = {}
local scratchStore

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------

local function Trace(fmt, ...)
	log[#log + 1] = ("%.1f "):format(GetTime()) .. fmt:format(...)
	if #log > LOG_LINES then
		table.remove(log, 1)
	end
end
D.Trace = Trace

function D.Log()
	return log
end

-- Learned tick sizes per character (they follow its gear): ticks[key] = average normal tick.
local function Store()
	local global = ns.global
	if not global or not ns.charKey then
		scratchStore = scratchStore or { ticks = {}, weights = {}, immune = {} }
		return scratchStore
	end
	global.dots = global.dots or {}
	local store = global.dots[ns.charKey]
	if type(store) ~= "table" or store.version ~= STORE_VERSION then
		store = { version = STORE_VERSION, ticks = {}, weights = {}, immune = {} }
		global.dots[ns.charKey] = store
	end
	return store
end
D.Store = Store

local function Plain(fn, ...)
	local ok, value = pcall(fn, ...)
	if not ok or ns.IsSecret(value) then
		return nil
	end
	return value
end

local function PlateToken(unit)
	if type(unit) == "string" and unit:match("^nameplate%d+$") then
		return unit
	end
	local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
	if not ok or ns.IsSecret(plate) or type(plate) ~= "table" then
		return nil
	end
	local token = plate.namePlateUnitToken
	if ns.IsSecret(token) or type(token) ~= "string" or not token:match("^nameplate%d+$") then
		return nil
	end
	return token
end

-- A stable key for the mob behind a unit: its GUID when readable (open world), its nameplate when
-- not (instances hide GUIDs, but a mob keeps its plate token while the plate is up), and "target"
-- as the last resort, which only follows the current target.
function D.UnitKey(unit)
	local ok, guid = pcall(UnitGUID, unit)
	if ok and not ns.IsSecret(guid) then
		return guid
	end
	local token = PlateToken(unit)
	if token then
		return "plate:" .. token
	end
	return unit == "target" and "target" or nil
end
local UnitKey = D.UnitKey

local trackedNames
local function Tracked(name)
	if not trackedNames then
		local names, complete = {}, true
		for key, spec in pairs(TRACKED) do
			local spellName = ns.SpellName(key)
			if spellName then
				names[spellName] = spec
			else
				complete = false
			end
		end
		if not complete then
			return names[name]
		end
		trackedNames = names
	end
	return trackedNames[name]
end

-- The tracking options, name and tooltip for a cast, when it's one of the spells above.
local function Describe(spellID)
	if ns.IsSecret(spellID) or type(spellID) ~= "number" then
		return nil
	end
	local name = Plain(C_Spell.GetSpellName, spellID)
	if type(name) ~= "string" then
		return nil
	end
	local spec = Tracked(name)
	if not spec then
		return nil
	end
	local desc = Plain(C_Spell.GetSpellDescription, spellID)
	return spec, name, type(desc) == "string" and desc or nil
end

local function ReadCombo()
	local points = Plain(GetComboPoints, "player", "target")
	return type(points) == "number" and points or nil
end

---------------------------------------------------------------------------
-- Tooltips (English wording)
---------------------------------------------------------------------------

-- "1,002 damage" -> "1002 damage": the patterns below would otherwise start after the comma.
local function PlainNumbers(desc)
	for _ = 1, 2 do
		desc = desc:gsub("(%d),(%d%d%d)%f[^%d]", "%1%2")
	end
	return desc
end

local function SchoolFromWords(words)
	local school = PHYSICAL
	for word in words:gmatch("%a+") do
		school = SCHOOLS[word] or school
	end
	return school
end

-- Total damage, school and duration of the ticking part of a spell, or nil.
--   "... an additional 39 damage over 9 sec" (Rake), "20 Nature damage over 12 sec" (Insect Swarm)
--   "1 point : 243 damage over 12 sec. 2 points: 396 damage over 12 sec. ..." (Rip, by combo points)
function D.ParseDot(desc, comboPoints)
	if type(desc) ~= "string" then
		return nil
	end
	desc = PlainNumbers(desc)
	if desc:find("^Heals") then
		return nil -- Forever words some heals as "damage over"
	end
	if desc:find("Finishing move") then
		local byPoints, highest = {}, 0
		for pointsText, amount, secs in desc:gmatch("(%d+) points?%s*:%s*(%d+) damage over (%d+%.?%d*) sec") do
			local points = tonumber(pointsText)
			byPoints[points] = { tonumber(amount), tonumber(secs) }
			highest = math.max(highest, points)
		end
		if highest == 0 then
			return nil
		end
		local entry = byPoints[math.max(1, math.min(comboPoints or 1, highest))] or byPoints[highest]
		return entry[1], PHYSICAL, entry[2]
	end
	local total, school, duration
	for amount, words, secs in desc:gmatch("(%d+)%s*([%a ]-)%s*damage over (%d+%.?%d*) sec") do
		total, school, duration = tonumber(amount), SchoolFromWords(words), tonumber(secs)
	end
	if total and duration > 0 then
		return total, school, duration
	end
	return nil
end

-- The hit a spell lands at once, before its ticking part ("19 damage and an additional 39 damage
-- over 9 sec"), averaged for a range. The damage meter's total holds both, so it's taken out there.
function D.ParseDirect(desc)
	if type(desc) ~= "string" then
		return 0
	end
	desc = PlainNumbers(desc)
	local clauseAt
	for at in desc:gmatch("()%d+[%a ]-damage over %d") do
		clauseAt = at
	end
	if not clauseAt then
		return 0
	end
	local head = desc:sub(1, clauseAt - 1)
	local low, high = head:match("(%d+) to (%d+)")
	if low then
		return (tonumber(low) + tonumber(high)) / 2
	end
	return tonumber(head:match("(%d+)[^%d]-damage")) or 0
end

---------------------------------------------------------------------------
-- A DoT
---------------------------------------------------------------------------

-- Best known size of one normal tick: this cast's own ticks, else what earlier casts taught, else
-- the tooltip's share (which leaves out attack and spell power, so it runs low). Before its first
-- tick a DoT keeps the size it was applied with: another mob's tick mustn't move this one's marker.
local function ExpectedTick(dot)
	if dot.normalTicks > 0 then
		return dot.tickSum / dot.normalTicks
	end
	return dot.learnedAtApply or (dot.tickKey and Store().ticks[dot.tickKey]) or (dot.total / dot.totalTicks)
end

local function IsWaiting(dot)
	return dot.ticksSeen == 0 and dot.doubtful == true
end

local function NewDot(spellID, tickKey, name, spec, total, school, duration, now)
	local interval = spec.interval or DEFAULT_INTERVAL
	return {
		spellID = spellID, tickKey = tickKey, name = name, school = school, total = total, duration = duration,
		interval = interval, totalTicks = math.max(1, math.floor(duration / interval + 0.5)),
		learnedAtApply = tickKey and Store().ticks[tickKey] or nil,
		appliedAt = now, expiresAt = now + duration, nextTickAt = now + interval,
		tickSum = 0, normalTicks = 0, ticksSeen = 0, missed = 0, root = spec.root,
	}
end

-- One more application of a stacking DoT (Lacerate): it keeps the running tick rhythm and its
-- ticks so far, and the duration starts again from the latest tick slot.
local function StackOnto(dot, previous, cap)
	local anchor = previous.firstTickAt or previous.appliedAt
	local slot = anchor + math.max(0, math.floor((dot.appliedAt - anchor) / previous.interval)) * previous.interval
	while slot + dot.interval < previous.nextTickAt - MATCH_WINDOW do
		slot = slot + dot.interval -- that slot's tick already landed, a little early
	end
	dot.stacks = math.min(cap, (previous.stacks or 1) + 1)
	dot.appliedAt, dot.nextTickAt, dot.expiresAt = slot, slot + dot.interval, slot + dot.duration
	if previous.firstTickAt then
		dot.firstTickAt, dot.lastTickIndex = slot, 0
	end
	dot.ticksSeen, dot.tickSum, dot.normalTicks = previous.ticksSeen, previous.tickSum, previous.normalTicks
	dot.lastTickAt, dot.lastTickAmount, dot.lastTickCrit = previous.lastTickAt, previous.lastTickAmount, previous.lastTickCrit
	dot.missed, dot.doubtful, dot.learnedAtApply = previous.missed, previous.doubtful, previous.learnedAtApply
	previous.stackedInto = dot
end

-- "<NPC ID>:<spell>" for a mob keyed by a readable creature GUID.
local function ImmuneKey(key, name)
	local npc = type(key) == "string" and key:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
	return npc and (npc .. ":" .. name) or nil
end

local function Remaining(dot)
	if dot.nextTickAt > dot.expiresAt + dot.interval / 2 then
		return 0
	end
	local ticksLeft = math.floor((dot.expiresAt - dot.nextTickAt) / dot.interval + 0.5) + 1
	return ticksLeft * ExpectedTick(dot) * (dot.stacks or 1)
end

-- What your DoTs on the mob behind `unit` still have to deal (rounded), how many DoTs that is, and
-- a list of { name, spellID, damage, expiresAt }, oldest first. A DoT that may not have landed
-- isn't counted until its first tick.
function D.ForUnit(unit)
	local key = UnitKey(unit)
	local dots = key and byMob[key]
	local list, total = {}, 0
	for name, dot in pairs(dots or {}) do
		if not IsWaiting(dot) then
			local damage = Remaining(dot)
			list[#list + 1] = { name = name, spellID = dot.spellID, damage = damage, appliedAt = dot.appliedAt,
				expiresAt = dot.expiresAt, stacks = dot.stacks }
			total = total + damage
		end
	end
	table.sort(list, function(a, b)
		return a.appliedAt < b.appliedAt
	end)
	return math.floor(total + 0.5), #list, list
end

-- Whether anything needs the housekeeping run.
function D.Any()
	return next(byMob) ~= nil or comboCheck ~= nil
end

---------------------------------------------------------------------------
-- What this combat counted, for the damage meter
---------------------------------------------------------------------------

local function TallyFor(dot)
	if not dot.tickKey then
		return nil
	end
	local t = tally[dot.tickKey]
	if not t then
		t = { spellID = dot.spellID, name = dot.name, school = dot.school, factors = 0, ticks = 0, critFactors = 0,
			unknown = 0, descTick = dot.total / dot.totalTicks, dots = {} }
		tally[dot.tickKey] = t
	end
	return t
end

local function TallyCast(dot, direct)
	local t = TallyFor(dot)
	if t then
		t.dots[#t.dots + 1] = dot
		dot.directPart = direct
	end
end

local function TallyHiddenTick(dot, isCrit)
	local t = TallyFor(dot)
	if not t then
		return
	end
	local factor = dot.stacks or 1
	t.factors, t.ticks = t.factors + factor, t.ticks + 1
	if isCrit then
		t.critFactors = t.critFactors + factor
	elseif isCrit == nil then
		t.unknown = t.unknown + 1
	end
end

local function SaveLearned(dot)
	if dot.tickKey and dot.normalTicks > 0 then
		Store().ticks[dot.tickKey] = math.floor(dot.tickSum / dot.normalTicks * 10 + 0.5) / 10
		taught[dot.tickKey] = true
	end
end

-- DoTs that haven't ticked keep the size they were applied with; when that size is relearned or
-- reset they follow the store again.
local function DropSnapshots(tickKey)
	for _, dots in pairs(byMob) do
		for _, dot in pairs(dots) do
			if dot.normalTicks == 0 and (tickKey == nil or dot.tickKey == tickKey) then
				dot.learnedAtApply = nil
			end
		end
	end
end

---------------------------------------------------------------------------
-- Casts
---------------------------------------------------------------------------

-- Blizzard's own Mouseover Cast: a cast goes on the mob under the mouse whatever the target is.
local function NativeMouseoverCast()
	if Plain(C_CVar.GetCVarBool, "enableMouseoverCast") ~= true then
		return false
	end
	if Plain(GetModifiedClick, "MOUSEOVERCAST") == "NONE" then
		return true
	end
	return Plain(IsModifiedClick, "MOUSEOVERCAST") == true
end

local function NameOf(unit)
	local name = Plain(UnitName, unit)
	return type(name) == "string" and name or nil
end

-- The mob a cast is going to. UNIT_SPELLCAST_SENT only names it, so the name is matched against
-- the target, then the focus, soft enemy and mouseover (a [@focus] or [@mouseover] macro). false
-- when it names a mob that can't be keyed.
local function SentKey(targetName)
	local named = not ns.IsSecret(targetName) and type(targetName) == "string" and targetName ~= ""
	if NativeMouseoverCast() and Plain(UnitCanAttack, "player", "mouseover") == true
		and Plain(UnitIsDeadOrGhost, "mouseover") ~= true and (not named or NameOf("mouseover") == targetName) then
		local key = UnitKey("mouseover")
		if key then
			return key
		end
	end
	-- A friendly or dead hard target can't take the cast: it goes to the soft enemy.
	local targetDead = Plain(UnitIsDeadOrGhost, "target") == true
	local targetKey
	if Plain(UnitCanAttack, "player", "target") == false or targetDead then
		targetKey = UnitKey("softenemy")
	else
		targetKey = UnitKey("target")
	end
	if not named then
		return targetKey
	end
	if not targetDead and NameOf("target") == targetName then
		return targetKey
	end
	for _, unit in ipairs({ "focus", "softenemy", "mouseover" }) do
		if NameOf(unit) == targetName then
			return UnitKey(unit) or false
		end
	end
	return targetKey
end

-- UNIT_SPELLCAST_SENT: remember where the cast is going (you may have tabbed on by the time it
-- succeeds) and the combo points before it spends or awards any.
function D.OnSent(spellID, castGUID, targetName)
	local now = GetTime()
	for guid, entry in pairs(sent) do
		if now - entry.at > SENT_SECONDS then
			sent[guid] = nil
		end
	end
	local spec, _, desc = Describe(spellID)
	if not spec then
		return
	end
	if not ns.IsSecret(castGUID) and castGUID ~= nil then
		sent[castGUID] = { key = SentKey(targetName), at = now }
	end
	if not desc then
		return
	end
	if desc:find("Finishing move") then
		comboAtSend = ReadCombo()
	elseif desc:match("Awards (%d+) combo point") then
		builderAtSend = ReadCombo()
	end
end

local function CastKey(castGUID)
	local entry = not ns.IsSecret(castGUID) and castGUID ~= nil and sent[castGUID]
	if not entry then
		return UnitKey("target")
	end
	sent[castGUID] = nil
	return entry.key
end

local function AvoidJustBefore(key, includeImmune)
	if not lastOutcome or lastOutcome.key ~= key then
		return nil
	end
	local now = GetTime()
	if lastOutcome.avoided and now - lastOutcome.at <= OUTCOME_LOOKBACK then
		return lastOutcome
	end
	local immune = includeImmune and lastOutcome.immune
	if immune and now - immune.at <= OUTCOME_LOOKBACK then
		return immune
	end
	return nil
end

-- An avoid right after a DoT cast: the DoT isn't on the mob, so drop it (a recast puts the one it
-- replaced back). A bleed can't wait for its first tick to prove itself: white hits look just like
-- ticks. A spell is different: it can't be dodged or parried, so those were someone's melee, and an
-- avoid in another school only makes a new DoT wait for its first tick.
-- Returns false when the avoid was ignored, so the cast's own outcome may still come.
local function RemoveAvoided(cast, action, school)
	local dot = cast.dot
	local dots = byMob[cast.key]
	if not dots or dots[cast.name] ~= dot then
		return true
	end
	local sameSchool = not ns.IsSecret(school) and school == dot.school
	if dot.school ~= PHYSICAL and not sameSchool then
		if MELEE_AVOIDS[action] then
			Trace("AVOID %s right after %s: not the spell, ignored", action, cast.name)
			return false
		end
		if not cast.previous then
			dot.doubtful = true
			Trace("AVOID %s right after %s: may be someone else's, waiting for its first tick", action, cast.name)
			return true
		end
	end
	dot.avoided = true
	dots[cast.name] = cast.previous
	if cast.previous then
		cast.previous.stackedInto = nil
	end
	Trace("AVOID %s right after %s: %s", action, cast.name, cast.previous and "kept the earlier one" or "dropped")
	-- A cat's white swing missing in that instant looks the same as the cast missing. The combo
	-- points tell them apart once they've settled: a finisher that landed spent them, a builder
	-- that landed awarded one. At five points a builder can't show it, so it stays dropped.
	if cast.comboRead or (cast.builderRead and cast.builderRead < COMBO_CAP) then
		comboCheck = { cast = cast, dot = dot, replaced = dots[cast.name], action = action,
			at = GetTime() + COMBO_CHECK_DELAY }
	end
	return true
end

local function ResolveComboCheck(now)
	local check = comboCheck
	if not check or now < check.at then
		return
	end
	comboCheck = nil
	local cast = check.cast
	if UnitKey("target") ~= cast.key then
		return -- the points belong to the target they were built on
	end
	local points = ReadCombo()
	local landed
	if cast.comboRead then
		landed = points and points < cast.comboRead
	else
		landed = points and points > cast.builderRead
	end
	if not landed then
		Trace("COMBO after %s's %s: it missed", cast.name, check.action)
		return
	end
	local dots = byMob[cast.key]
	local current = dots and dots[cast.name]
	local expired = check.replaced and current == nil and now > check.replaced.expiresAt + MATCH_WINDOW
	if (current ~= check.replaced and not expired) or now >= check.dot.expiresAt then
		return
	end
	byMob[cast.key] = dots or {}
	byMob[cast.key][cast.name] = check.dot
	check.dot.avoided = nil
	if cast.previous and check.dot.stacks then
		cast.previous.stackedInto = check.dot
	end
	Trace("COMBO after %s's %s: points %s, it landed, restored", cast.name, check.action,
		cast.comboRead and "spent" or "gained")
end

-- UNIT_SPELLCAST_SUCCEEDED. Returns the mob's key when a DoT now counts on it.
function D.OnCast(spellID, castGUID)
	local key = CastKey(castGUID)
	local spec, name, desc = Describe(spellID)
	if not spec or not desc then
		return nil
	end
	local awarded = tonumber(desc:match("Awards (%d+) combo point"))
	local pointsBefore = builderAtSend
	builderAtSend = nil
	local finisher = desc:find("Finishing move") ~= nil
	local points
	if finisher then
		points, comboAtSend = comboAtSend, nil
		if points and points < 1 then
			points = nil
		end
	end
	-- Unknown points: the one-point entry (errs low), and nothing is learned from or for this cast.
	local total, school, duration = D.ParseDot(desc, points or 1)
	if not total then
		Trace("NOT READ %s (id %d)", name, spellID)
		return nil
	end
	local tickKey = spellID
	if finisher then
		tickKey = points and (spellID .. "x" .. points) or nil
	end
	if not key then
		untracked[spellID] = true -- the damage meter still counts what this cast deals
		return nil
	end
	local now = GetTime()
	local dots = byMob[key] or {}
	byMob[key] = dots
	local previous = dots[name]
	local dot = NewDot(spellID, tickKey, name, spec, total, school, duration, now)
	if previous and spec.stacks then
		StackOnto(dot, previous, spec.stacks)
	end
	dots[name] = dot
	dot.immuneKey = ImmuneKey(key, name)
	if dot.immuneKey and dot.ticksSeen == 0 and (Store().immune[dot.immuneKey] or 0) >= IMMUNE_DROPS then
		dot.doubtful = true
	end
	lastCast = { key = key, name = name, dot = dot, previous = previous, at = now,
		comboRead = finisher and points or nil, builderRead = awarded and pointsBefore or nil }
	TallyCast(dot, finisher and 0 or D.ParseDirect(desc))
	Trace("CAST %s (id %d)%s: %s over %ss, tick every %ss, per tick %s%s", name, spellID,
		finisher and (" at %s points"):format(points or "?") or "", total, duration, dot.interval,
		dot.learnedAtApply and ("learned " .. dot.learnedAtApply) or "from the tooltip",
		IsWaiting(dot) and ", waiting for its first tick" or "")
	local avoided = AvoidJustBefore(key, true)
	if avoided and RemoveAvoided(lastCast, avoided.action, avoided.school) then
		lastCast = nil
	end
	return dots[name] == dot and not IsWaiting(dot) and key or nil
end

---------------------------------------------------------------------------
-- Hits and ticks (UNIT_COMBAT)
---------------------------------------------------------------------------

local function OnAvoided(key, action, school)
	local now = GetTime()
	lastOutcome = { key = key, avoided = true, action = action, school = school, at = now }
	if lastCast and lastCast.key == key then
		if now - lastCast.at > OUTCOME_WINDOW then
			lastCast = nil
		elseif lastCast.landedAt then
			-- Its direct part hit, so other avoids are someone else's. The bleed itself can still be immune.
			if action == "IMMUNE" and RemoveAvoided(lastCast, action, school) then
				lastCast = nil
			end
		elseif RemoveAvoided(lastCast, action, school) then
			lastCast = nil
		end
	end
end

local function OnHit(key, school)
	local now = GetTime()
	local prior = lastOutcome
	lastOutcome = { key = key, avoided = false, at = now }
	if prior and prior.key == key and prior.action == "IMMUNE" and now - prior.at <= OUTCOME_LOOKBACK then
		lastOutcome.immune = prior
	end
	if lastCast and lastCast.key == key and not lastCast.landedAt
		and (lastCast.dot.school == PHYSICAL or (not ns.IsSecret(school) and lastCast.dot.school == school)) then
		lastCast.landedAt = now
	end
end

-- Seconds from now to the nearest expected tick, and that tick's slot. Anchored on the first tick
-- once seen (anchoring on the latest would let jitter add up), else on the cast.
local function DistanceToTick(dot, now)
	local anchor = dot.firstTickAt or dot.appliedAt
	local slot = math.max(1, math.floor((now - anchor) / dot.interval + 0.5))
	return math.abs(now - (anchor + slot * dot.interval)), slot
end

local function PlausibleAmount(dot, amount, isCrit)
	local known, tolerance
	if dot.normalTicks > 0 then
		known, tolerance = dot.tickSum / dot.normalTicks, AMOUNT_TOLERANCE
	else
		known, tolerance = dot.tickKey and Store().ticks[dot.tickKey], FIRST_AMOUNT_TOLERANCE
	end
	if not known then
		return true
	end
	known = known * (dot.stacks or 1)
	if isCrit then
		return amount >= known * CRIT_MIN - 1 and amount <= known * CRIT_MAX + 1
	end
	return math.abs(amount - known) <= math.max(1, known * tolerance)
end

local function AnchorTick(dot, slot, now)
	dot.missed = 0
	if dot.firstTickAt then
		dot.lastTickIndex = slot
	else
		dot.firstTickAt, dot.lastTickIndex = now, 0
	end
	dot.lastTickAt, dot.nextTickAt = now, now + dot.interval
	-- Ticks land a little after their nominal time: an expiry counted from the cast would cut off the last one.
	local number = math.max(1, math.floor((now - dot.appliedAt) / dot.interval + 0.5))
	dot.expiresAt = now + (dot.totalTicks - number) * dot.interval
	return number
end

local function ForgetImmune(dot)
	if dot.immuneKey then
		Store().immune[dot.immuneKey] = nil
	end
end

local function RecordTick(dot, amount, isCrit, slot, now)
	if dot.ticksSeen == 0 then
		ForgetImmune(dot)
	end
	dot.ticksSeen = dot.ticksSeen + 1
	dot.lastTickAmount, dot.lastTickCrit, dot.candidate = amount, isCrit, nil
	if not isCrit and amount > 0 then
		dot.tickSum = dot.tickSum + amount / (dot.stacks or 1)
		dot.normalTicks = dot.normalTicks + 1
		SaveLearned(dot)
	end
	return AnchorTick(dot, slot, now)
end

-- Two hits of one school in a tick slot: the first was taken as the tick. If this one is closer to
-- the size expected, it was the real one.
local function TrySwap(dot, amount, isCrit, now)
	if isCrit or amount <= 0 or dot.lastTickCrit or not dot.lastTickAt or (dot.lastTickAmount or 0) <= 0
		or now - dot.lastTickAt > SAME_SLOT_SECONDS then
		return false
	end
	local stacks = dot.stacks or 1
	local reference
	if dot.normalTicks > 1 then
		reference = (dot.tickSum - dot.lastTickAmount / stacks) / (dot.normalTicks - 1)
	else
		reference = dot.learnedAtApply or (dot.total / dot.totalTicks)
	end
	reference = reference * stacks
	if math.abs(amount - reference) >= math.abs(dot.lastTickAmount - reference) then
		return false
	end
	Trace("SWAP %s tick: %s was another hit, %s is the tick", dot.name, dot.lastTickAmount, amount)
	dot.tickSum = dot.tickSum + (amount - dot.lastTickAmount) / stacks
	dot.lastTickAmount = amount
	SaveLearned(dot)
	return true
end

-- A learned size that's wrong rejects every real tick. Two hits rejected only on size, in
-- consecutive slots on the DoT's rhythm and agreeing with each other, are the real ticks.
local function TryRelearn(dot, amount, isCrit, slot, distance, now)
	local window = dot.firstTickAt and MATCH_WINDOW_ANCHORED or MATCH_WINDOW
	local freshSlot = not dot.firstTickAt or slot > dot.lastTickIndex
	if isCrit or amount <= 0 or not freshSlot or distance > window then
		return false
	end
	local previous = dot.candidate
	local average = amount / (dot.stacks or 1)
	dot.candidate = { slot = slot, amount = amount, average = average, at = now }
	if not previous or slot ~= previous.slot + 1
		or math.abs(average - previous.average) > math.max(1, previous.average * AMOUNT_TOLERANCE) then
		return false
	end
	Trace("RELEARN %s: ticks of %s and %s on its rhythm didn't fit %.1f a tick", dot.name, previous.amount, amount,
		ExpectedTick(dot))
	dot.candidate = nil
	dot.tickSum, dot.normalTicks = previous.average + average, 2
	dot.ticksSeen = dot.ticksSeen + 2
	dot.lastTickAmount, dot.lastTickCrit = amount, false
	SaveLearned(dot)
	if dot.tickKey then
		DropSnapshots(dot.tickKey)
	end
	if not dot.firstTickAt then
		dot.firstTickAt, dot.lastTickIndex = previous.at, 0
		slot = 1
	end
	AnchorTick(dot, slot, now)
	return true
end

-- The same hit arrives once per unit token showing the mob (target, nameplateN, focus) and must
-- count once. But two DoTs of one school can tick for the same amount in the same instant: those
-- come from one token. So a repeat from the same token feeds another DoT, one from another is a copy.
local function HitRecord(signature, unit, now)
	if frameAt ~= now then
		frameAt, frameHits = now, {}
	end
	local hit = frameHits[signature]
	if not hit then
		hit = { unit = unit, fed = {} }
		frameHits[signature] = hit
	elseif hit.unit ~= unit then
		return nil
	end
	return hit
end

-- The DoT of this school on the mob whose next tick slot is closest to now, or nil.
local function ClosestOnRhythm(dots, hit, school, now, fits)
	local best, bestDistance, bestSlot, candidates = nil, nil, nil, 0
	for name, dot in pairs(dots) do
		if not hit.fed[name] and dot.school == school and (not fits or fits(dot)) then
			local distance, slot = DistanceToTick(dot, now)
			local window = dot.firstTickAt and MATCH_WINDOW_ANCHORED or MATCH_WINDOW
			local freshSlot
			if dot.firstTickAt then
				freshSlot = slot > dot.lastTickIndex
			else
				freshSlot = slot > (dot.hiddenSlot or 0)
			end
			if freshSlot and distance <= window then
				candidates = candidates + 1
				if not bestDistance or distance < bestDistance then
					best, bestDistance, bestSlot = dot, distance, slot
				end
			end
		end
	end
	return best, bestSlot, candidates
end

-- In combat the game hides the size of a hit but not its school. A hit in a DoT's school, on its
-- rhythm, in a slot not yet taken, is its tick: that keeps the DoT and its rhythm but teaches no
-- size. A bleed that hasn't shown a readable tick stays on the schedule from its cast, since a
-- white hit in the window would otherwise drag the rhythm with it.
local function OnHiddenHit(key, unit, school, isCrit)
	local dots = byMob[key]
	if not dots then
		return nil
	end
	local now = GetTime()
	local hit = HitRecord(key .. ":hidden:" .. school, unit, now)
	if not hit then
		return nil
	end
	local dot, slot = ClosestOnRhythm(dots, hit, school, now)
	if not dot then
		return nil
	end
	local wasWaiting = IsWaiting(dot)
	if dot.ticksSeen == 0 then
		ForgetImmune(dot)
	end
	dot.ticksSeen = dot.ticksSeen + 1
	dot.lastTickAmount, dot.lastTickCrit, dot.candidate = 0, false, nil
	if school == PHYSICAL and not dot.firstTickAt then
		dot.missed, dot.hiddenSlot = 0, slot
		dot.nextTickAt = math.max(dot.nextTickAt, dot.appliedAt + (slot + 1) * dot.interval)
	else
		AnchorTick(dot, slot, now)
	end
	hit.fed[dot.name] = true
	TallyHiddenTick(dot, isCrit)
	Trace("TICK %s (size hidden) on %s", dot.name, unit)
	return wasWaiting and key or nil
end

-- UNIT_COMBAT. Returns the mob's key when a DoT that was waiting for its first tick now counts.
function D.OnUnitCombat(unit, action, flag, amount, school)
	if ns.IsSecret(unit) or ns.IsSecret(action) or unit == "player" then
		return nil
	end
	-- A fully absorbed tick still landed: it keeps the rhythm, but a 0 never feeds a size.
	local absorbed = action == "ABSORB"
	if not AVOIDS[action] and action ~= "WOUND" and not absorbed then
		return nil
	end
	local key = UnitKey(unit)
	if not key then
		return nil
	end
	if AVOIDS[action] then
		OnAvoided(key, action, school)
		return nil
	end
	OnHit(key, school)
	if ns.IsSecret(school) or type(school) ~= "number" then
		return nil
	end
	local isCrit
	if not ns.IsSecret(flag) then
		isCrit = flag == "CRITICAL"
	end
	if ns.IsSecret(amount) then
		return OnHiddenHit(key, unit, school, isCrit)
	end
	local dots = byMob[key]
	if type(amount) ~= "number" or not dots then
		return nil
	end
	isCrit = isCrit == true
	local now = GetTime()
	local hit = HitRecord(key .. ":" .. amount .. ":" .. school, unit, now)
	if not hit then
		return nil
	end
	local zeroAbsorb = absorbed and amount == 0
	local dot, slot, candidates = ClosestOnRhythm(dots, hit, school, now, function(candidate)
		return zeroAbsorb or PlausibleAmount(candidate, amount, isCrit)
	end)
	if zeroAbsorb and candidates ~= 1 then
		return nil -- nothing to tell two DoTs of one school apart by
	end
	if not dot then
		-- Not a tick as things stand; it may still correct one.
		for name, other in pairs(dots) do
			if not hit.fed[name] and other.school == school then
				local distance, otherSlot = DistanceToTick(other, now)
				local wasWaiting = IsWaiting(other)
				if TrySwap(other, amount, isCrit, now) then
					hit.fed[name] = true
					return nil
				end
				if TryRelearn(other, amount, isCrit, otherSlot, distance, now) then
					hit.fed[name] = true
					return wasWaiting and key or nil
				end
			end
		end
		return nil
	end
	local wasWaiting = IsWaiting(dot)
	local number = RecordTick(dot, amount, isCrit, slot, now)
	hit.fed[dot.name] = true
	Trace("TICK %s %s%s on %s (tick %d of %d)", dot.name, amount, isCrit and " crit" or "", unit, number, dot.totalTicks)
	return wasWaiting and key or nil
end

---------------------------------------------------------------------------
-- Housekeeping
---------------------------------------------------------------------------

-- UNIT_COMBAT only reports the target, the focus and mobs with a nameplate: a mob you tabbed away
-- from ticks unseen, and mustn't lose its DoTs for it.
local function Observable(key)
	if UnitKey("target") == key or UnitKey("focus") == key then
		return true
	end
	for i = 1, 40 do
		local unit = "nameplate" .. i
		if Plain(UnitExists, unit) == true and UnitKey(unit) == key then
			return true
		end
	end
	return false
end

-- Run a few times a second while anything is tracked: ends DoTs that ran out, never ticked, or
-- whose root broke. Returns true when something was removed.
function D.Housekeep(now)
	ResolveComboCheck(now)
	local changed = false
	for key, dots in pairs(byMob) do
		for name, dot in pairs(dots) do
			-- Entangling Roots' damage is the root itself: a tick that just missed its window while
			-- the mob was in view means the root broke and the rest won't land.
			local overdue = now - MATCH_WINDOW - dot.nextTickAt
			local broke = dot.root and overdue >= 0 and overdue < dot.interval and dot.nextTickAt <= dot.expiresAt
				and Observable(key)
			while dot.nextTickAt < now - MATCH_WINDOW and dot.nextTickAt <= dot.expiresAt do
				dot.nextTickAt = dot.nextTickAt + dot.interval
				if dot.ticksSeen == 0 and Observable(key) then
					dot.missed = dot.missed + 1
				end
			end
			local why
			if now > dot.expiresAt + MATCH_WINDOW then
				why = "EXPIRE"
			elseif broke then
				why = "BREAK"
			elseif dot.ticksSeen == 0 and dot.missed >= MISSED_BEFORE_DROP then
				why = "DROP (never ticked)"
				-- No avoid came for it: count it toward this kind of mob being immune.
				if dot.immuneKey and not dot.avoided then
					local immune = Store().immune
					immune[dot.immuneKey] = (immune[dot.immuneKey] or 0) + 1
				end
			end
			if why then
				dots[name] = nil
				changed = true
				Trace("%s %s", why, name)
			end
		end
		if next(dots) == nil then
			byMob[key] = nil
		end
	end
	return changed
end

function D.TargetChanged()
	byMob.target = nil -- only used when the target's GUID is hidden
	comboAtSend, builderAtSend = nil, nil
end

-- A plate token goes to the next mob that gets a plate: DoTs keyed by it belonged to the old one.
function D.PlateChanged(token)
	if not ns.IsSecret(token) and type(token) == "string" then
		byMob["plate:" .. token] = nil
	end
end

---------------------------------------------------------------------------
-- Learning tick sizes from the damage meter after a fight
---------------------------------------------------------------------------

local function TakeTally()
	local counted = { keys = tally, untracked = untracked, taught = taught }
	tally, untracked, taught = {}, {}, {}
	return counted
end

-- Why a spell isn't learned from this combat, or nil. The meter counts every mob and the tally only
-- what was seen, so it only learns when the two can match.
local function SkipReason(key, t, counted, totals, keysPerSpell)
	if t.factors < LEARN_MIN_TICKS then
		return "too few ticks counted"
	end
	if counted.taught[key] then
		return "a readable tick already taught it"
	end
	if t.unknown > 0 then
		return "a tick's crit flag was hidden"
	end
	if #t.dots == 0 then
		return "not cast this combat"
	end
	if counted.untracked[t.spellID] then
		return "a cast had no known target"
	end
	for _, dot in ipairs(t.dots) do
		if dot.ticksSeen == 0 and not dot.avoided and not dot.stackedInto then
			return "a cast never showed a tick"
		end
	end
	if not totals[t.spellID] then
		return "no damage meter total"
	end
	if keysPerSpell[t.spellID] > 1 then
		return "several combo point sizes share one total"
	end
	return nil
end

-- rows: the damage meter's per-spell totals for the fight that just ended ({ spellID, totalAmount }).
-- The total is compared with what the tooltip says the counted casts and ticks should have done
-- (a crit tick as its multiplier's worth of normal ones), and the tooltip's tick is scaled by that
-- ratio: the hit a spell lands at once is assumed to scale like its ticks. Returns how many sizes
-- were learned.
function D.LearnFromMeter(rows, counted)
	counted = counted or TakeTally()
	local store = Store()
	local totals, keysPerSpell = {}, {}
	for _, row in ipairs(rows or {}) do
		if not ns.IsSecret(row.spellID) and not ns.IsSecret(row.totalAmount) and type(row.totalAmount) == "number" then
			totals[row.spellID] = row.totalAmount
		end
	end
	for _, t in pairs(counted.keys) do
		keysPerSpell[t.spellID] = (keysPerSpell[t.spellID] or 0) + 1
	end
	local learned = 0
	for key, t in pairs(counted.keys) do
		local skip = SkipReason(key, t, counted, totals, keysPerSpell)
		if skip then
			Trace("LEARN %s skipped: %s", t.name, skip)
		else
			local direct = 0
			for _, dot in ipairs(t.dots) do
				if not dot.avoided then
					direct = direct + (dot.directPart or 0)
				end
			end
			local critExtra = (t.school == PHYSICAL and 2 or 1.5) - 1
			local ratio = totals[t.spellID] / (direct + t.descTick * (t.factors + t.critFactors * critExtra))
			if ratio < LEARN_RATIO_MIN or ratio > LEARN_RATIO_MAX then
				Trace("LEARN %s skipped: the meter is %.2fx the tooltip", t.name, ratio)
			else
				local tick = ratio * t.descTick
				local old = store.ticks[key]
				local weight = old and math.min(store.weights[key] or 0, LEARN_WEIGHT_CAP) or 0
				store.ticks[key] = math.floor(((old or 0) * weight + tick * t.factors) / (weight + t.factors) * 10 + 0.5) / 10
				store.weights[key] = weight + t.factors
				DropSnapshots(key)
				learned = learned + 1
				Trace("LEARN %s: %.1f a tick (tooltip %.1f)", t.name, store.ticks[key], t.descTick)
			end
		end
	end
	return learned
end

local function ReadableTable(v)
	if ns.IsSecret(v) or type(v) ~= "table" then
		return false
	end
	if type(canaccesstable) ~= "function" then
		return true
	end
	local ok, allowed = pcall(canaccesstable, v)
	return ok and allowed == true
end

-- Your per-spell damage totals for the current fight from the game's damage meter, or nil and
-- "wait" (not filled in yet) or another reason.
local function MeterRows()
	local meter = C_DamageMeter
	if type(meter) ~= "table" or type(meter.GetCombatSessionSourceFromType) ~= "function" then
		return nil, "no damage meter"
	end
	local ok, rows, why = pcall(function()
		local source = meter.GetCombatSessionSourceFromType(Enum.DamageMeterSessionType.Current,
			Enum.DamageMeterType.DamageDone, UnitGUID("player"))
		if not ReadableTable(source) or not ReadableTable(source.combatSpells) then
			return nil, "wait"
		end
		local list, out = source.combatSpells, {}
		local count = #list
		if ns.IsSecret(count) or count == 0 then
			return nil, "wait"
		end
		for i = 1, count do
			local row = list[i]
			if ReadableTable(row) then
				if ns.IsSecret(row.totalAmount) or ns.IsSecret(row.spellID) then
					return nil, "wait"
				end
				out[#out + 1] = { spellID = row.spellID, totalAmount = row.totalAmount }
			end
		end
		return out
	end)
	if not ok then
		return nil, "unreadable"
	end
	return rows, why
end

local function LearnAfterCombat(counted, triesLeft)
	if InCombatLockdown() then
		return -- a new fight started before the meter could be read
	end
	local rows, why = MeterRows()
	if not rows and why == "wait" and triesLeft > 0 then
		C_Timer.After(METER_RETRY, function()
			LearnAfterCombat(counted, triesLeft - 1)
		end)
		return
	end
	if rows then
		D.LearnFromMeter(rows, counted)
	else
		Trace("LEARN skipped: damage meter %s", tostring(why))
	end
end

-- PLAYER_REGEN_ENABLED: the meter's totals become readable a moment after the fight ends.
function D.CombatEnded()
	local counted = TakeTally()
	if next(counted.keys) == nil then
		return
	end
	C_Timer.After(METER_RETRY, function()
		LearnAfterCombat(counted, METER_TRIES)
	end)
end

-- Forgets every learned tick size and what's being tracked.
function D.Reset()
	local store = Store()
	store.ticks, store.weights, store.immune = {}, {}, {}
	byMob, sent, lastCast, lastOutcome, comboCheck = {}, {}, nil, nil, nil
	tally, untracked, taught = {}, {}, {}
end

-- Learned sizes as { name, key, tick } rows, for /fd dots.
function D.Learned()
	local out = {}
	for key, tick in pairs(Store().ticks) do
		local id, points = tostring(key):match("^(%d+)x?(%d*)$")
		local name = id and Plain(C_Spell.GetSpellName, tonumber(id)) or tostring(key)
		out[#out + 1] = { name = name, points = tonumber(points), tick = tick, key = tostring(key) }
	end
	table.sort(out, function(a, b)
		return a.key < b.key
	end)
	return out
end
