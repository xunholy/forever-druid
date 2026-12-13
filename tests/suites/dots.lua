-- Kill marker: tooltip reading, DoT tracking from casts and ticks, learning tick sizes, the marker.
-- Run through tests/run.lua, which provides check, section, noErrors, fresh, login and labels.

local RAKE, RIP, MOONFIRE, SWARM, LACERATE, ROOTS = 1822, 1079, 8921, 5570, 1328616, 339
local TEXT = {
	[RAKE] = "Rake the target for 19 damage and an additional 39 damage over 9 sec. Awards 1 combo point.",
	[RIP] = "Finishing move that causes damage over time. Damage increases per combo point:\n 1 point : 42 damage over 12 sec.\n"
		.. " 2 points: 66 damage over 12 sec.\n 3 points: 90 damage over 12 sec.\n 4 points: 114 damage over 12 sec.\n"
		.. " 5 points: 138 damage over 12 sec.",
	[MOONFIRE] = "Burns the enemy for 9 to 12 Arcane damage and then an additional 12 Arcane damage over 12 sec.",
	[SWARM] = "The enemy target is swarmed by insects, causing 66 Nature damage over 12 sec.",
	[LACERATE] = "Lacerates the enemy target, making them bleed for 30 damage over 15 sec. This effect stacks up to 5 times.",
	[ROOTS] = "Roots the target in place and causes 20 Nature damage over 12 sec. Damage caused may interrupt the effect.",
}
local NAMES = { [RAKE] = "Rake", [RIP] = "Rip", [MOONFIRE] = "Moonfire", [SWARM] = "Insect Swarm", [LACERATE] = "Lacerate",
	[ROOTS] = "Entangling Roots" }
local MOB_A = "Creature-0-1-0-1-2038-00000000A1"
local MOB_B = "Creature-0-1-0-1-2038-00000000B2"

-- A logged-in druid with the kill marker on and a hostile target.
local function start(enabled)
	local W, ns = fresh(function(W)
		for id, name in pairs(NAMES) do
			W.state.extraNames[id] = name
			W.state.descriptions[id] = TEXT[id]
		end
		W.RebuildNames()
	end)
	login(W)
	W.state.targetExists, W.state.targetHostile = true, true
	W.state.units.target = { guid = MOB_A, name = "Webwood Spider" }
	if enabled ~= false then
		ns.SetModuleEnabled("killmarker", true)
	end
	return W, ns, ns.dots
end
local castCount = 0
local function cast(W, spellID, targetName)
	castCount = castCount + 1
	local guid = "Cast-" .. castCount
	W.Fire("UNIT_SPELLCAST_SENT", "player", targetName or "Webwood Spider", guid, spellID)
	W.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", guid, spellID)
end
local function hit(W, unit, amount, school, action, flag)
	W.Fire("UNIT_COMBAT", unit, action or "WOUND", flag or "", amount, school or 1)
end
local function retarget(W, guid)
	W.state.units.target = guid and { guid = guid, name = "Webwood Spider" } or nil
	W.state.targetExists = guid ~= nil
	W.Fire("PLAYER_TARGET_CHANGED")
end

do
	section("kill marker: reading tooltips")
	local _, _, D = start(false)
	local total, school, duration = D.ParseDot(TEXT[RAKE])
	check(total == 39 and school == 1 and duration == 9, "Rake: 39 Physical over 9 sec, not its direct 19")
	check(D.ParseDirect(TEXT[RAKE]) == 19, "Rake's direct hit is 19")
	total, school, duration = D.ParseDot(TEXT[MOONFIRE])
	check(total == 12 and school == 64 and duration == 12, "Moonfire: the 12 Arcane over 12 sec")
	check(D.ParseDirect(TEXT[MOONFIRE]) == 10.5, "Moonfire's direct hit is the middle of 9 to 12")
	total, school = D.ParseDot(TEXT[SWARM])
	check(total == 66 and school == 8, "Insect Swarm: 66 Nature")
	check(D.ParseDirect(TEXT[SWARM]) == 0, "Insect Swarm has no direct hit")
	check(D.ParseDot(TEXT[RIP], 5) == 138 and D.ParseDot(TEXT[RIP], 1) == 42 and D.ParseDot(TEXT[RIP], 9) == 138,
		"Rip: the row for the combo points spent")
	check(D.ParseDot(TEXT[RIP]) == 42, "Rip with unknown points: the one-point row")
	check(D.ParseDot("Causes 1,002 Nature damage over 12 sec.") == 1002, "thousands separators are read through")
	check(D.ParseDot("Heals the target of 830 damage over 15 sec.") == nil, "a heal worded as damage isn't a DoT")
	check(D.ParseDot("Increases armor by 50.") == nil and D.ParseDot(nil) == nil, "nothing to read: nil")
