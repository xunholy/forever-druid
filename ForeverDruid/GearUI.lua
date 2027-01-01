-- The dashboard reads character data outside combat. Lists use pages so longer sets, item
-- names and explanations do not push the controls beyond the edge of the window.
local _, ns = ...
if not ns.supported then return end
local G, L = ns.gear, ns.L
local panel, results, paste, page
local min, max = math.min, math.max

local function Button(frame, label, x, y, width, click)
	local b = ns.WindowButton(frame, L[label], width, click)
	b:SetPoint("BOTTOMLEFT", x, y)
	return b
end

local function Render()
	local lines = {}
	local total = max(1, math.ceil(#results.rows / 7))
	page = min(total, max(1, page))
	lines[1] = ("|cffffb454%s|r     %d / %d"):format(results.title, page, total)
	for i = (page - 1) * 7 + 1, min(#results.rows, page * 7) do
		lines[#lines + 1] = results.rows[i]
	end
	results.body:SetText(table.concat(lines, "\n\n"))
end

function G.Results(title, rows, search)
	if G.Restricted() then return end
	if not results then
		results = ns.Window("ForeverDruidGearResults", L["Forever Druid - Comparisons"], 650, 475)
		Button(results, "Previous", 16, 15, 105, function() page = page - 1 Render() end)
		Button(results, "Next", 127, 15, 105, function() page = page + 1 Render() end)
		Button(results, "Dashboard", 510, 15, 120, function() results:Hide() G.Command("") end)
	end
	results.title, results.rows, page = title, {}, 1
	results.search = search
	for _, text in ipairs(rows) do
		for line in text:gmatch("[^\n]+") do results.rows[#results.rows + 1] = line end
	end
	if #results.rows == 0 then results.rows[1] = L["No results yet."] end
	Render()
	results:Show()
	results:Raise()
end

local function Import(profile, mode)
	if not paste then
		paste = ns.Window("ForeverDruidGearImport", L["Forever Druid - Calibration"], 520, 295)
		local scroll = CreateFrame("ScrollFrame", "ForeverDruidGearImportScroll", paste, "InputScrollFrameTemplate")
		scroll:SetPoint("TOPLEFT", 18, -105)
		scroll:SetPoint("BOTTOMRIGHT", -18, 54)
		paste.edit = rawget(scroll, "EditBox")
		paste.edit:SetWidth(450)
		paste.edit:SetAutoFocus(false)
		paste.edit:SetFontObject("ChatFontNormal")
		Button(paste, "Apply", 375, 15, 125, function()
			local s = G.Snapshot()
			if not s or paste.source ~= G.Fingerprint(s, paste.profile) then
				ns.Print(L["Character changed. Open the import box again."])
				return
			end
			local text = ns.SafeReadable(paste.edit.GetText, paste.edit)
			if type(text) ~= "string" or not paste.apply(s, paste.profile, text) then
				ns.Print(L["Invalid input. Check the export type and numeric fields."])
				return
			end
			paste:Hide()
			ns.Print(L["Calibration saved"], G.names[paste.profile])
			G.Invalidate()
		end)
	end
	local s = G.Snapshot()
	if not s then return end
	paste.profile, paste.source = profile, G.Fingerprint(s, profile)
	paste.apply = mode == "import" and G.Pawn or G.Measure
	paste.body:SetText(G.names[profile] .. "\n" .. (mode == "import"
		and L["Paste a Druid scale from WoWSims > Export > Pawn EP. Use the same talents, gear, form and encounter."]
		or L["Paste a local log summary or measurements such as dtps=540 tps=820. Use a fight with matching gear and buffs."]))
	paste:Show()
	paste:Raise()
	paste.edit:SetText("")
	paste.edit:SetFocus()
end

local function Model(s, profile)
	local e = G.Encounter(profile)
	local d = G.Project(s, G.Empty(), G.Empty(), G.OffsetFor(profile))
	local m = G.Metrics(s, d, profile)
	local rows = {
		(L["%s / %s / %d targets / %.0fs / enemy armor %.0f"]):format(e.name, e.mob, e.targets, e.duration, e.armor),
		(L["Swing %.0f average / %.0f peak every %.1fs / %s %.0f per second / bleed %.0f%%"]):format(
			e.hit, e.peak, e.swing, e.school, e.magic, e.bleed),
	}
	if m.dtps then
		rows[#rows + 1] = (L["Physical %.1f + magic %.1f = %.1f DTPS / unhealed %.2fs"]):format(m.physical, m.magic, m.dtps, m.ttd)
		rows[#rows + 1] = (L["Magic EH %.0f / mixed EH %.0f / two-hit burst margin %+.0f HP"]):format(m.magicEH, m.blended, m.margin)
		rows[#rows + 1] = (L["Incoming crit %.2f%% / crush table %.2f%% / avoidance %.2f%%"]):format(m.risk, m.crush, m.avoid)
	else
		rows[#rows + 1] = s.form == "bear" and L["Bear or resistance stats unavailable."] or L["Shift to Bear for survival estimates."]
	end
	if s.level == 60 and m.tps and s.form == "bear" and s.weapon and s.weapon > 0 then
		rows[#rows + 1] = (L["Sustained %.0f TPS across targets / %.2f rage per sec / %.0f%% Maul swings"]):format(m.tps, m.rage, m.maulShare)
		rows[#rows + 1] = (L["TPS / white %.1f / Maul %.1f / Swipe %.1f / Bite %.1f / Lacerate %.1f / rage %.1f"]):format(
			m.whiteTPS, m.maulTPS, m.swipeTPS, m.biteTPS, m.lacerateTPS, m.rageTPS)
		rows[#rows + 1] = (L["Threat per use / white %.0f / Maul %.0f / Swipe %.0f per target"]):format(m.white, m.maul, m.swipe)
		rows[#rows + 1] = (L["Primal Bite %.0f / Lacerate hit at 5 stacks %.0f / land %.1f%%"]):format(m.bite, m.lacerate, m.land)
	elseif s.level == 60 and m.catDps and s.form == "cat" and s.weapon and s.weapon > 0 then
		rows[#rows + 1] = (L["Cat white + Shred %.1f DPS / %.2f combo points per second"]):format(m.catDps, m.combo)
	else
		rows[#rows + 1] = L["Ability totals require a level 60 feral form and readable weapon DPS."]
	end
	local db = G.Character()
	local sample = db.measured and db.measured[profile]
	if sample then
		if sample.source == G.Fingerprint(s, profile) then
			rows[#rows + 1] = L["Imported observations"] .. " / " .. G.Summary(sample.values)
			for _, key in ipairs({ "dtps", "tps", "rage", "dps" }) do
				local estimate = m[key == "dps" and "catDps" or key]
				local actual = sample.values[key]
				if actual and estimate and estimate > 0 and (key == "dps" and s.form == "cat" or key ~= "dps" and s.form == "bear") then
					rows[#rows + 1] = (L["%s / model %.2f / measured %.2f / difference %+.1f%%"]):format(
						L[key], estimate, actual, 100 * (actual / estimate - 1))
				end
			end
		else
			rows[#rows + 1] = L["Measurements stale. Import a matching fight."]
		end
	end
	rows[#rows + 1] = L["Scenario estimates only. No live combat tracking. See the guide for assumptions."]
	return rows
end

-- One change at a time. Show the increments so these are never mistaken for a
-- universal priority list or an equal-cost item budget.
local function Priorities(s, profile)
	local rows = { L["Change one stat on this sheet / score change / effects. Sizes differ."] }
	local function Step(key, amount, label)
		local pair = G.Pair(s, {}, {}, profile)
		pair.raw[key] = amount
		if key == "hit" or key == "crit" then pair.raw[key == "hit" and "spellHit" or "spellCrit"] = amount end
		local d = G.Assess(s, pair, profile)
		local impact = {}
		local function Delta(name, value, unit)
			if value and math.abs(value) >= 0.005 then
				impact[#impact + 1] = ("%s %+.2f%s"):format(L[name], value, unit or "")
			end
		end
		if G.Tank(profile) then
			Delta("HP", d.hp)
			Delta("Physical EH", d.eh)
			Delta("Avoidance", d.avoid, "%")
			Delta("Incoming crit", d.vulnerable, "%")
			Delta("Unhealed time", d.components.survival, "%")
			Delta("TPS", d.components.threat, "%")
		end
		if profile == "hybrid" or profile == "cat" or profile == "pvp" then
			Delta("Cat damage", d.components.cat, "%")
		end
		if key == "hit" and (G.Tank(profile) or profile == "cat") then
			Delta("Usable Hit", d.useHit, "%")
		elseif key == "expertise" then
			Delta("Dodge removed", d.rear, "%")
			if G.Tank(profile) then Delta("Parry removed", d.parry, "%") end
		elseif profile == "healer" or profile == "balance" then
			Delta("Mana", d.mana)
			Delta("Healing", d.healing)
			Delta("Spell damage", d.damage)
			Delta("Spell crit", d.spellCrit, "%")
			Delta("Spell hit", d.spellHit, "%")
			Delta("Haste", d.haste, "%")
		end
		if #impact == 0 then impact[1] = L["See score and cap limits"] end
		local points = (d.missing or next(d.flags)) and "?" or (d.ep and "%+.2f EP" or "%+.2f"):format(d.score)
		rows[#rows + 1] = ("+%d %s   /   %s   /   %s"):format(amount, L[label], points, table.concat(impact, ", "))
	end
	if profile == "healer" or profile == "balance" then
		Step("int", 10, "Intellect")
		Step("spi", 10, "Spirit")
		Step("mp5", 5, "MP5")
		if profile == "healer" then Step("healing", 10, "Healing")
		else Step("spellDamage", 10, "Spell damage") Step("hit", 10, "Hit rating") end
	else
		if profile ~= "cat" then
			Step("sta", 10, "Stamina")
			Step("armor", 100, "Item armor")
			Step("defense", 1, "Defense rating")
			Step("dodge", 12, "Dodge rating")
			local school = G.Encounter(profile).school
			if G.Encounter(profile).magic > 0 then Step(school, 10, school) end
		end
		Step("agi", 10, "Agility")
		Step("str", 10, "Strength")
		Step("ap", 20, "Attack power")
		Step("dps", 1, "Weapon DPS")
		Step("hit", 10, "Hit rating")
		Step("expertise", 10, "Expertise rating")
	end
	Step("crit", 14, "Crit rating")
	Step("haste", 10, "Haste rating")
	return rows
end

local function CompareSaved(s, key)
	local saved = G.Character().sets[key]
	if not saved then return { L["Save that role first with /fd gear save <role>."] } end
	local lines = { G.names[key] .. " / " .. L["Saved -> current sheet"] }
	if saved.level ~= s.level or saved.build ~= s.build then return { L["Stale set. Save again."] } end
	if saved.form ~= s.form or saved.talents ~= s.talents then
		lines[#lines + 1] = L["Different forms or talents. Differences include buffs and passives."]
	end
	for _, k in ipairs({ "hp", "armor", "defense", "dodge", "hit", "exp", "crit", "ap", "mana", "healing", "spellHit" }) do
		if saved[k] and s[k] then
			lines[#lines + 1] = ("%s   %.2f   ->   %.2f   (%+.2f)"):format(L[k], saved[k], s[k], s[k] - saved[k])
		end
	end
	for _, slot in ipairs(G.slots) do
		if saved.links[slot] ~= s.links[slot] then
			lines[#lines + 1] = (saved.links[slot] or L["empty"]) .. "  ->  " .. (s.links[slot] or L["empty"])
		end
	end
	return lines
end

local function Meter(i, name, value, cap)
	local bar = panel.bars[i]
	local percent = value and cap and cap > 0 and min(1, max(0, value / cap)) or 0
	bar:SetValue(percent)
	if percent >= 1 then bar:SetStatusBarColor(0.10, 0.50, 0.32) else bar:SetStatusBarColor(0.13, 0.35, 0.54) end
	local text = value and cap and ("%.1f / %.1f"):format(value, cap) or "?"
	bar.caption:SetText(L[name] .. "  " .. text)
end

local function Next(list, key)
	for i, v in ipairs(list) do if v == key then return list[i % #list + 1] end end
	return list[1]
end

local function Buttons()
	for idx, spec in ipairs({
		{ "Role", function() G.Command(Next(ns.GEAR_OFFSPECS, panel.profile) == "none" and "bear" or Next(ns.GEAR_OFFSPECS, panel.profile)) end },
		{ "Encounter", function() G.Command("encounter " .. Next(G.scenarioKeys, G.Character().encounter or "auto")) end },
		{ "Model", "model" }, { "Verify swap", "check" }, { "Save set", "save" }, { "History", "history" },
		{ "Scan bags", "scan" }, { "Optimize", "optimize" }, { "Best by slot", "bis" }, { "Enchants", "enchant" },
		{ "WoWSims", "export" }, { "Priorities", "priorities" },
		{ "Talents", "talents" }, { "Compare", "compare" }, { "Import EP", "import" }, { "Measure", "measure" },
		{ "Phase", function() G.Command(G.Character().phase == 2 and "phase 1" or "phase 2") end },
		{ "Stop", "stop" },
	}) do
		local action = spec[2]
		Button(panel, spec[1], 14 + (idx - 1) % 6 * 104, 80 - math.floor((idx - 1) / 6) * 32, 100,
			type(action) == "function" and action or function() G.Command(action) end)
	end
end

function G.Show(s, profile)
	if not panel then
		panel = ns.Window("ForeverDruidGear", L["Forever Druid - Gear Advisor"], 650, 532)
		panel.bars = {}
		for i = 1, 3 do
			local bar = CreateFrame("StatusBar", nil, panel)
			bar:SetPoint("BOTTOMLEFT", 16 + (i - 1) * 208, 117)
			bar:SetSize(202, 24)
			bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
			bar:SetMinMaxValues(0, 1)
			local back = bar:CreateTexture(nil, "BACKGROUND")
			back:SetAllPoints()
			back:SetColorTexture(0.07, 0.10, 0.14, 0.95)
			bar.caption = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			bar.caption:SetPoint("CENTER")
			panel.bars[i] = bar
		end
		Buttons()
	end
	panel.profile = profile
	local config = G.Character()
	local title = ("|cffffb454%s|r   %s %d"):format(G.Encounter(profile).name, L["Phase"], config.phase or 1)
	local notes = G.Summary(G.Floors(profile))
	if notes ~= "" then title = title .. "    " .. L["Minimums"] .. " / " .. notes end
	panel.body:SetText(title .. "\n" .. G.Dashboard(s, profile))
	local caps = G.Caps(s.level, G.OffsetFor(profile), s.skill or s.level * 5)
	if profile == "balance" or profile == "healer" or profile == "pvp" then
		for i = 1, 3 do panel.bars[i]:Hide() end
	else
		for i = 1, 3 do panel.bars[i]:Show() end
		if G.Tank(profile) then Meter(1, "Defense", s.defense, caps.defense)
		else Meter(1, "White crit", s.crit, G.WhiteCap(caps, s.hit, s.exp, false)) end
		Meter(2, "Hit", s.hit, caps.hit)
		Meter(3, "Expertise", s.exp, G.Tank(profile) and caps.parry or caps.dodge)
	end
	panel:Show()
end

function G.Close()
	for _, frame in pairs({ panel, results, paste }) do if frame then frame:Hide() end end
	G.CancelSearch()
end

function G.Refresh()
	if not panel or not panel:IsShown() then return end
	ns.Debounce("gear-dashboard", 0.20, function()
		if not panel:IsShown() then return end
		if G.Restricted() then return G.Close() end
		local s, key = G.Snapshot(), G.Profile()
		if s then G.Show(s, key == "classic" and panel.profile or key)
		else panel:Hide() end
	end)
end
-- A completed recommendation is only valid for the equipment and bags
-- it inspected. History and saved-set views are deliberately snapshots.
local function HideSearch()
	if results and results.search then results:Hide() end
end
ns.Listen("FD_GEAR_DIRTY", HideSearch)
ns.On("BAG_UPDATE_DELAYED", HideSearch)
ns.Listen("FD_GEAR_DIRTY", G.Refresh)
ns.On("PLAYER_REGEN_DISABLED", G.Close)

function G.Run(s, profile, cmd, arg)
	local db = G.Character()
	if cmd == "scan" or cmd == "optimize" or cmd == "bis" or cmd == "enchant" then
		local name, phase = arg:match("^(%S*)%s*(%d*)$")
		local slot = name and G.Slot(name)
		local n = phase and phase ~= "" and tonumber(phase) or db.phase or 1
		if not name or name ~= "" and not slot or n ~= 1 and n ~= 2 then return false end
		G.Search(s, profile, cmd, slot, n)
	elseif cmd == "stop" then G.CancelSearch()
	elseif cmd == "phase" and (arg == "1" or arg == "2") then db.phase = tonumber(arg)
	elseif cmd == "priorities" then G.Results(G.names[profile] .. " / " .. L["Stat priorities"], Priorities(s, profile))
	elseif cmd == "model" then G.Results(G.names[profile] .. " / " .. L["Level 60 scenario"], Model(s, profile))
	elseif cmd == "talents" then
		local lines = { s.talentString or "" }
		for _, tree in ipairs(G.trees) do
			for _, t in ipairs(tree) do
				local rank = s.ranks[t[1]]
				if rank > 0 then lines[#lines + 1] = ("%s  %d/%d"):format(L[t[5]], rank, t[4]) end
			end
		end
		G.Results(L["Active talents"], lines)
	elseif cmd == "encounter" then
		if arg == "" then return G.Results(L["Encounter"], { table.concat(G.scenarioKeys, ", "), G.Summary(G.Encounter(profile)) }) or true end
		if arg ~= "auto" and not G.scenarios[arg] then return false end
		db.encounter, db.scenario = arg, nil
		G.Show(s, profile)
	elseif cmd == "minimum" or cmd == "scenario" then
		local floors = cmd == "minimum"
		local values = floors and G.Floors(profile) or db.scenario or {}
		if arg == "clear" then values = {}
		elseif arg ~= "" then
			local fields = G.Fields(arg, floors and G.floorLimits or G.scenarioLimits)
			if not fields then return ns.Print(L["Invalid value. Check the field name and bounds."]) or true end
			for k, n in pairs(fields) do values[k] = n end
		end
		if floors then db.floors[profile] = values else db.scenario = values end
		ns.Print(L[cmd], G.Summary(values), values.school or "", values.mob or "")
	elseif cmd == "compare" then G.Results(L["Saved equipment"], CompareSaved(s, arg == "" and profile or arg))
	elseif cmd == "check" then G.Track(s, profile, true)
	elseif cmd == "history" then
		if arg == "clear" then db.history = {} end
		G.Results(L["Gear history"], G.History())
	elseif (cmd == "loot" or cmd == "record") and (arg == "on" or arg == "off") then
		ns.db.gear[cmd] = arg == "on"
		if cmd == "record" and arg == "on" then G.Track(s, profile) end
		ns.Print(L[cmd], L[arg])
	elseif cmd == "import" or cmd == "measure" then
		if arg == "" then Import(profile, cmd)
		elseif cmd == "measure" and arg == "clear" then
			if db.measured then db.measured[profile] = nil end
		else
			local apply = cmd == "measure" and G.Measure or G.Pawn
			ns.Print(apply(s, profile, arg) and L["Calibration saved"] or L["Invalid calibration"])
		end
	else return false end
	G.Refresh()
	return true
end
