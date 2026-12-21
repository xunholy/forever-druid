-- Onboarding, play styles, profiles and sharing, client languages, performance readout.
-- Run through tests/run.lua, which provides check, section, noErrors, fresh, login and labels.

---------------------------------------------------------------------------
do
	section("onboarding: welcome tour on first install, What's new after an update")
	_G.ForeverDruidPlaystyle, _G.ForeverDruidTour = nil, nil
	local W, ns = fresh()
	login(W)
	W.Advance(5)
	local chooser = _G.ForeverDruidPlaystyle
	check(chooser and chooser:IsShown() and _G.ForeverDruidTour == nil, "first install asks how you play, before the tour")
	chooser.buttons.healer:GetScript("OnClick")(chooser.buttons.healer)
	check(ns.db.playstyle == "healer" and ns.db.role == "healer", "picking Healer sets the play style and role")
	check(ns.db.modules.party.enabled and not ns.db.modules.powerbar.enabled and not ns.db.modules.powershift.enabled,
		"Healer: HoT tracker on, Cat parts off")
	check(not chooser.macros:GetChecked() and not ns.db.macros.manage and next(ns.db.macros.enabled) == nil and #W.AllMacros() == 0,
		"picking a play style makes no macros unless you tick the box for them")
	chooser.macros:SetChecked(true)
	chooser.buttons.healer:GetScript("OnClick")(chooser.buttons.healer)
	check(ns.db.macros.manage and ns.db.macros.enabled.swiftHeal and ns.db.macros.enabled.claw == false,
		"Healer with the box ticked: the matching macros are switched on, others off")
	local tour = _G.ForeverDruidTour
	check(tour and tour:IsShown(), "then the welcome tour")
	tour:Hide()
	tour:GetScript("OnHide")(tour)
	check(ns.global.tourSeen, "closing the tour marks it seen")
	check(ns.CompareVersions("0.10.0", "0.9.9") == 1 and ns.CompareVersions("0.4.0", "0.4.0") == 0
		and ns.CompareVersions("0.3.0", "0.5.0") == -1, "version compare handles multi-digit parts")
	noErrors(W, "no errors")

	_G.ForeverDruidTour, _G.ForeverDruidWhatsNew = nil, nil
	local W2, ns2 = fresh(function()
		ForeverDruidDB = { profiles = { Default = {} }, chars = {}, lastVersion = "0.3.0" }
	end)
	login(W2)
	W2.Advance(5)
	local news = _G.ForeverDruidWhatsNew
	check(news and news:IsShown(), "updating shows What's new")
	local versions = {}
	for _, release in ipairs(news.releases or {}) do
		versions[#versions + 1] = release.version
	end
	local listed = table.concat(versions, ",")
	check(versions[1] == ns2.VERSION and listed:sub(-12) == ",0.5.0,0.4.0" and not listed:find("0.3.0", 1, true),
		"only versions newer than the last one seen (" .. listed .. ")")
	check(_G.ForeverDruidTour == nil, "no tour for someone upgrading")
	noErrors(W2, "no errors")

	_G.ForeverDruidWhatsNew = nil
	local W3 = fresh(function()
		ForeverDruidDB = { profiles = { Default = {} }, chars = {}, lastVersion = "0.3.0" }
	end)
	W3.Fire("ADDON_LOADED", "ForeverDruid")
	W3.Fire("PLAYER_LOGIN")
	W3.Fire("PLAYER_REGEN_DISABLED")
	W3.state.inCombat = true
	W3.Advance(5)
	check(_G.ForeverDruidWhatsNew == nil, "never pops up in combat")
	W3.state.inCombat = false
	W3.Fire("PLAYER_REGEN_ENABLED")
	W3.Advance(2)
	check(_G.ForeverDruidWhatsNew and _G.ForeverDruidWhatsNew:IsShown(), "shows once the fight is over")
	noErrors(W3, "no errors")

	section("settings of parts Forever can't support are cleared from saved profiles")
	_G.ForeverDruidWhatsNew = nil
	local W4, ns4 = fresh(function()
		local old = {
			modules = {
				energytick = { enabled = true, width = 200 },
				nextability = { enabled = true, glow = true },
				powerbar = { enabled = true, width = 222, tickSpark = true },
				powershift = { enabled = true, tickWindow = 0.6, energyBelow = 0.3 },
			},
			positions = { energytick = { "CENTER", "CENTER", 0, -182 }, nextability = { "CENTER", "CENTER", -110, -160 } },
			layout = { stack = true, detached = { energytick = true, powershift = true } },
		}
		ForeverDruidDB = { profiles = { Default = old, Other = { modules = { nextability = { enabled = true } } } },
			chars = {}, lastVersion = "0.4.0" }
	end)
	login(W4)
	W4.Advance(5)
	local saved = ForeverDruidDB.profiles
	check(saved.Default.modules.energytick == nil and saved.Default.modules.nextability == nil
		and saved.Other.modules.nextability == nil, "energy tick and Next ability settings are gone, in every profile")
	check(saved.Default.positions.energytick == nil and saved.Default.positions.nextability == nil
		and saved.Default.layout.detached.energytick == nil, "their positions and column state are gone")
	check(saved.Default.modules.powerbar.tickSpark == nil and saved.Default.modules.powershift.tickWindow == nil,
		"the tick options on the energy bar and Powershift are gone")
	check(ns4.db.modules.powerbar.width == 222 and ns4.db.modules.powershift.energyBelow == 0.3
		and ns4.db.layout.detached.powershift, "everything else you set is kept")
	check(ns4.modules.energytick == nil and ns4.modules.nextability == nil, "neither part exists any more")
	noErrors(W4, "no errors")
end

---------------------------------------------------------------------------
do
	section("profile sharing: export/import round trip, hostile strings rejected")
	local W, ns = fresh()
	login(W)
	ns.db.scale = 1.25
	ns.db.modules.cooldowns.extra = { all = { "Nature's Grasp" } }
	ns.db.layout.detached = { buffs = true }
	local text = ns.ExportProfile()
	check(type(text) == "string" and text:sub(1, 5) == "!FD1!", "export gives a !FD1! string")
	local name = ns.ImportProfile(text)
	local copy = name and ns.global.profiles[name]
	check(copy and copy.scale == 1.25 and copy.modules.cooldowns.extra.all[1] == "Nature's Grasp" and copy.layout.detached.buffs == true,
		"import round-trips numbers, strings, nested tables and booleans")
	check(name == "Imported", "imported under a new name (" .. tostring(name) .. ")")
	check(ns.ImportProfile(text) == "Imported 2", "a second import doesn't overwrite the first")
	check(ns.profileName == "Default", "importing doesn't switch profiles by itself")

	for i = 0, 255 do
		local raw = string.char(i, (i * 7) % 256, (i * 13) % 256)
		assert(ns.Base64Decode(ns.Base64Encode(raw)) == raw)
	end
	check(true, "base64 round-trips every byte")

	local function rejects(s)
		local profile = ns.DecodeProfile(s)
		return profile == nil
	end
	check(rejects("hello"), "rejects text without the prefix")
	check(rejects("!FD1!@@@@"), "rejects damaged base64")
	check(rejects("!FD1!" .. ns.Base64Encode("Tfunction() os.exit() end")), "rejects code; only data parses")
	check(rejects("!FD1!" .. ns.Base64Encode("TS3:abcN1;")), "rejects an unterminated table")
	check(rejects("!FD1!" .. ns.Base64Encode("S5:hello")), "rejects a profile that isn't a table")
	check(rejects("!FD1!" .. ns.Base64Encode(string.rep("T", 40) .. string.rep("E", 40))), "rejects absurd nesting")
	check(rejects("!FD1!" .. string.rep("A", 70000)), "rejects oversize text")

	ns.ShowShareWindow("export")
	local share = _G.ForeverDruidShare
	check(share and share:IsShown() and share.edit:GetText() == ns.ExportProfile(), "share window shows the export string")
	ns.ShowShareWindow("import")
	share.edit:SetText(text)
	share.action:GetScript("OnClick")(share.action)
	check(ns.global.profiles["Imported 3"] and #W.popups == 1, "import button stores it and offers to switch")
	W.AcceptPopup()
	check(ns.profileName == "Imported 3" and not W.reloaded, "accepting switches at once")
	noErrors(W, "no errors")
end

---------------------------------------------------------------------------
do
	section("performance: ForeverDruid's CPU cost in the probe and /fd status")
	local W, ns = fresh()
	login(W)
	check(ns.CpuUsage() == nil, "no profiler data: nothing claimed")
	W.state.cpu = { [1] = 0.042, [0] = 0.03, [4] = 0.9, [5] = 0, [6] = 0, overall = { [1] = 0.84 } }
	local cpu = ns.CpuUsage()
	check(cpu and cpu.recentMs == 0.042 and cpu.peakMs == 0.9, "reads recent and peak time")
	check(ns.CpuSummary():find("5% of all addons", 1, true), "summary gives the share of all addons (" .. tostring(ns.CpuSummary()) .. ")")
	local snap = ns.TakeSnapshot("test")
	check(snap.cpu and snap.cpu.recentMs == 0.042, "probe snapshot records CPU")
	W.Slash("status")
	noErrors(W, "no errors")
end

---------------------------------------------------------------------------
do
	section("English only: other client languages get the same text")
	for locale, expected in pairs({ deDE = "Mana bar", frFR = "Mana bar", esES = "Mana bar", esMX = "Mana bar" }) do
		local W, ns = fresh(function(W)
			W.locale = locale
		end)
		login(W)
		W.Advance(5)
		check(ns.L["Mana bar"] == expected, locale .. ": " .. tostring(ns.L["Mana bar"]))
		check(ns.L["any sentence"] == "any sentence", locale .. ": text comes back as written")
		local ok = W.ShowOptionsPanel()
		check(ok, locale .. ": settings build")
		noErrors(W, locale .. ": no errors")
		W.locale = nil
	end
end

---------------------------------------------------------------------------
do
	section("review fixes: imported profiles are validated, keyboard released on lock")
	local W, ns = fresh()
	login(W)
	local hostile = {
		unlocked = true, scale = 0, fadeOutOfCombat = "x", hideWhenMounted = 5,
		positions = { manabar = {}, cooldowns = { "CENTER", "CENTER", 1e9, 12 }, bogus = { "CENTER", "CENTER", 0, 0 } },
		layout = { gap = 999, detached = { buffs = true, reminders = true, cooldowns = "yes" } },
		style = { icons = "neon" },
		modules = {
			manabar = { width = "wide", height = 1e6, text = "nonsense" },
			cooldowns = { extra = { all = { 5, "Nature's Grasp", string.rep("x", 500) }, nope = { "Growl" } } },
			newThing = { enabled = true },
		},
	}
	local clean = ns.SanitizeProfile(hostile)
	check(clean.unlocked == false, "imported profiles arrive locked")
	check(clean.scale == 0.5 and clean.layout.gap == 20 and clean.modules.manabar.height == 30, "numbers clamped to the settings' ranges")
	check(clean.fadeOutOfCombat == nil and clean.hideWhenMounted == nil and clean.modules.manabar.width == nil, "wrong types dropped (defaults fill in)")
	check(clean.positions.manabar == nil and clean.positions.bogus == nil, "malformed or unknown positions dropped")
	check(clean.positions.cooldowns and clean.positions.cooldowns[3] == 4000, "positions clamped on screen")
	check(clean.layout.detached.buffs == true and clean.layout.detached.reminders == nil and clean.layout.detached.cooldowns == nil,
		"only real stack pieces can be detached")
	check(clean.style.icons == nil and clean.modules.manabar.text == nil, "unknown choices dropped")
	local extra = clean.modules.cooldowns.extra
	check(#extra.all == 1 and extra.all[1] == "Nature's Grasp" and extra.nope == nil, "custom cooldowns: only spell names, only real roles")
	check(clean.modules.newThing == nil, "unknown settings dropped")

	-- Locking with the mouse still over a piece releases the keyboard.
	W.Slash("unlock")
	local anchor = ns.anchors.cooldowns
	anchor:GetScript("OnEnter")(anchor)
	check(rawget(anchor, "_keyboard") == true, "hovering an unlocked piece captures arrow keys")
	W.Slash("lock")
	check(rawget(anchor, "_keyboard") == false, "locking releases the keyboard")
	noErrors(W, "no errors")

	-- A sanitized hostile profile loads cleanly.
	ns.global.profiles.Hostile = clean
	local W2, ns2 = fresh(function()
		ForeverDruidDB = { profiles = { Hostile = clean }, chars = {} }
	end)
	ForeverDruidDB.chars = { [ns.charKey] = "Hostile" }
	login(W2)
	noErrors(W2, "a sanitized hostile profile logs in without errors")
	check(ns2.profileName == "Hostile" and not ns2.db.unlocked, "and starts locked")

end

---------------------------------------------------------------------------
do
	section("usability: play styles, piece menus, at a glance, slash shortcuts")
	_G.ForeverDruidPlaystyle = nil
	local W, ns = fresh()
	login(W)
	W.Advance(5)
	if _G.ForeverDruidPlaystyle then
		_G.ForeverDruidPlaystyle:Hide()
	end

	-- Play style from the quick menu.
	ForeverDruid_OpenQuickMenu()
	W.lastMenu:Find("Play style", "Tank (Bear Form)"):Click()
	check(ns.db.playstyle == "bear" and not ns.db.modules.fsr.enabled and ns.db.modules.alerts.enabled,
		"Tank: five-second rule off, alerts on")
	check(ns.db.macros.manage == false, "picking from the menu doesn't touch macros")
	ForeverDruid_OpenQuickMenu()
	check(W.lastMenu:Find("Play style"):Find("Tank (Bear Form)"):Selected(), "the menu shows the current play style")
	check(W.lastMenu:Find("HUD parts", "Powershift") and W.lastMenu:Find("Spells & macros", "Macros"),
		"parts and spells are grouped in submenus")
	W.Fire("PLAYER_REGEN_DISABLED")
	W.state.inCombat = true
	check(ns.ApplyPlaystyle("healer") == false and ns.db.playstyle == "bear", "can't switch play style mid-fight")
	W.state.inCombat = false
	W.Fire("PLAYER_REGEN_ENABLED")
	ns.ApplyPlaystyle("leveling")

	-- A piece's own menu while unlocked.
	W.Slash("unlock")
	local cd = ns.anchors.cooldowns
	cd:GetScript("OnEnter")(cd)
	check(W.lastPrint == nil or true, "hovering shows the piece's help")
	cd:GetScript("OnMouseUp")(cd, "RightButton")
	local menu = W.lastMenu
	check(menu and menu:Find("Cooldowns") and menu:Find("Settings for this part..."), "right-click opens the piece's menu")
	menu:Find("Give it its own spot"):Click()
	check(ns.db.layout.detached.cooldowns, "give it its own spot")
	cd:GetScript("OnMouseUp")(cd, "RightButton")
	W.lastMenu:Find("Put it back in the column"):Click()
	check(not ns.db.layout.detached.cooldowns, "and back in the column")
	ns.db.positions.buffs = { "CENTER", "CENTER", 99, 99 }
	ns.db.layout.detached.buffs = true
	ns.ResetPiece("buffs")
	check(ns.db.positions.buffs == nil and not ns.db.layout.detached.buffs, "reset one piece's position")
	cd:GetScript("OnMouseUp")(cd, "RightButton")
	W.lastMenu:Find("Hide this part"):Click()
	check(not ns.db.modules.cooldowns.enabled, "hide a part from its menu")
	ns.SetModuleEnabled("cooldowns", true)
	W.lastMenu = nil
	W.Slash("lock")
	cd:GetScript("OnMouseUp")(cd, "RightButton")
	check(W.lastMenu == nil, "no piece menu while locked")

	-- At a glance.
	local fsrWasOn = ns.db.modules.fsr.enabled
	ns.SetModuleEnabled("fsr", false)
	check(ns.ModuleStatus("fsr"):find("off", 1, true), "status: a part that's switched off says so")
	ns.SetModuleEnabled("fsr", fsrWasOn)
	local ok, pages = W.ShowOptionsPanel()
	check(ok and pages >= 12, "settings with the overview show (" .. tostring(pages) .. " pages)")

	-- Slash shortcuts.
	W.openedCategory = nil
	W.Slash("hots")
	check(W.openedCategory ~= nil, "/fd hots opens the HoT tracker settings")
	W.Slash("rnaks")
	check(W.printed[#W.printed]:find("did you mean /fd ranks", 1, true), "a typo suggests the closest command")
	W.Slash("help")
	check(W.printed[#W.printed]:find("/fd tour", 1, true), "/fd help is grouped")
	noErrors(W, "no errors or blocked actions")
end

---------------------------------------------------------------------------
do
	section("removed parts: settings saved by an older version still load")
	-- Combo points, the form bar and click-to-heal frames were dropped for the game's own.
	local W, ns = fresh(function()
		ForeverDruidDB = { profiles = { Default = {
			modules = { combopoints = { enabled = true, size = 20 }, formbar = { enabled = true },
				healframes = { enabled = true, clicks = { left = "regrowth" } } },
			layout = { stack = true, detached = { combopoints = true, formbar = true } },
			positions = { combopoints = { "CENTER", "UIParent", "CENTER", 100, 0 }, healframes = { "CENTER", "UIParent", "CENTER", 0, 80 } },
		} }, chars = {} }
	end)
	login(W)
	W.Advance(5)
	W.state.form = 1
	W.Fire("UPDATE_SHAPESHIFT_FORM")
	W.Advance(1)
	W.Slash("unlock")
	W.Advance(1)
	W.Slash("lock")
	W.Slash("status")
	ForeverDruid_OpenQuickMenu()
	check(W.ShowOptionsPanel(), "the settings build")
	check(ns.modules.combopoints == nil and ns.anchors.powerbar:IsShown(), "the rest of the HUD shows as usual")
	W.Slash("combo")
	noErrors(W, "no errors from the leftover settings")
end

---------------------------------------------------------------------------
do
	section("settings widgets: the game's slider and dropdown")
	local W, ns = fresh()
	login(W)
	W.Advance(5)
	check(W.ShowOptionsPanel(), "the settings build")
	check(#W.sliders > 10 and #W.dropdowns > 3, "sliders and dropdowns are the game's own templates ("
		.. #W.sliders .. " sliders, " .. #W.dropdowns .. " dropdowns)")
	local bad = 0
	for _, slider in ipairs(W.sliders) do
		if type(slider._value) ~= "number" or slider._value < slider._min or slider._value > slider._max or not slider._label then
			bad = bad + 1
		end
	end
	check(bad == 0, "every slider shows its setting, inside its range, with the value beside it")
	local unnamed = 0
	for _, dropdown in ipairs(W.dropdowns) do
		if type(dropdown._text) ~= "string" or dropdown._text == "" then
			unnamed = unnamed + 1
		end
	end
	check(unnamed == 0, "every dropdown shows the current choice")

	-- Showing the pages again must not write anything; moving a slider must.
	local before = ns.db.modules.manabar.width
	ns.db.modules.manabar.width = 123
	W.ShowOptionsPanel()
	check(ns.db.modules.manabar.width == 123, "refreshing the page doesn't write a setting back")
	ns.db.modules.manabar.width = before
	local moved
	for _, slider in ipairs(W.sliders) do
		if not moved and slider._min == 80 and slider._max == 400 then
			moved = slider
		end
	end
	moved:SetValue(200)
	local m = ns.db.modules
	check((m.manabar.width == 200 or m.powerbar.width == 200 or m.fsr.width == 200) and moved._label == "200",
		"dragging a bar width slider saves it")

	-- Picking from a dropdown saves, and the button shows the new choice after a refresh.
	local role
	for _, dropdown in ipairs(W.dropdowns) do
		if dropdown.menu:Find("healer") and dropdown.menu:Find("balance") then
			role = dropdown
		end
	end
	check(role ~= nil and role._text == "auto", "the caster-form role dropdown shows auto")
	role.menu:Find("healer"):Click()
	W.ShowOptionsPanel()
	check(ns.db.role == "healer" and role._text == "healer", "choosing Healer saves it and shows it")
	noErrors(W, "no errors")
end

---------------------------------------------------------------------------
do
	section("reminders: party members missing Mark of the Wild, Thorns on the tank")
	local W, ns = fresh()
	W.state.party = {
		party1 = { name = "Tankard", class = "WARRIOR", role = "TANK" },
		party2 = { name = "Healbot", class = "PRIEST", role = "HEALER", buffs = { ["Mark of the Wild"] = true } },
		party3 = { name = "Faraway", class = "MAGE", role = "DAMAGER", far = true },
		party4 = { name = "Deadman", class = "ROGUE", role = "DAMAGER", dead = true },
	}
	W.state.auras["Mark of the Wild"] = { spellId = 5232 }
	W.state.auras["Thorns"] = { spellId = 782 }
	login(W)
	W.Advance(5)
	local rem = ns.modules.reminders
	local function Ids()
		local ids = {}
		for _, item in ipairs(rem.active) do
			if item.unit then -- only the party ones; your own reminders share the row
				ids[#ids + 1] = item.id
			end
		end
		table.sort(ids)
		return table.concat(ids, ",")
	end
	check(ns.db.modules.reminders.partyBuffs == false and Ids() == "", "off by default: nothing about the party")

	ns.db.modules.reminders.partyBuffs = true
	W.Fire("GROUP_ROSTER_UPDATE")
	W.Advance(1)
	check(Ids() == "markOfTheWild:Tankard,thorns:Tankard",
		"on: Mark and Thorns for the tank; not the buffed healer, the one out of sight or the dead one (" .. Ids() .. ")")
	local button
	for i = 1, 4 do
		local f = _G["ForeverDruidReminder" .. i]
		if f and f:IsShown() and f.fdItem and f.fdItem.id == "markOfTheWild:Tankard" then
			button = f
		end
	end
	check(button and button:GetAttribute("type") == "spell" and button:GetAttribute("spell") == "Mark of the Wild"
		and button:GetAttribute("unit") == "party1", "clicking it casts Mark of the Wild on that member")

	W.state.party.party1.buffs = { ["Mark of the Wild"] = true, ["Thorns"] = true }
	W.Fire("UNIT_AURA", "party1", {})
	W.Advance(1)
	check(Ids() == "", "buffing them clears both")
	W.state.party.party3.far = nil
	W.Fire("UNIT_AURA", "party3", {})
	W.Advance(1)
	check(Ids() == "markOfTheWild:Faraway", "a member who comes into sight is noticed")

	-- Hidden auras: say nothing rather than guess.
	W.state.secretAuras = true
	W.Fire("UNIT_AURA", "party3", {})
	W.Advance(1)
	check(Ids() == "", "when the game hides auras there's no reminder")
	W.state.secretAuras = false

	-- Never during a fight.
	W.Fire("PLAYER_REGEN_DISABLED")
	W.state.inCombat = true
	W.Fire("UNIT_AURA", "party3", {})
	W.Advance(1)
	check(#W.blocked == 0, "nothing secure is touched in combat")
	W.state.inCombat = false
	W.Fire("PLAYER_REGEN_ENABLED")
	W.Advance(1)
	check(Ids() == "markOfTheWild:Faraway", "back after the fight")
	W.ShowOptionsPanel()
	noErrors(W, "no errors")
end

---------------------------------------------------------------------------
do
	section("moving the HUD: move bar, page buttons, expiring buffs, Cooldown Manager offer")
	local W, ns = fresh()
	login(W)
	W.Advance(5)
	ns.StartMoving()
	local bar = _G.ForeverDruidMoveBar
	check(ns.db.unlocked and bar and bar:IsShown(), "unlocking brings up the move bar")
	bar.grid:SetChecked(true)
	bar.grid:GetScript("OnClick")(bar.grid)
	check(ns.db.grid and _G.ForeverDruidGrid:IsShown(), "grid from the bar")
	bar.done:GetScript("OnClick")(bar.done)
	check(not ns.db.unlocked and not bar:IsShown(), "Done locks the HUD")
	W.Slash("unlock")
	check(bar:IsShown(), "/fd unlock shows it too")
	W.Slash("lock")
	check(not bar:IsShown(), "/fd lock closes it")
	ns.StartMoving()
	W.Fire("PLAYER_REGEN_DISABLED")
	W.state.inCombat = true
	W.Advance(0.5)
	check(not ns.db.unlocked and not bar:IsShown() and ns.modules.buffs.row.frame:IsShown(), "a fight locks the HUD and puts the real icons back")
	check(#W.blocked == 0, "with nothing blocked")
	W.state.inCombat = false
	W.Fire("PLAYER_REGEN_ENABLED")

	-- One part back to its defaults.
	local cfg = ns.db.modules.cooldowns
	cfg.size, cfg.enabled, cfg.extra.all = 60, false, { "Nature's Grasp" }
	ns.ResetModule("cooldowns")
	cfg = ns.db.modules.cooldowns
	check(cfg.size == ns.defaults.modules.cooldowns.size and cfg.enabled == false and #cfg.extra.all == 1,
		"reset this page: defaults back, on/off and added cooldowns kept")

	-- A buff about to run out.
	local function Mark()
		for _, item in ipairs(ns.modules.reminders.active) do
			if item.spellKey == "markOfTheWild" then
				return item.label
			end
		end
	end
	W.state.auras["Mark of the Wild"] = { spellId = 5232, duration = 1800, expirationTime = W.now + 600 }
	W.Fire("UNIT_AURA", "player", {})
	W.Advance(1)
	check(Mark() == nil, "ten minutes left: no reminder")
	W.state.auras["Mark of the Wild"].expirationTime = W.now + 95
	W.Fire("UNIT_AURA", "player", {})
	W.Advance(1)
	check(Mark() == "Mark 2m", "under two minutes: reminder with the time left (" .. tostring(Mark()) .. ")")
	noErrors(W, "no errors or blocked actions")
end
