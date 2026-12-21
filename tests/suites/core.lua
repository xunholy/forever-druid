-- Login, forms, roles, upgrades, levelling helpers, and nothing loading off-druid or off-Forever.
-- Run through tests/run.lua, which provides check, section, noErrors, fresh, login and labels.

---------------------------------------------------------------------------
do
	local W, ns = fresh()
	section("login: feral-specced Skyborne druid in caster form")
	login(W)
	noErrors(W, "no Lua errors on login")
	check(ns.supported, "loads on a Forever druid")
	check(ns.profileName == "Default", "uses the Default profile")
	check(ns.tree == "feral" and ns.role == "feral", ("talent line feral, role feral (got %s/%s)"):format(tostring(ns.tree), tostring(ns.role)))
	check(ns.KnownSpell("readLeyline") == 1259705, "finds Forever's Read Leyline (1259705)")
	check(not ns.modules.manabar.bar:IsShown() and not ns.modules.manabar.attached.frame:IsShown(), "mana bars hidden in caster form")
	check(ns.global.lastVersion == ns.VERSION, "records the version for the update notice")

	local reminders = ns.modules.reminders
	local set = labels(reminders.active)
	check(set["Mark"], "reminds about Mark of the Wild")
	check(set["Seeds 0"], "reminds about Rebirth seeds")
	check(set["Ley line"], "Skyborne: reminds to attune at a ley line")
	check(not set["Thorns"], "no Thorns reminder outside Bear Form by default")

	local markButton
	for i, item in ipairs(reminders.active) do
		if item.label == "Mark" then
			markButton = _G["ForeverDruidReminder" .. i]
		end
	end
	check(markButton and markButton:GetAttribute("type") == "spell" and markButton:GetAttribute("spell") == "Mark of the Wild",
		"Mark reminder is a click-to-cast button for Mark of the Wild")

	W.state.auras["Mark of the Wild"] = { spellId = 5232, duration = 1800, expirationTime = W.now + 1800 }
	W.state.auras["Attuned"] = { spellId = 1259691, duration = 3600, expirationTime = W.now + 3600 }
	W.state.items[17034] = 5
	W.Fire("UNIT_AURA", "player", {})
	W.Fire("BAG_UPDATE_DELAYED")
	W.Advance(1)
	check(#reminders.active == 0, "reminders clear once buffed, attuned and stocked (" .. #reminders.active .. " left)")

	section("Cat Form: mana bar and cooldown row")
	W.state.form = 1
	W.Fire("UPDATE_SHAPESHIFT_FORM")
	W.Advance(0.1)
	check(ns.form == "cat" and ns.role == "cat", "form/role = cat")
	local manabar = ns.modules.manabar
	check(manabar.bar:IsShown(), "mana bar shown in Cat Form")
	check(manabar.text:GetText() == "<secret text>", "mana text formatted by the client from secret values")
	check(manabar.marker:IsShown(), "powershift cost marker shown (cost 400 of 4000)")
	check(manabar.bar._color and #manabar.bar._color == 3, "mana bar coloured through the curve")

	-- The second mana bar, attached to the player frame and blended into its art.
	local attached = manabar.attached
	local art = W.playerFrame.PlayerFrameContainer
	local main = W.playerFrame.PlayerFrameContent.PlayerFrameContentMain
	local point, relativeTo, relativePoint, x, y = attached.frame:GetPoint()
	check(attached.bar:IsShown() and attached.frame:IsShown(), "a second mana bar shows on the player frame in Cat Form")
	check(point == "TOPLEFT" and relativeTo == main and relativePoint == "TOPLEFT" and x == 85 and y == -73
		and attached.frame:GetWidth() == 124 and attached.frame:GetHeight() == 9,
		"blended: it sits in the slot Blizzard's art leaves under the power bar (85,-73, 124x9)")
	check(not art.FrameTexture:IsShown() and art.AlternatePowerFrameTexture:IsShown(),
		"and the player frame switches to its art with that slot, so the border runs round the bar")
	check(rawget(art.FrameFlash, "_atlas") == "UI-HUD-UnitFrame-Player-PortraitOn-ClassResource-InCombat"
		and rawget(W.playerPowerBar.ManaBarMask, "_atlas") == "Unit_BarMask"
		and rawget(attached.bar, "_barTexture") == "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Mana-Status",
		"with the matching combat glow, power bar mask and mana fill")
	check(attached.text:GetText() == "<secret text>" and attached.bar._color and #attached.bar._color == 3 and attached.marker:IsShown(),
		"same text, colouring and powershift marker as the HUD bar, from secret values")
	PlayerFrame_ToPlayerArt()
	check(not art.FrameTexture:IsShown() and art.AlternatePowerFrameTexture:IsShown(), "Blizzard redrawing the frame art doesn't undo it")

	-- Leaving the form gives the frame its plain art back.
	W.state.form = 0
	W.Fire("UPDATE_SHAPESHIFT_FORM")
	W.Advance(0.1)
	check(not attached.frame:IsShown() and art.FrameTexture:IsShown() and not art.AlternatePowerFrameTexture:IsShown()
		and rawget(art.FrameFlash, "_atlas") == "UI-HUD-UnitFrame-Player-PortraitOn-InCombat"
		and rawget(W.playerPowerBar.ManaBarMask, "_atlas") == "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Mana-Mask",
		"back in caster form: bar gone and the player frame's own art, glow and mask restored")
	W.state.form = 1
	W.Fire("UPDATE_SHAPESHIFT_FORM")
	W.Advance(0.1)

	-- Plain: a bar hanging under the frame, for anyone who prefers it or whose frame art differs.
	ns.db.modules.manabar.attachBlend = false
	manabar:Refresh()
	point, relativeTo, relativePoint = attached.frame:GetPoint()
	check(point == "TOPLEFT" and relativeTo == W.playerPowerBar and relativePoint == "BOTTOMLEFT" and attached.frame:GetHeight() == 9
		and art.FrameTexture:IsShown() and not art.AlternatePowerFrameTexture:IsShown()
		and rawget(attached.bar, "_barTexture") == "Interface\\TargetingFrame\\UI-StatusBar",
		"blend off: it hangs off the power bar instead and the frame keeps its plain art")
	ns.db.modules.manabar.attachHeight, ns.db.modules.manabar.attachOffset = 12, -6
	manabar:Refresh()
	check(attached.frame:GetHeight() == 12 and select(5, attached.frame:GetPoint()) == -6, "plain bar: height and nudge follow the settings")
	ns.db.modules.manabar.attachBlend, ns.db.modules.manabar.attachHeight = true, 9
	manabar:Refresh()
	check(select(5, attached.frame:GetPoint()) == -79 and art.AlternatePowerFrameTexture:IsShown(), "blended again; the nudge still applies")
	ns.db.modules.manabar.attachOffset = 0

	ns.db.modules.manabar.hud = false
	manabar:Refresh()
	check(not manabar.bar:IsShown() and not manabar.anchor:IsShown() and attached.bar:IsShown(), "the HUD bar can be off with the attached one on")
	ns.db.modules.manabar.hud, ns.db.modules.manabar.attach = true, false
	manabar:Refresh()
	check(manabar.bar:IsShown() and not attached.frame:IsShown() and art.FrameTexture:IsShown(),
		"or the attached one off with the HUD bar on, and the frame art plain again")
	ns.db.modules.manabar.attach = true
	manabar:Refresh()
	check(manabar.bar:IsShown() and attached.bar:IsShown(), "both on together")
	W.playerFrame.state = "vehicle"
	art.FrameTexture:Hide()
	manabar:Refresh()
	check(not art.FrameTexture:IsShown() and not art.AlternatePowerFrameTexture:IsShown(), "in a vehicle the game's vehicle art is left alone")
	W.playerFrame.state = "player"
	art.FrameTexture:Show()
	W.noPlayerFrame = true
	manabar:Refresh()
	check(not attached.frame:IsShown() and manabar.bar:IsShown(), "player frame replaced by another addon: no attached bar, HUD bar unaffected")
	W.noPlayerFrame = nil
	manabar:Refresh()
	ns.SetModuleEnabled("manabar", false)
	check(not attached.frame:IsShown() and not manabar.anchor:IsShown() and art.FrameTexture:IsShown()
		and not art.AlternatePowerFrameTexture:IsShown(), "turning the part off hides both and restores the frame art")
	ns.SetModuleEnabled("manabar", true)
	check(attached.frame:IsShown() and manabar.bar:IsShown(), "and on again shows both")

	check(ns.modules.combopoints == nil and ns.anchors.combopoints == nil,
		"no combo point pips of our own: the game shows them on the target frame")

	local cooldowns = ns.modules.cooldowns
	check(cooldowns.count == 8, "cat row: 6 cat spells + 2 Skyborne racials (got " .. tostring(cooldowns.count) .. ")")

	section("combat: auras go secret, power stays secret")
	W.state.auras["Clearcasting"] = { spellId = 16870, duration = 15, expirationTime = W.now + 15 }
	W.state.auras["Tiger's Fury"] = { spellId = 5217, duration = 6, expirationTime = W.now + 6 }
	W.Fire("UNIT_AURA", "player", {})
	W.Advance(0.2)
	local buffs, target = ns.modules.buffs, ns.modules.targetauras
	local function Seen(row, group)
		return table.concat(W.SeenIn(row.frame, group), ",")
	end
	check(Seen(buffs.row) == "5217,16870", "buffs: Clearcasting and Tiger's Fury shown out of combat (" .. Seen(buffs.row) .. ")")

	W.state.targetExists = true
	W.state.targetHostile = true
	W.state.targetAuras = {
		{ spellId = 9896, auraInstanceID = 501 },
		{ spellId = 9904, auraInstanceID = 502 },
	}
	W.state.targetOtherDebuffs = { { spellId = 12721, name = "Deep Wounds" } }
	W.Fire("PLAYER_TARGET_CHANGED")
	W.Advance(0.2)
	check(Seen(target.row) == "9896,9904", "target: my Rip and Rake, not someone else's debuff (" .. Seen(target.row) .. ")")

	-- The client fires PLAYER_REGEN_DISABLED just before lockdown starts.
	W.Fire("PLAYER_REGEN_DISABLED")
	W.state.inCombat = true
	W.state.secretAuras = true
	W.Fire("UNIT_POWER_FREQUENT", "player", "MANA")
	W.Fire("UNIT_POWER_FREQUENT", "player", "ENERGY")
	W.Fire("UNIT_MAXPOWER", "player")
	W.Fire("SPELL_UPDATE_COOLDOWN")
	W.Fire("UNIT_AURA", "player", {})
	W.Fire("UNIT_AURA", "target", {})
	W.Advance(3)
	noErrors(W, "no Lua errors or blocked actions in combat")
	check(cooldowns.stats.durationCalls > 0 and cooldowns.stats.durationFailures == 0, "cooldowns drawn from duration objects")
	check(Seen(buffs.row) == "5217,16870" and Seen(target.row) == "9896,9904", "buffs and target debuffs carry on in combat")
	W.state.auras["Barkskin"] = { spellId = 22812, duration = 15, expirationTime = W.now + 15 }
	W.state.targetAuras[3] = { spellId = 9835, auraInstanceID = 503 }
	W.Fire("UNIT_AURA", "player")
	check(Seen(buffs.row) == "5217,16870,22812" and Seen(target.row) == "9896,9904,9835", "and ones gained mid-fight appear")
	W.state.auras["Barkskin"] = nil
	check(#reminders.active == 0, "reminders hidden in combat")

	check(ForeverDruidProbe and #ForeverDruidProbe.snapshots >= 2, "probe auto-snapshots at login and first combat")
	local snaps = ForeverDruidProbe and ForeverDruidProbe.snapshots or {}
	local snap = { power = { mana = {} } }
	for _, each in ipairs(snaps) do
		if each.tag == "combat" then
			snap = each
		end
	end
	check(snap.tag == "combat" and snap.power.mana.value == "<secret>", "combat snapshot records mana as <secret>")
	check(snap.auraSecrecy and snap.auraSecrecy.clearcasting and snap.auraSecrecy.clearcasting.secret == true, "probe records per-aura secrecy")
	check(snap.moduleStats and snap.moduleStats.targetauras, "probe records module stats")

	W.Slash("unlock")
	check(not ns.db.unlocked, "unlock refused during combat")

	section("leave combat, Bear Form")
	W.state.inCombat = false
	W.state.secretAuras = false
	W.Fire("PLAYER_REGEN_ENABLED")
	W.state.form = 2
	W.Fire("UPDATE_SHAPESHIFT_FORM")
	W.Advance(1)
	check(ns.role == "bear", "role = bear")
	check(cooldowns.count == 6, "bear row: Enrage, Barkskin, Innervate, Rebirth + 2 racials (got " .. tostring(cooldowns.count) .. ")")
	check(labels(reminders.active)["Thorns"], "Thorns reminder in Bear Form")

	section("mounting hides the HUD")
	W.state.mounted = true
	W.Fire("PLAYER_MOUNT_DISPLAY_CHANGED")
	W.Advance(0.2)
	check(not ns.root:IsShown(), "root hidden while mounted")
	W.state.mounted = false
	W.Fire("PLAYER_MOUNT_DISPLAY_CHANGED")
	W.Advance(0.2)
	check(ns.root:IsShown(), "root shown again after dismounting")

	section("slash commands, custom cooldowns, profiles, options panel")
	for _, cmd in ipairs({ "", "help", "status", "unlock", "lock", "reset", "toggle manabar", "toggle manabar",
		"toggle nope", "cd add all Nature's Grasp", "cd add bear Growl", "cd list", "cd remove bear Growl", "cd add moon Wrath",
		"probe", "config", "profile", "profile list" }) do
		W.Slash(cmd)
	end
	W.Advance(0.5)
	noErrors(W, "all slash commands run cleanly")
	check(ns.db.modules.manabar.enabled == true, "toggle twice leaves the mana bar on")
	check(#ns.db.modules.cooldowns.extra.all == 1, "custom cooldown stored")
	check(ns.db.unlocked == false, "lock state restored")
	check(W.ShowOptionsPanel(), "options panel registered and shown")
	noErrors(W, "options panel widgets refresh cleanly")

	W.Slash("profile use Tank")
	check(ns.profileName == "Tank" and ns.global.chars[ns.charKey] == "Tank" and ns.db == ns.global.profiles.Tank, "profile switched at once")
	ns.db.modules.manabar.width = 300
	W.Slash("profile use Default")
	check(ns.db.modules.manabar.width ~= 300 and ns.anchors.manabar:GetWidth() ~= 300, "and back, with the bar redrawn")
	W.Slash("profile copy Tank")
	check(ns.db.modules.manabar.width == 300 and ns.anchors.manabar:GetWidth() == 300, "copying another profile redraws too")
	W.Slash("profile reset")
	check(ns.db.modules.manabar.width == ns.defaults.modules.manabar.width, "reset puts the defaults back")
	W.state.inCombat = true
	W.Slash("profile use Tank")
	W.Slash("profile reset")
	W.state.inCombat = false
	check(ns.profileName == "Default" and #W.blocked == 0, "no profile changes in combat")
	W.Slash("profile delete Default")
	check(ns.global.profiles.Default ~= nil, "the active profile can't be deleted")
	W.Slash("profile delete Tank")
	check(ns.global.profiles.Tank == nil and ns.global.chars[ns.charKey] == "Default", "deleting another profile moves its characters to Default")

	ForeverDruid_OnAddonCompartmentClick(nil, "RightButton")
	check(ns.db.unlocked == true, "addon compartment right-click unlocks")
	ForeverDruid_OnAddonCompartmentClick(nil, "RightButton")
	ForeverDruid_OnAddonCompartmentClick(nil, "LeftButton")
	noErrors(W, "addon compartment entry works")
end

---------------------------------------------------------------------------
do
	local W, ns = fresh()
	section("friendly target shows my HoTs; restoration role; missing talent API")
	W.state.trees = { { "Balance", 0 }, { "Feral Combat", 0 }, { "Restoration", 31 } }
	login(W)
	check(ns.role == "healer", "resto points -> healer role (got " .. tostring(ns.role) .. ")")
	W.state.targetExists = true
	W.state.targetHostile = false
	W.state.targetAuras = { { spellId = 9841, auraInstanceID = 9 } }
	W.Fire("PLAYER_TARGET_CHANGED")
	W.Advance(0.2)
	check(W.SeenIn(ns.modules.targetauras.row.frame, "helpful")[1] == 9841, "my Rejuvenation on a friendly target is shown")
	C_Traits = nil
	W.Fire("TRAIT_CONFIG_UPDATED")
	W.Advance(0.2)
	check(ns.role == "caster", "falls back to caster role without talent data (got " .. tostring(ns.role) .. ")")
	noErrors(W, "no errors")
end

---------------------------------------------------------------------------
do
	local W, ns = fresh()
	section("review regressions: combat state inside PLAYER_REGEN_DISABLED, deferred hides")
	login(W)
	ns.db.fadeOutOfCombat = 0.3
	ns.db.modules.cooldowns.hideOutOfCombat = true
	ns.UpdateVisibility()
	ns.modules.cooldowns:Refresh()
	local manaAnchor = ns.anchors.manabar
	W.Advance(0.2)
	check(manaAnchor:GetAlpha() < 1 and manaAnchor:GetAlpha() > 0.3, "fading eases out")
	W.Advance(0.5)
	check(manaAnchor:GetAlpha() == 0.3, "HUD faded to 0.3 out of combat")
	W.state.targetExists, W.state.targetHostile = true, true
	W.Fire("PLAYER_TARGET_CHANGED")
	W.Advance(0.1)
	check(manaAnchor:GetAlpha() == 1, "back at once with an enemy targeted")
	ns.db.wakeOnTarget = false
	ns.UpdateVisibility()
	W.Advance(0.6)
	check(manaAnchor:GetAlpha() == 0.3, "unless that's turned off")
	W.state.targetExists, W.state.targetHostile = false, false
	check(not ns.modules.cooldowns.anchor:IsShown(), "cooldowns hidden out of combat when asked")

	-- InCombatLockdown() is still false while PLAYER_REGEN_DISABLED handlers run.
	W.Fire("PLAYER_REGEN_DISABLED")
	check(manaAnchor:GetAlpha() == 1, "HUD at full opacity as combat starts")
	check(ns.modules.cooldowns.anchor:IsShown(), "cooldowns shown as combat starts")
	W.state.inCombat = true

	W.Slash("toggle reminders")
	check(ns.modules.reminders.hideAfterCombat, "disabling reminders in combat defers the hide")
	W.Advance(1)
	noErrors(W, "no errors or blocked actions")

	-- PLAYER_REGEN_ENABLED fires after lockdown has ended.
	W.state.inCombat = false
	W.Fire("PLAYER_REGEN_ENABLED")
	W.Advance(0.5)
	check(not ns.modules.reminders.anchor:IsShown(), "reminders hidden once combat ended")
	W.Advance(0.2)
	check(manaAnchor:GetAlpha() == 0.3, "HUD fades again after combat")
	noErrors(W, "no blocked actions after combat")
end

---------------------------------------------------------------------------
do
	local W, ns = fresh()
	section("/reload in the middle of combat")
	W.state.inCombat = true
	W.state.secretAuras = true
	login(W)
	W.Advance(1)
	noErrors(W, "login under combat lockdown creates no secure frames and errors nothing")
	check(#ns.modules.reminders.active == 0, "reminders wait for combat to end")
	W.state.inCombat = false
	W.state.secretAuras = false
	W.Fire("PLAYER_REGEN_ENABLED")
	W.Advance(1)
	check(#ns.modules.reminders.active > 0, "reminders appear once combat ends")
	noErrors(W, "no blocked actions after combat")
end

---------------------------------------------------------------------------
do
	local W, ns = fresh(function(W)
		ForeverDruidCharDB = { modules = { manabar = { width = 222 } }, unlocked = false, positions = {} }
	end)
	section("upgrade from v0.1.0 per-character settings")
	login(W)
	check(ns.db.modules.manabar.width == 222, "old per-character settings carried into the profile")
	check(ForeverDruidCharDB == nil, "legacy per-character table cleared")
	noErrors(W, "no errors")
end

---------------------------------------------------------------------------
do
	local W, ns = fresh(function(W)
		W.unknownEvents = { LEARNED_SPELL_IN_SKILL_LINE = true, PLAYER_CONTROL_LOST = true }
	end)
	section("events this client doesn't have are tolerated")
	login(W)
	W.Advance(6)
	noErrors(W, "no errors with unknown events")
end

---------------------------------------------------------------------------
-- Nothing may exist on another class or another client: no frames, timers, modules or saved data.
local function inert(label, setup)
	local before -- the stub's own frames (UIParent and so on)
	local W, ns = fresh(function(W0)
		setup(W0)
		before = #W0.frames
	end)
	section(label .. ": nothing loads")
	check(not ns.supported and ns.modules == nil and ns.On == nil, "no module or event code loaded")
	check(#W.frames == before and #W.timers == 0, ("no frames or timers created (%d, %d)"):format(#W.frames - before, #W.timers))
	login(W)
	W.state.inCombat = true
	W.Fire("PLAYER_REGEN_DISABLED")
	W.Advance(6)
	check(#W.frames == before and #W.timers == 0, "still none after login and combat")
	check(ForeverDruidDB == nil and ForeverDruidProbe == nil, "nothing written to saved variables")
	W.printed = {}
	W.Slash("probe")
	check(#W.printed == 1 and W.printed[1]:find("only runs on a druid on WoW Forever", 1, true), "/fd says why it's off")
	local ok = pcall(function()
		ForeverDruid_ToggleUnlock()
		ForeverDruid_OpenQuickMenu()
		ForeverDruid_OpenOptions()
		ForeverDruid_OnAddonCompartmentEnter()
		ForeverDruid_OnAddonCompartmentLeave()
		ForeverDruid_OnAddonCompartmentClick()
	end)
	check(ok, "bound keys and the addon compartment do nothing, without errors")
	noErrors(W, "no errors")
end
inert("warlock on Forever", function(W)
	W.state.class = "WARLOCK"
end)
inert("druid on another client", function()
	WOW_PROJECT_ID = 1
end)

do
	local W, ns = fresh(function(W)
		W.state.class = nil -- the client can't name the class while files load
	end)
	section("class unknown at load, not a druid at login: nothing starts")
	W.state.class = "WARLOCK"
	login(W)
	W.Advance(6)
	check(ns.supported and not ns.modules.manabar.initialized, "loaded, but no part was started")
	noErrors(W, "no errors")
end

---------------------------------------------------------------------------
do
	section("role: close talent split guesses Feral, and you can pick your caster-form role")
	local W, ns = fresh(function(W)
		W.state.trees = { { "Balance", 0 }, { "Feral Combat", 4 }, { "Restoration", 5 } }
	end)
	login(W)
	check(ns.tree == "feral" and ns.role == "feral", "4 Feral / 5 Restoration: treated as Feral (got " .. tostring(ns.role) .. ")")
	ns.db.role = "healer"
	ns.UpdateRole()
	check(ns.role == "healer", "picked Healer: caster-form role is healer")
	W.state.form = 1
	W.Fire("UPDATE_SHAPESHIFT_FORM")
	W.Advance(0.5)
	check(ns.role == "cat", "Cat Form still decides its own role")
	W.state.form = 0
	W.Fire("UPDATE_SHAPESHIFT_FORM")
	W.Advance(0.5)
	check(ns.role == "healer", "back in caster form: your pick again")
	ns.db.role = "auto"
	ns.UpdateRole()
	noErrors(W, "no errors")

	local W2, ns2 = fresh(function(W)
		W.state.trees = { { "Balance", 0 }, { "Feral Combat", 2 }, { "Restoration", 11 } }
	end)
	login(W2)
	check(ns2.role == "healer", "a clear Restoration build stays a healer")
	noErrors(W2, "no errors")
end

---------------------------------------------------------------------------
do
	section("levelling helpers: restock, trainer visit, class quests; probe capability checks")
	local W, ns = fresh(function(W)
		W.state.level = 20
		table.insert(W.state.spellbook, { 21849, "Gift of the Wild" })
	end)
	login(W)
	W.Advance(5)
	-- Rebirth rank 1 needs Maple Seed; Gift of the Wild rank 1 needs Wild Berries.
	W.state.items[17034] = 1
	W.merchant = {
		{ item = 17034, name = "Maple Seed", price = 100 },
		{ item = 17035, name = "Stranglethorn Seed", price = 200 },
		{ item = 17021, name = "Wild Berries", price = 150 },
		{ item = 4540, name = "Tough Hunk of Bread", price = 25 },
	}
	W.Fire("MERCHANT_SHOW")
	W.Advance(1)
	check(#W.bought == 0, "restock is off by default: nothing bought")
	ns.db.restock.enabled = true
	W.Fire("MERCHANT_SHOW")
	W.Advance(1)
	local bought = {}
	for _, b in ipairs(W.bought) do
		bought[b.item] = b.count
	end
	check(bought[17034] == 4 and bought[17035] == nil, "tops up the seed for your Rebirth rank to 5 (had 1, bought " .. tostring(bought[17034]) .. ")")
	check(bought[17021] == 10, "buys 10 Wild Berries for Gift of the Wild rank 1")
	check(bought[4540] == nil, "never buys anything else")
	W.bought = {}
	W.Fire("MERCHANT_SHOW")
	W.Advance(1)
	check(#W.bought == 0, "already stocked: buys nothing")
	W.state.items[17034], W.state.items[17021], W.money = 0, 0, 250
	W.bought = {}
	W.Fire("MERCHANT_SHOW")
	W.Advance(1)
	local spent = 0
	for _, b in ipairs(W.bought) do
		spent = spent + b.count
	end
	check(W.money >= 0 and spent <= 2, "only what you can afford (" .. tostring(W.money) .. " copper left)")

	-- Trainer: after an even level until you open a trainer.
	W.Fire("PLAYER_LEVEL_UP", 22)
	W.Advance(1)
	check(labels(ns.modules.reminders.active)["Trainer"], "levelling to 22 shows a trainer reminder")
	W.Fire("TRAINER_SHOW")
	W.Advance(1)
	check(not labels(ns.modules.reminders.active)["Trainer"], "opening the trainer clears it")
	W.Fire("PLAYER_LEVEL_UP", 23)
	W.Advance(1)
	check(not labels(ns.modules.reminders.active)["Trainer"], "odd levels don't")
	noErrors(W, "no errors")

	-- Class quest: level 20 without Cat Form.
	local W2, ns2 = fresh(function(W)
		W.state.level = 20
		for i = #W.state.spellbook, 1, -1 do
			if W.state.spellbook[i][2] == "Cat Form" then
				table.remove(W.state.spellbook, i)
			end
		end
	end)
	login(W2)
	W2.Advance(5)
	check(labels(ns2.modules.reminders.active)["Cat Form"], "level 20 without Cat Form: class quest reminder")
	check(not labels(ns2.modules.reminders.active)["Bear Form"], "has Bear Form: no reminder for it")
	local reminderButton
	for i, item in ipairs(ns2.modules.reminders.active) do
		if item.label == "Cat Form" then
			reminderButton = _G["ForeverDruidReminder" .. i]
		end
	end
	check(reminderButton and reminderButton:GetAttribute("type") == nil, "the quest reminder isn't a cast button")

	-- Probe: capability checks saved in combat.
	W2.state.inCombat = false
	W2.Fire("PLAYER_REGEN_DISABLED")
	W2.state.inCombat = true
	W2.Fire("UNIT_AURA", "player", { addedAuras = { { spellId = 16870 } } })
	local snap = ns2.TakeSnapshot("caps")
	local caps = snap.capabilities
	check(caps and (caps.auraAdded.readableID or 0) == 0,
		"probe never counts a buff gained in combat as readable")
	check(caps.threat == nil or caps.threatRaw == "<secret>", "probe records whether threat is secret")
	check(caps.attackSpeed == 2.5, "probe records attack speed")
	W2.state.inCombat = false
	W2.Fire("PLAYER_REGEN_ENABLED")
	noErrors(W2, "no errors")
end

---------------------------------------------------------------------------
do
	section("release build: packaged without the probe")
	package.loaded.wow_stub = nil
	ForeverDruidCharDB, ForeverDruidProbe, ForeverDruidDB = nil, nil, nil
	local W = require("wow_stub")
	local ns = W.LoadAddon("ForeverDruid", "ForeverDruid", true)
	login(W)
	W.Advance(5)
	check(ns.TakeSnapshot == nil and ns.capabilities == nil, "the probe isn't loaded")
	W.state.form = 1
	W.Fire("UPDATE_SHAPESHIFT_FORM")
	W.Fire("PLAYER_REGEN_DISABLED")
	W.state.inCombat = true
	W.Advance(3)
	W.state.inCombat = false
	W.Fire("PLAYER_REGEN_ENABLED")
	W.Advance(3)
	check(ForeverDruidProbe == nil or ForeverDruidProbe.snapshots == nil, "no snapshots are recorded")
	W.Slash("probe")
	check(W.printed[#W.printed]:find("isn't part of this build", 1, true), "/fd probe says it's a development tool")
	W.Slash("status")
	W.Slash("help")
	local help = table.concat(W.printed, "\n")
	check(not help:find("/fd probe", 1, true), "help doesn't list it")
	check(W.ShowOptionsPanel(), "the settings build without the Diagnostics section")
	noErrors(W, "no errors")
end
---------------------------------------------------------------------------
do
	section("hostile client: every unit, aura, spell and item answer is a secret value")
	local W, ns = fresh()
	W.state.party = { party1 = { name = "Tankard", class = "WARRIOR", role = "TANK" },
		party2 = { name = "Healbot", class = "PRIEST", role = "HEALER", dead = true } }
	login(W)
	W.Advance(5)
	-- After login (the class check and the spellbook need real answers once), everything the
	-- client could hide comes back secret. The stub's secret raises on arithmetic, comparison,
	-- concatenation, indexing and calls, as the client's does.
	local wrapped = 0
	local function Hide(tbl, name)
		local real = tbl[name]
		if type(real) == "function" then
			tbl[name] = function()
				return W.Secret(), W.Secret(), W.Secret(), W.Secret()
			end
			wrapped = wrapped + 1
		end
	end
	local keep = { UnitClass = true }
	local names = {}
	for name, value in pairs(_G) do
		if type(name) == "string" and type(value) == "function" and not keep[name]
			and (name:match("^Unit%u") or name:match("^GetInventory") or name == "GetComboPoints"
				or name == "IsSpellInRange" or name == "GetSpellPowerCost" or name == "GetThreatStatusColor") then
			names[#names + 1] = name
		end
	end
	for _, name in ipairs(names) do
		Hide(_G, name)
	end
	for _, api in ipairs({ C_UnitAuras, C_Spell, C_Item, C_Container, C_NamePlate }) do
		local fields = {}
		for name in pairs(api) do
			fields[#fields + 1] = name
		end
		for _, name in ipairs(fields) do
			Hide(api, name)
		end
	end
	check(wrapped > 40, "hidden: " .. wrapped .. " client functions")

	local function Fight()
		W.Fire("PLAYER_TARGET_CHANGED")
		W.Fire("UNIT_AURA", "player", { addedAuras = { { spellId = W.Secret(), name = W.Secret() } } })
		W.Fire("UNIT_AURA", "target", W.Secret())
		W.Fire("UNIT_AURA", "party1", { isFullUpdate = true })
		W.Fire("UNIT_POWER_FREQUENT", "player", "ENERGY")
		W.Fire("UNIT_POWER_FREQUENT", "player", "MANA")
		W.Fire("UNIT_MAXPOWER", "player", "MANA")
		W.Fire("UNIT_HEALTH", "party1")
		W.Fire("UNIT_THREAT_SITUATION_UPDATE", "player")
		W.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-1", 774)
		W.Fire("SPELL_UPDATE_COOLDOWN")
		W.Fire("SPELL_UPDATE_USABLE")
		W.Fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
		W.Fire("GROUP_ROSTER_UPDATE")
		W.Fire("BAG_UPDATE_DELAYED")
		W.Advance(3)
		W.Fire("NAME_PLATE_UNIT_REMOVED", "nameplate1")
	end
	for form = 0, 3 do
		W.state.form = form
		W.Fire("UPDATE_SHAPESHIFT_FORM")
		W.Advance(1)
		Fight()
		W.Fire("PLAYER_REGEN_DISABLED")
		W.state.inCombat = true
		Fight()
		W.state.inCombat = false
		W.Fire("PLAYER_REGEN_ENABLED")
		W.Advance(2)
	end
	W.Slash("unlock")
	W.Advance(1)
	W.Slash("lock")
	W.Slash("status")
	W.Slash("pulls")
	ForeverDruid_OpenQuickMenu()
	W.ShowOptionsPanel()
	W.ShowItemTooltip("item:new")
	local shown = {}
	for i = 1, math.min(#W.errors, 12) do
		shown[#shown + 1] = tostring(W.errors[i])
	end
	check(#W.errors == 0, "no Lua errors out of combat or in it, in any form (" .. #W.errors .. "): " .. table.concat(shown, " || "))
	check(#W.blocked == 0, "no blocked actions")
end

do
	section("realm name blanked by the client: the character keeps its saved key")
	local saved = function()
		ForeverDruidDB = { profiles = { Default = {}, Tank = { modules = { manabar = { width = 222 } } } },
			chars = { ["Testdruid - Testrealm"] = "Tank", ["Otherdruid - Testrealm"] = "Default" } }
	end
	local W, ns = fresh(function(W)
		saved()
		W.state.realm = ""
	end)
	login(W)
	check(ns.charKey == "Testdruid - Testrealm" and ns.profileName == "Tank" and ns.db.modules.manabar.width == 222,
		"blank realm: the one saved key for this name is reused, with its profile (got " .. tostring(ns.charKey) .. ")")
	noErrors(W, "no errors")

	W, ns = fresh(function(W)
		saved()
		ForeverDruidDB.chars["Testdruid - Elsewhere"] = "Default"
		W.state.realm = ""
	end)
	login(W)
	check(ns.charKey == "Testdruid - " and ns.profileName == "Default",
		"blank realm, same name saved on two realms: neither is guessed (got " .. tostring(ns.charKey) .. ")")

	W, ns = fresh(function(W)
		saved()
		ForeverDruidDB.chars["Testdruid - "] = "Default"
		W.state.realm = ""
	end)
	login(W)
	check(ns.charKey == "Testdruid - " and ns.profileName == "Default", "a key already saved with a blank realm stays in use")

	W, ns = fresh(function(W)
		W.state.realm = ""
	end)
	login(W)
	check(ns.charKey == "Testdruid - " and ns.profileName == "Default", "blank realm on a first login: a new key")
	noErrors(W, "no errors")
end