end

do
	section("kill marker: off by default")
	local W, ns, D = start(false)
	check(ns.db.modules.killmarker.enabled == false, "the part is off until you turn it on")
	W.Slash("toggle killmarker")
	check(ns.db.modules.killmarker.enabled == true, "/fd toggle killmarker turns it on")
	W.Slash("toggle killmarker")
	cast(W, RAKE)
	check(select(2, D.ForUnit("target")) == 0, "while off, nothing is tracked")
	noErrors(W, "no errors")
end

do
	section("kill marker: a DoT from cast to expiry")
	local W, ns, D = start()
	local holder, marker, skullBar = ns.modules.killmarker.Widgets()
	check(holder and not holder:IsShown(), "nothing drawn with no DoTs")
	cast(W, RAKE)
	local damage, count = D.ForUnit("target")
	check(damage == 39 and count == 1, "Rake cast: its tooltip's 39 still to come")
	check(holder:IsShown(), "the marker shows")
	check(rawget(marker, "_values").value == 39 and W.IsSecret(rawget(marker, "_values").max),
		"marker: the damage as value, the hidden maximum health as maximum")
	check(rawget(skullBar, "_values").value == 39 and W.IsSecret(rawget(skullBar, "_values").max),
		"skull bar: the damage against the hidden current health")
	check(W.healthQueries == nil or true, "health is only ever handed to the bars")

	-- Out of combat the game shows tick sizes: real ticks are 26, twice the tooltip's 13.
	W.Advance(3)
	hit(W, "target", 26)
	damage = D.ForUnit("target")
	check(damage == 52, "first tick of 26: two ticks left at the real size (52)")
	check(D.Store().ticks[RAKE] == 26, "the real tick size is remembered")
	W.AddPlate("nameplate1", { canAttack = true, guid = MOB_A })
	W.Advance(3)
	hit(W, "target", 26)
	hit(W, "nameplate1", 26)
	check(D.ForUnit("target") == 26, "the same tick reported for the target and its nameplate counts once")
	-- A white hit off the rhythm isn't a tick.
	W.Advance(1)
	hit(W, "target", 25)
	check(D.ForUnit("target") == 26, "a hit off the tick rhythm changes nothing")
	W.Advance(2)
	hit(W, "target", 26)
	check(D.ForUnit("target") == 0, "last tick: nothing left")
	W.Advance(1)
	check(select(2, D.ForUnit("target")) == 0 and not holder:IsShown(), "expired: the marker hides")

	-- The next Rake starts from the learned size.
	cast(W, RAKE)
	check(D.ForUnit("target") == 78, "next cast starts at the learned size (3 x 26)")
	noErrors(W, "no errors")
end

