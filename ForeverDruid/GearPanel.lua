-- Character-only saved sets and calibration. Nothing in here equips gear, trades items,
-- touches a secure button, sends data off client, or evaluates text as Lua.
local _, ns = ...
if not ns.supported then
	return
end
local G, L = ns.gear, ns.L

local function Fingerprint(s, profile)
	local parts = { s.build, s.level, s.form, s.talents, G.OffsetFor(profile), tostring(ns.db.gear.equalEnchants) }
	for _, stat in ipairs({ "defense", "hit", "exp", "skill", "crit", "armor", "hp", "dodge", "ap" }) do
		parts[#parts + 1] = tostring(s[stat])
	end
	for _, slot in ipairs(G.slots) do
		parts[#parts + 1] = s.links[slot] or "-"
	end
	return table.concat(parts, ";")
end

-- Simple copy/paste format. The variable names are units, not combat rating IDs.
local allowed = {
	hp = true, armor = true, defense = true, dodge = true, bear = true, cat = true, dps = true,
	crit = true, haste = true, useHit = true, rear = true, parry = true, mana = true, spi = true,
	healing = true, damage = true, spellCrit = true, spellHit = true, mp5 = true,
}

for _, school in ipairs(G.schools) do
	allowed[school] = true
end

function G.ImportWeights(s, profile, input)
	if #input > 1024 then
		return false
	end
	local values = {}
	for token in input:gmatch("%S+") do
		local key, str = token:match("^(%a+)=([+-]?[%d%.]+)$")
		local n = tonumber(str)
		if not allowed[key] or not n or math.abs(n) > 100000 or values[key] then
			return false
		end
		values[key] = n
	end
	if not next(values) then
		return false
	end
	G.Character().weights[profile] = { values = values, source = Fingerprint(s, profile) }
	return true
end

function G.Estimate(s, profile, d)
	local entry = G.Character().weights[profile]
	if not entry then
		return nil
	end
	if entry.source ~= Fingerprint(s, profile) then
		return L["Weights stale, recalibrate"]
	end
	if d.missing or next(d.flags) then
		return nil
	end
	local points = 0
	for key, w in pairs(entry.values) do
		if not d[key] then
			return nil
		end
		points = points + w * d[key]
	end
	return (L["Custom weights %+.2f EP"]):format(points)
end

-- EquipmentSpec order. Empty slots need placeholders, especially before the relic.
function G.Export(s)
	local items = {}
	for _, slot in ipairs(G.slots) do
		local link = s.links[slot]
		local value = "{}"
		if link then
			local id, enchant = link:match("item:(%d+):(%d*)")
			id = tonumber(id) or ns.SafeReadable(C_Item.GetItemInfoInstant, link)
			if not id then
				return nil
			end
			local suffix = link:match("item:%d+:[^:]*:[^:]*:[^:]*:[^:]*:[^:]*:(%-?%d+)")
			value = ('{"id":%d'):format(id)
			if tonumber(enchant) and tonumber(enchant) > 0 then
				value = value .. (',"enchant":%d'):format(enchant)
			end
			if tonumber(suffix) and tonumber(suffix) ~= 0 then
				value = value .. (',"randomSuffix":%d'):format(suffix)
			end
			value = value .. "}"
		end
		items[#items + 1] = value
	end
	return '{"class":"Druid","flavor":"forever","gear":{"items":[' .. table.concat(items, ",") .. ']}}'
end

local function Value(n, pct)
	if not n then
		return "?"
	end
	return (pct and "%.2f%%" or "%.0f"):format(n)
end

local function Meter(label, n, cap, pct)
	local line = L[label] .. "  " .. Value(n, pct) .. " / " .. Value(cap, pct)
	if n and cap then
		if n >= cap - 1e-6 then
			line = line .. "  |cff60db82" .. L["reached"] .. "|r"
		else
			line = line .. "  |cffffc958" .. Value(cap - n, pct) .. " " .. L["short"] .. "|r"
		end
	end
	return line
end

local function Casting(rows, profile)
	local mana = ns.SafeReadable(UnitPowerMax, "player", Enum.PowerType.Mana)
	local regen = G.Num(ns.SafeReadable(GetManaRegen))
	rows[#rows + 1] = (L["Mana %s     MP5 outside casting %s"]):format(Value(mana), Value(regen and 5 * regen))
	if profile == "healer" then
		rows[#rows + 1] = L["Healing"] .. "  " .. Value(ns.SafeReadable(GetSpellBonusHealing))
	else
		local rating = G.Num(ns.SafeReadable(GetCombatRatingBonus, 8))
		local mod = G.Num(ns.SafeReadable(GetSpellHitModifier))
		rows[#rows + 1] = (L["Nature %s     Arcane %s     Spell hit %s"]):format(
			Value(ns.SafeReadable(GetSpellBonusDamage, 4)), Value(ns.SafeReadable(GetSpellBonusDamage, 7)),
			Value(rating and mod and rating + mod, true))
	end
end

function G.Dashboard(s, profile)
	local offset = G.OffsetFor(profile)
	local d = G.Project(s, G.Empty(), G.Empty(), offset)
	local v, c = d.after, d.caps
	local rows = {
		("|cffff7d0a%s|r   %s   %s %d"):format(G.names[profile], L[s.form], L["Target level"], s.level + offset),
		(L["Health %s     Armor %s     AP %s"]):format(Value(s.hp), Value(s.armor), Value(s.ap)),
	}
	local tank = G.Tank(profile)
	if tank or profile == "pvp" then
		rows[#rows + 1] = (L["Sheet dodge %s     Enemy miss %s     Avoidance %s"]):format(
			Value(s.dodge, true), Value(v.miss, true), Value(v.avoid, true))
		rows[#rows + 1] = (L["Thick Hide %d/3     Heart of the Wild %d/5"]):format(s.thick, s.wild)
	end
	if tank then
		rows[#rows + 1] = Meter("Defense", s.defense, c.defense) .. "     " .. L["Incoming crit"] .. " " .. Value(v.vulnerable, true)
		if v.dr and ns.db.gear.effectiveHealth then
			rows[#rows + 1] = Meter("Physical reduction", v.dr, 75, true) .. "     " .. L["Physical EH"] .. " " .. Value(v.eh)
		elseif s.form ~= "bear" then
			rows[#rows + 1] = L["Shift to Dire Bear for physical effective health."]
		end
		for _, school in ipairs(G.schools) do
			if school == profile then
				rows[#rows + 1] = (L["Current %s resistance %s"]):format(L[school], Value(s[school]))
			end
		end
	end
	if tank or profile == "cat" then
		rows[#rows + 1] = Meter("Melee hit", s.hit, c.hit, true) .. "     " .. L["Feral skill"] .. " " .. Value(s.skill)
		rows[#rows + 1] = Meter("Expertise (dodge)", s.exp, c.dodge, true)
		if tank then
			rows[#rows + 1] = Meter("Expertise (parry)", s.exp, c.parry, true)
		end
		if tank and s.form == "bear" or not tank and s.form == "cat" then
			rows[#rows + 1] = Meter("White crit (est.)", s.crit, G.WhiteCap(c, s.hit, s.exp, tank), true)
		end
		if not s.skill then
			rows[#rows + 1] = L["Assumes trained Feral skill at this level."]
		end
	elseif profile == "healer" or profile == "balance" then
		Casting(rows, profile)
	end
	if G.Profile() == "classic" then
		rows[#rows + 1] = L["Preview only. Choose a role with /fd gear help to change tooltips."]
	end
	local names = {}
	for _, key in ipairs(ns.GEAR_OFFSPECS) do
		if G.Character().sets[key] then
			names[#names + 1] = key
		end
	end
	rows[#rows + 1] = L["Saved sets"] .. "  " .. (#names > 0 and table.concat(names, ", ") or L["none"])
	rows[#rows + 1] = L["Snapshot at refresh. ? means unavailable. Caps are PvE estimates."]
	return table.concat(rows, "\n")
end

-- On demand only. Consider both replacements and never silently rank a partial result.
function G.Scan(s, profile)
	local result, seen, skipped = {}, {}, 0
	for bag = 0, 4 do
		for i = 1, ns.SafeReadable(C_Container.GetContainerNumSlots, bag) or 0 do
			local link = ns.SafeReadable(C_Container.GetContainerItemLink, bag, i)
			if link and not seen[link] then
				seen[link] = true
				local item = G.Item(link)
				if not item then
					skipped = skipped + 1
				elseif item.slot and not item.unwearable and ns.SafeReadable(C_Item.IsUsableItem, item.id) then
					for _, swap in ipairs(G.Swaps(item, s.links)) do
						local d = G.Evaluate(s, item, swap, profile)
						if d and d.status == "up" then
							result[#result + 1] = link .. " / " .. G.SwapName(swap) .. " - " .. d.verdict
						elseif not d or d.status == "partial" then
							skipped = skipped + 1
						end
					end
				end
			end
		end
	end
	return result, skipped
end

local panel, copy
local function ExportWindow(s)
	local json = G.Export(s)
	if not json then
		ns.Print(L["Item data unavailable. Try again after items load."])
		return
	end
	if not copy then
		copy = ns.Window("ForeverDruidGearExport", L["WoWSims gear"], 510, 270)
		copy.body:SetText(L["Copy to WoWSims > Import > Addon. Gear only. Check enchants, suffixes and talents in the simulator."])
		local scroll = CreateFrame("ScrollFrame", "ForeverDruidGearScroll", copy, "InputScrollFrameTemplate")
		scroll:SetPoint("TOPLEFT", 18, -90)
		scroll:SetPoint("BOTTOMRIGHT", -18, 20)
		copy.edit = rawget(scroll, "EditBox")
		copy.edit:SetWidth(445)
		copy.edit:SetAutoFocus(false)
		copy.edit:SetFontObject("ChatFontNormal")
	end
	copy:Show()
	copy.edit:SetText(json)
	copy.edit:SetFocus()
	copy.edit:HighlightText()
end

local function Show(s, profile)
	if not panel then
		panel = ns.Window("ForeverDruidGear", L["Forever Druid - Gear Advisor"], 530, 410)
		local function Button(label, x, command)
			local button = ns.WindowButton(panel, L[label], 112, function()
				G.Command(command)
			end)
			button:SetPoint("BOTTOMLEFT", x, 16)
		end
		Button("Refresh", 16, "")
		Button("Scan bags", 137, "scan")
		Button("Save set", 258, "save")
		Button("WoWSims", 379, "export")
	end
	panel.body:SetText(G.Dashboard(s, profile))
	panel:Show()
end

ns.On("PLAYER_REGEN_DISABLED", function()
	if panel then
		panel:Hide()
	end
	if copy then
		copy:Hide()
	end
end)

local function Help()
	ns.Print(L["/fd gear [bear|dungeon|threat|health|cat|hybrid|healer|balance|pvp|auto|classic]"])
	ns.Print(L["/fd gear [fire|nature|frost|shadow|arcane] for Bear resistance sets"])
	ns.Print(L["/fd gear save [role], delete <role>, scan, export, weights <key=value ...|clear>"])
	ns.Print(L["/fd gear effect <itemID> <stat> <amount> <uptime %> or effect <itemID> clear"])
end

local function Effect(input)
	local id, key, amount, uptime = input:match("^(%d+)%s+(%a+)%s*(%d*)%s*(%d*)$")
	id, amount, uptime = tonumber(id), tonumber(amount), tonumber(uptime)
	if not id or id <= 0 or id > 100000000 then
		return Help()
	end
	if key == "clear" then
		G.Character().effects[id] = nil
	elseif allowed[key] and amount and amount <= 100000 and uptime and uptime <= 100 then
		G.Character().effects[id] = { key = key, amount = amount, uptime = uptime }
	else
		return Help()
	end
	ns.Print(L["Updated manual effect for item"], id)
end

function G.Command(input)
	local cmd, arg = strtrim(input or ""):match("^(%S*)%s*(.*)$")
	cmd = strlower(cmd)
	if cmd == "help" then
		return Help()
	end
	if G.names[cmd] and cmd ~= "none" then
		ns.db.gear.profile = cmd
		ns.Print(L["Gear Advisor"], G.names[cmd])
		if cmd == "classic" then
			if panel then
				panel:Hide()
			end
			return
		end
		cmd = ""
	end
	G.Invalidate()
	local s = G.Snapshot()
	if not s then
		ns.Print(L["Gear snapshot unavailable. Try again out of combat."])
		return
	end
	local profile = G.Profile()
	if profile == "classic" then
		-- Preview the dashboard without silently replacing the original tooltip.
		profile = (ns.role == "caster" or ns.role == "feral") and "bear" or ns.role
	end
	local db = G.Character()
	if cmd == "" then
		Show(s, profile)
	elseif cmd == "save" or cmd == "delete" then
		local key = arg == "" and profile or strlower(arg)
		if not G.names[key] or key == "classic" or key == "auto" or key == "none" or (cmd == "delete" and arg == "") then
			return Help()
		end
		if cmd == "save" then
			db.sets[key] = s
			ns.Print(L["Saved equipment snapshot"], G.names[key])
		else
			db.sets[key] = nil
			ns.Print(L["Removed equipment snapshot"], G.names[key])
		end
		if panel and panel:IsShown() then
			Show(s, profile)
		end
	elseif cmd == "scan" then
		local rows, skipped = G.Scan(s, profile)
		ns.Print(G.names[profile], L["bag upgrades"], #rows, L["incomplete comparisons"], skipped)
		for _, line in ipairs(rows) do
			ns.Print(line)
		end
	elseif cmd == "export" then
		ExportWindow(s)
	elseif cmd == "weights" then
		if arg == "clear" then
			db.weights[profile] = nil
		elseif not G.ImportWeights(s, profile, arg) then
			return ns.Print(L["Invalid weights. Use space-separated key=value pairs, e.g. /fd gear weights bear=1 crit=10"])
		end
		ns.Print(L["Updated weights"], G.names[profile])
	elseif cmd == "effect" then
		Effect(arg)
	else
		Help()
	end
end