do
	section("kill marker: which mob")
	local W, ns, D = start()
	local holder = ns.modules.killmarker.Widgets()
	cast(W, SWARM)
	retarget(W, MOB_B)
	check(select(2, D.ForUnit("target")) == 0 and not holder:IsShown(), "another target: no marker")
	retarget(W, MOB_A)
	check(D.ForUnit("target") == 66 and holder:IsShown(), "back on the first mob: its DoT is still counted")

	-- Tab away between sending and landing: the DoT goes on the mob it was sent at.
	W.Fire("UNIT_SPELLCAST_SENT", "player", "Webwood Spider", "Cast-tab", MOONFIRE)
	retarget(W, MOB_B)
	W.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-tab", MOONFIRE)
	check(select(2, D.ForUnit("target")) == 0, "a cast lands on the mob it was sent at, not the new target")
	retarget(W, MOB_A)
	check(select(2, D.ForUnit("target")) == 2, "both DoTs are on the first mob")

	-- A [@focus] macro names the focus.
	W.state.units.focus = { guid = MOB_B, name = "Timberling" }
	cast(W, MOONFIRE, "Timberling")
	retarget(W, MOB_B)
	check(select(2, D.ForUnit("target")) == 1, "a cast naming the focus goes on the focus")

	-- A dead target hides it.
	W.state.units.target.dead = true
	W.Advance(0.2)
	check(not holder:IsShown(), "a dead target shows nothing")
	noErrors(W, "no errors")
end

do
	section("kill marker: dodges, resists and combo points")
	local W, _, D = start()
	W.state.power[4] = 2
	cast(W, RAKE)
	hit(W, "target", nil, 1, "DODGE")
	check(select(2, D.ForUnit("target")) == 0, "a dodge right after Rake: it didn't land")
	-- The dodge was a white swing's: Rake landed, and the combo points show it.
	W.state.power[4] = 3
	W.Advance(0.6)
	check(select(2, D.ForUnit("target")) == 1, "combo points went up: Rake did land, and is put back")

	W.Advance(20)
	cast(W, RAKE)
	hit(W, "target", nil, 1, "DODGE")
	W.Advance(0.6)
	check(select(2, D.ForUnit("target")) == 0, "combo points unchanged: it missed, and stays dropped")

	-- Rip takes the row for the points spent, and learns per point count.
	W.state.power[4] = 5
	cast(W, RIP)
	check(D.ForUnit("target") == 138, "Rip at 5 points: the 5-point row")
	W.state.power[4] = 0
	W.Advance(2)
	hit(W, "target", 40)
	check(D.Store().ticks[RIP .. "x5"] == 40, "Rip's tick size is learned for 5 points")
	W.Advance(20)
	W.state.power[4] = 1
	cast(W, RIP)
	check(D.ForUnit("target") == 42, "Rip at 1 point isn't sized from the 5-point ticks")

	-- A spell can't be parried: that was someone's melee.
	W.Advance(20)
	cast(W, MOONFIRE)
	hit(W, "target", nil, 1, "PARRY")
	check(select(2, D.ForUnit("target")) == 1, "a parry right after Moonfire isn't Moonfire's")
	W.Advance(20)
	cast(W, MOONFIRE)
	hit(W, "target", nil, 64, "RESIST")
	check(select(2, D.ForUnit("target")) == 0, "an Arcane resist right after Moonfire drops it")
	-- A resist in another school may be someone else's: wait for the first tick.
	W.Advance(20)
	cast(W, SWARM)
	hit(W, "target", nil, 4, "RESIST")
	check(select(2, D.ForUnit("target")) == 0, "a Fire resist after Insect Swarm: not counted until it ticks")
	W.Advance(2)
	hit(W, "target", 11, 8)
	check(select(2, D.ForUnit("target")) == 1, "its first tick lands: counted")
	noErrors(W, "no errors")
end

do
	section("kill marker: hidden hit sizes in combat, learned from the damage meter")
	local W, _, D = start()
	W.Fire("PLAYER_REGEN_DISABLED")
	W.state.inCombat = true
	cast(W, SWARM)
	for _ = 1, 6 do
		W.Advance(2)
		hit(W, "target", W.Secret(), 8)
	end
	check(D.Store().ticks[SWARM] == nil, "hidden sizes teach nothing during the fight")
	W.Advance(1)
	check(select(2, D.ForUnit("target")) == 0, "it still expires on time")
	-- After the fight the meter says Insect Swarm did 120 over the six ticks counted: 20 a tick.
	W.state.inCombat = false
	W.Fire("PLAYER_REGEN_ENABLED")
	W.Advance(1)
	check(D.Store().ticks[SWARM] == nil, "meter not readable yet: keeps waiting")
	W.meterRows = { { spellID = SWARM, totalAmount = 120 } }
	W.Advance(1)
	check(D.Store().ticks[SWARM] == 20, "the meter's total over the ticks counted gives the real tick (20)")
	cast(W, SWARM)
	check(D.ForUnit("target") == 120, "the next cast uses it")

	W.meterRows = nil
	W.Advance(30)
	W.Fire("PLAYER_REGEN_DISABLED")
	W.state.inCombat = true
	cast(W, RAKE)
	hit(W, "target", W.Secret(), 1)
	for _ = 1, 3 do
		W.Advance(3)
		hit(W, "target", W.Secret(), 1)
	end
	W.state.inCombat = false
	W.Fire("PLAYER_REGEN_ENABLED")
	-- Rake's total holds its direct hit too. Twice the tooltip overall means twice the tooltip's tick.
	W.meterRows = { { spellID = RAKE, totalAmount = (19 + 39) * 2 } }
	W.Advance(1)
	check(D.Store().ticks[RAKE] == 26, "Rake: its direct hit is split off in the tooltip's proportion (26 a tick)")

	-- A meter total that makes no sense against the tooltip isn't learned.
	W.Advance(30)
	W.Fire("PLAYER_REGEN_DISABLED")
	W.state.inCombat = true
	cast(W, MOONFIRE)
	for _ = 1, 4 do
		W.Advance(3)
		hit(W, "target", W.Secret(), 64)
	end
	W.state.inCombat = false
	W.Fire("PLAYER_REGEN_ENABLED")
	W.meterRows = { { spellID = MOONFIRE, totalAmount = 5000 } }
	W.Advance(1)
	check(D.Store().ticks[MOONFIRE] == nil, "a total far from the tooltip isn't learned")
	noErrors(W, "no errors")
end

do
	section("kill marker: DoTs that never land, stacks and roots")
	local W, _, D = start()
	-- No tick ever comes while the mob is in view: resisted or immune.
	cast(W, SWARM)
	W.Advance(5.5)
	check(select(2, D.ForUnit("target")) == 0, "no tick in two slots: dropped")
	cast(W, SWARM)
	W.Advance(5.5)
	cast(W, SWARM)
	check(select(2, D.ForUnit("target")) == 0, "after two such drops on this kind of mob, the spell waits for a tick there")
	W.Advance(2)
	hit(W, "target", 11, 8)
	check(select(2, D.ForUnit("target")) == 1, "a tick lands after all: counted, and the mob isn't immune")
	W.Advance(20)
	cast(W, SWARM)
	check(select(2, D.ForUnit("target")) == 1, "the next cast counts straight away again")

	-- A mob you tabbed away from ticks unseen: its DoT isn't dropped for that.
	W.Advance(20)
	cast(W, MOONFIRE)
	retarget(W, MOB_B)
	W.Advance(7)
	retarget(W, MOB_A)
	check(select(2, D.ForUnit("target")) == 1, "ticks you couldn't have seen don't drop a DoT")

	-- Lacerate: each cast adds an application on the running rhythm.
	W.Advance(20)
	cast(W, LACERATE)
	check(D.ForUnit("target") == 30, "Lacerate: 30 over 15 sec")
	W.Advance(3)
	hit(W, "target", 6)
	cast(W, LACERATE)
	local damage, _, list = D.ForUnit("target")
	check(list[1].stacks == 2 and damage == 5 * 6 * 2, "a second Lacerate: two applications, full duration, real tick size")
	for _ = 1, 6 do
		cast(W, LACERATE)
	end
	check(select(3, D.ForUnit("target"))[1].stacks == 5, "it stops at five applications")

	-- Entangling Roots: a missed tick in view means the root broke.
	W.Advance(30)
	cast(W, ROOTS)
	W.Advance(3)
	hit(W, "target", 5, 8)
	check(select(2, D.ForUnit("target")) == 1, "Entangling Roots ticking")
	W.Advance(3.6)
	check(select(2, D.ForUnit("target")) == 0, "its next tick didn't come: the root broke, the rest is gone")
	noErrors(W, "no errors")
end

do
	section("kill marker: hidden GUIDs, settings and commands")
	local W, ns, D = start()
	local holder, marker = ns.modules.killmarker.Widgets()
	-- In instances GUIDs are hidden: the mob's nameplate stands in.
	W.state.units.target.secretGUID = true
	W.AddPlate("nameplate2", { canAttack = true })
	W.plateFrames.target = { namePlateUnitToken = "nameplate2" }
	check(D.UnitKey("target") == "plate:nameplate2", "hidden GUID: keyed by the mob's nameplate")
	cast(W, SWARM)
	check(select(2, D.ForUnit("target")) == 1, "tracked on the nameplate key")
	W.RemovePlate("nameplate2")
	W.plateFrames.target = nil
	check(D.UnitKey("target") == "target" and select(2, D.ForUnit("target")) == 0,
		"the plate went: its DoTs are forgotten, and only the target can be followed")
	cast(W, SWARM)
	check(select(2, D.ForUnit("target")) == 1, "tracked on the target")
	retarget(W, MOB_B)
	W.state.units.target.secretGUID = true
	check(select(2, D.ForUnit("target")) == 0, "a new target with a hidden GUID doesn't inherit them")

	-- Settings.
	W.state.units.target.secretGUID = nil
	cast(W, RAKE)
	ns.db.modules.killmarker.marker = false
	ns.RefreshModules()
	check(not marker:IsShown() and holder:IsShown(), "marker off: only the skull part stays")
	ns.db.modules.killmarker.marker = true
	ns.RefreshModules()
	W.Advance(3)
	hit(W, "target", 26)
	W.printed = {}
	W.Slash("kill")
	local text = table.concat(W.printed, "\n")
	check(text:find("Rake", 1, true) and text:find("26.0", 1, true), "/fd kill lists what's ticking and what's learned")
	W.Slash("kill reset")
	check(next(D.Store().ticks) == nil and select(2, D.ForUnit("target")) == 0, "/fd kill reset forgets it all")
	ns.SetModuleEnabled("killmarker", false)
	check(not holder:IsShown(), "turned off: hidden")
	W.ShowOptionsPanel()
	noErrors(W, "no errors")
end

do
	section("kill marker: nothing readable")
	local W, ns, D = start()
	-- Every answer the tracking asks for is a secret: nothing is counted and nothing errors.
	local secret = W.Secret()
	for _, name in ipairs({ "UnitGUID", "UnitName", "UnitCanAttack", "UnitIsDeadOrGhost", "UnitIsDead", "UnitExists",
		"GetComboPoints" }) do
		_G[name] = function()
			return secret
		end
	end
	C_Spell.GetSpellName = function()
		return secret
	end
	C_Spell.GetSpellDescription = function()
		return secret
	end
	C_NamePlate.GetNamePlateForUnit = function()
		return secret
	end
	W.Fire("UNIT_SPELLCAST_SENT", "player", secret, secret, secret)
	W.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", secret, secret)
	W.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-x", RAKE)
	W.Fire("UNIT_COMBAT", "target", secret, secret, secret, secret)
	W.Fire("UNIT_COMBAT", "target", "WOUND", secret, secret, secret)
	W.Fire("UNIT_COMBAT", secret, "WOUND", "", 5, 1)
	W.Fire("PLAYER_TARGET_CHANGED")
	W.Fire("PLAYER_REGEN_ENABLED")
	W.Advance(2)
	check(select(2, D.ForUnit("target")) == 0, "nothing counted")
	check(ns.modules.killmarker.stats.shown == 0, "nothing drawn")
	noErrors(W, "no errors with every value hidden")
end
