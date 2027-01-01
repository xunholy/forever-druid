-- Equipment planning is read-only. Work in small batches and abandon a search when its inputs change.
local _, ns = ...
if not ns.supported then return end
local G, L = ns.gear, ns.L
local min = math.min
local names = {
	"head", "neck", "shoulder", "shirt", "chest", "waist", "legs", "feet", "wrist", "hands",
	"ring", "ring2", "trinket", "trinket2", "back", "main", "off", "relic",
}
G.slotNames = names

function G.Slot(name)
	for _, k in ipairs(G.slots) do
		if name == names[k] or tonumber(name) == k then return k end
	end
end

local function Equipped(s)
	local list = {}
	for slot, link in pairs(s.links) do
		local item = G.Item(link)
		if not item or item.pending then return nil end
		list[slot] = item
	end
	return list
end

local function BagItems(s)
	local bags, skipped = {}, 0
	for bag = 0, 4 do
		for slot = 1, ns.SafeReadable(C_Container.GetContainerNumSlots, bag) or 0 do
			local link = ns.SafeReadable(C_Container.GetContainerItemLink, bag, slot)
			local item = link and G.Item(link)
			if link and not item then
				skipped = skipped + 1
			elseif item and item.slot and not item.unwearable and (not item.required or item.required <= s.level)
					and ns.SafeReadable(C_Item.IsUsableItem, item.id) then
				bags[#bags + 1] = item
			end
		end
	end
	return bags, skipped
end

local function Copy(t)
	local out = {}
	for k, v in pairs(t) do out[k] = v end
	return out
end

function G.Loadout(s, current, chosen, profile)
	if not G.Legal(chosen) then return nil end
	local adds, removes, changes = {}, {}, {}
	for _, slot in ipairs(G.slots) do
		local a, b = chosen[slot], current[slot]
		if a ~= b and (not a or not b or a.link ~= b.link) then
			local add, remove = a and G.Bare(a), b and G.Bare(b)
			if a and not add or b and not remove then return nil end
			if add then adds[#adds + 1] = add end
			if remove then removes[#removes + 1] = remove end
			changes[#changes + 1] = slot
		end
	end
	local d = G.Assess(s, G.Pair(s, adds, removes, profile), profile)
	d.changes = changes
	return d
end

-- Each bag position can be consumed once. Twin slots share the same position list.
-- Two-handers clear the off hand. A one-hander plus a focus is built in two steps.
local function Options(bags)
	local pools = {}
	for index, item in ipairs(bags) do
		local list = pools[item.slot] or {}
		pools[item.slot], list[#list + 1] = list, index
	end
	pools[12], pools[14] = pools[11], pools[13]
	local order, product = {}, 1
	for _, slot in ipairs(G.slots) do
		if pools[slot] then
			order[#order + 1] = slot
			product = product * (#pools[slot] + 1)
		end
	end
	return pools, order, product
end

local function Safe(d)
	return d and not d.missing and not next(d.flags) and #d.lost == 0 and #d.violations == 0 and d.status ~= "partial"
end

local function Better(a, b)
	if a.rank == b.rank then
		if a.n == b.n then return a.id < b.id end
		return a.n < b.n
	end
	return a.rank > b.rank
end

function G.Optimize(s, profile, pause)
	local current = Equipped(s)
	if not current then return nil, L["Wait for your equipped items to load."] end
	local bags, skipped = BagItems(s)
	local pools, order, product = Options(bags)
	local exact = product <= 4096
	local states = { { gear = current, used = {} } }
	local baseline = G.Loadout(s, current, current, profile)
	local best, tried = nil, 0
	if Safe(baseline) then best = { gear = current, d = baseline, rank = baseline.score, n = 0, id = 0 } end
	for stage, slot in ipairs(order) do
		local nextStates = {}
		for _, state in ipairs(states) do
			local seen = {}
			for j = 0, #pools[slot] do
				local pos = pools[slot][j]
				local item = pos and bags[pos]
				local blocked = slot == 17 and state.gear[16] and state.gear[16].loc == "INVTYPE_2HWEAPON"
				if not pos or (not blocked and not state.used[pos] and not seen[item.link]) then
					local gear, used = Copy(state.gear), Copy(state.used)
					if pos then
						gear[slot], used[pos], seen[item.link] = item, true, true
						if item.loc == "INVTYPE_2HWEAPON" then gear[17] = nil end
					end
					tried = tried + 1
					if pause then pause(tried) end
					local d = G.Loadout(s, current, gear, profile)
					if not d or d.missing or next(d.flags) then skipped = skipped + 1 end
					-- A later replacement can repair a temporary cap, unique or set conflict.
					local node = { gear = gear, used = used, id = tried, n = d and #d.changes or 99,
						rank = d and d.score - 25 * d.shortfall - #d.lost - (next(d.flags) and 10 or 0) or -1e6 }
					if Safe(d) and (not best or Better(node, best)) then best, node.d = node, d end
					if stage < #order then nextStates[#nextStates + 1] = node end
				end
			end
		end
		if not exact and #nextStates > 64 then
			table.sort(nextStates, Better)
			for k = #nextStates, 65, -1 do nextStates[k] = nil end
		end
		states = nextStates
	end
	return { best = best, exact = exact, tried = tried, skipped = skipped, baseline = baseline }
end

local function Recommend(d)
	return Safe(d) and (d.status == "up" or d.status == "prefer")
end

function G.Secondary(s, profile)
	local saved = G.Character().sets[profile]
	if saved and saved.level == s.level and saved.build == s.build then return saved, true end
	return s
end

function G.Loot(s, item, profile)
	local second = ns.db.gear.offspec
	local main, off, review, danger
	local swaps = G.Swaps(item, s.links, true)
	if #swaps == 0 then review = true end
	for _, swap in ipairs(swaps) do
		local d = G.Evaluate(s, item, swap, profile)
		if Recommend(d) and (not main or d.score > main.score) then
			main = d
		elseif not d or d.status == "partial" or d.status == "mixed" then
			review = true
		elseif d.status == "warn" then
			danger = true
		end
	end
	if main then return L["Consider Need for main spec"], "up" end
	if second ~= "none" and second ~= profile then
		local base = G.Secondary(s, second)
		for _, swap in ipairs(G.Swaps(item, base.links, true)) do
			if Recommend(G.Evaluate(base, item, swap, second)) then off = true end
		end
	end
	if off then return L["Off-spec upgrade / check group rules"], "info" end
	if review then return L["Review before rolling"], "partial" end
	if danger then return L["Keep current set / threshold at risk"], "warn" end
	return L["Greed or pass if unwanted"], "same"
end

ns.On("START_LOOT_ROLL", function(_, roll)
	if not ns.db or not ns.db.gear.loot or ns.IsSecret(roll) or G.Restricted() or G.Profile() == "classic" then return end
	local link = ns.SafeReadable(GetLootRollItemLink, roll)
	local item, s = G.Item(link), G.Snapshot()
	if s and item and item.slot then ns.Print(link, (G.Loot(s, item, G.Profile()))) end
end)

function G.Ranked(s, profile, pause)
	local items, skipped = BagItems(s)
	local rows, seen = {}, {}
	for index, item in ipairs(items) do
		if pause then pause(index) end
		if not seen[item.link] then
			seen[item.link] = true
			for _, swap in ipairs(G.Swaps(item, s.links, true)) do
				local d = G.Evaluate(s, item, swap, profile)
				if d and Safe(d) then
					if Recommend(d) then
						rows[#rows + 1] = { rank = d.score, id = index, n = swap.slot,
							text = ("%+.2f  %s / %s - %s"):format(d.score, item.link, G.SwapName(swap), d.verdict) }
					end
				else
					skipped = skipped + 1
				end
			end
		end
	end
	table.sort(rows, Better)
	local out = {}
	for _, row in ipairs(rows) do out[#out + 1] = row.text end
	return out, skipped
end

local function TwoHand(item) return item and item.loc == "INVTYPE_2HWEAPON" end

local function SourceItem(id)
	local rec = G.Record(id)
	local raw = G.DecodeStats(rec.stats)
	raw.dps = rec.dps
	return { id = id, slot = rec.slot, raw = raw, set = rec.set, preview = true, link = "item:" .. id,
		loc = rec.hand == 4 and "INVTYPE_2HWEAPON" or nil }
end

-- A shopping list, ranked against this character. No assumed random suffix or invisible proc.
function G.BestInSlot(s, profile, slot, phase, pause)
	local rows, skipped = {}, 0
	local primary = slot == 12 and 11 or slot == 14 and 13 or slot
	for n, id in ipairs(G.bySlot[primary] or {}) do
		if pause then pause(n) end
		local rec = G.Record(id)
		local faction = rec.faction == 0 or rec.faction == 1 and s.faction == "Alliance" or rec.faction == 2 and s.faction == "Horde"
		if faction and rec.phase <= phase and rec.level <= s.level and not rec.variant then
			local item = SourceItem(id)
			local worn = s.links[slot] and G.Item(s.links[slot])
			local swap = { old = {}, slot = slot, missing = s.links[slot] and not worn }
			if worn then swap.old[1] = worn end
			if TwoHand(item) and s.links[17] then
				local oh = G.Item(s.links[17])
				if oh then swap.old[#swap.old + 1] = oh else swap.missing = true end
			end
			if slot == 17 and TwoHand(G.Item(s.links[16])) then swap.needsMain = true end
			local d = G.Evaluate(s, item, swap, profile)
			if Safe(d) then
				rows[#rows + 1] = { rank = d.score, id = id, n = rec.phase,
					text = (L["%+.2f  P%d  %s (#%d) / %s"]):format(d.score, rec.phase, rec.name, id,
						rec.source ~= "" and rec.source or L["source unknown"]) }
			else
				skipped = skipped + 1
			end
		end
	end
	table.sort(rows, Better)
	return rows, skipped
end

local function Fits(row, slot, item)
	if row[4] == 1 and not TwoHand(item) then return false end
	if row[4] > 1 and row[4] ~= 5 then return false end
	for _, allowed in ipairs(row[5]) do
		if allowed == slot then return true end
	end
	return false
end

function G.EnchantList(s, profile, slot, phase)
	local worn = G.Item(s.links[slot])
	if not worn or worn.pending then return {}, 0 end
	local rows, seen, old = {}, {}, {}
	for _, row in ipairs(G.enchants) do
		if row[1] == worn.enchant and Fits(row, slot, worn) then old[1] = row end
	end
	if worn.enchant and worn.enchant > 0 and not old[1] then return {}, 1 end
	local function Enchant(row)
		local raw = G.DecodeStats(row[6])
		raw.weaponDamage = row[7]
		return { id = -row[1], preview = true, raw = raw, enchantEffects = row[8] }
	end
	local remove = old[1] and { Enchant(old[1]) } or {}
	for _, row in ipairs(G.enchants) do
		if row[3] <= phase and not seen[row[1]] and Fits(row, slot, worn) then
			seen[row[1]] = true
			local d = G.Assess(s, G.Pair(s, { Enchant(row) }, remove, profile), profile)
			if Safe(d) then
				local text = ("%+.2f  %s (#%d)"):format(d.score, row[2], row[1])
				if row[9] ~= "" then text = text .. " / " .. row[9] end
				rows[#rows + 1] = { rank = d.score, n = 0, id = row[1], text = text }
			end
		end
	end
	table.sort(rows, Better)
	return rows, 0
end

local job
local function Cancel()
	if job then
		job = nil
		ns.Print(L["Gear search stopped. Refresh after changes."])
	end
end
ns.Listen("FD_GEAR_DIRTY", Cancel)
ns.On("BAG_UPDATE_DELAYED", Cancel)
ns.On("PLAYER_REGEN_DISABLED", Cancel)
G.CancelSearch = Cancel

function G.Search(s, profile, kind, slot, phase)
	Cancel()
	local started, signature = G.Character(), G.Fingerprint(s, profile)
	local function Work(pause)
		local lines = {}
		if kind == "optimize" then
			local result, err = G.Optimize(s, profile, pause)
			if not result then return { err } end
			local best = result.best
			lines[1] = (L["%s / %d evaluated / %d incomplete or invalid"]):format(
				result.exact and L["Full search"] or L["Bounded search (64 paths)"], result.tried, result.skipped)
			if not best then
				lines[2] = L["No verified set meets all minimums and current caps."]
			elseif best.n == 0 then
				lines[2] = L["Keep current gear. No better verified set found."]
			else
				local d = best.d
				lines[2] = (L["Best found %+.2f points / %d changes"]):format(d.score, best.n)
				for _, k in ipairs(d.changes) do
					lines[#lines + 1] = L[names[k]] .. "  " .. (best.gear[k] and best.gear[k].link or L["clear hand"])
				end
				for _, note in ipairs(d.notes) do lines[#lines + 1] = note end
				local a = d.after
				lines[#lines + 1] = (L["Projected HP %s / Defense %s / Hit %.2f%% / Expertise %.2f%%"]):format(
					a.hp and math.floor(a.hp) or "?", a.defense or "?", a.hit or 0, a.exp or 0)
			end
		elseif kind == "scan" then
			local count
			lines, count = G.Ranked(s, profile, pause)
			table.insert(lines, 1, (L["%d upgrades / %d incomplete or unsafe"]):format(#lines, count))
		else
			local slots = slot and { slot } or G.slots
			local lookup = kind == "bis" and G.BestInSlot or G.EnchantList
			lines[1] = (L["Through phase %d / ranked for your current gear"]):format(phase)
			for _, k in ipairs(slots) do
				local rows, missing = lookup(s, profile, k, phase, pause)
				if slot or #rows > 0 then
					lines[#lines + 1] = L[names[k]] .. " / " .. (L["%d skipped"]):format(missing)
					for i = 1, min(#rows, slot and 8 or 2) do lines[#lines + 1] = rows[i].text end
					if #rows == 0 then lines[#lines + 1] = L["No verified alternatives"] end
				end
				pause()
			end
		end
		return lines
	end
	local thread = coroutine.create(Work)
	local count = 0
	local function Pause()
		count = count + 1
		if count % 20 == 0 then coroutine.yield() end
	end
	local function Step()
		if job ~= thread or G.Restricted() or G.Character() ~= started then
			if job == thread then Cancel() end
			return
		end
		local live = G.Snapshot()
		if not live or (live ~= s and G.Fingerprint(live, profile) ~= signature) then
			Cancel()
			return
		end
		local ok, lines = coroutine.resume(thread, Pause)
		if not ok then
			job = nil
			ns.ReportError(lines)
		elseif coroutine.status(thread) == "dead" then
			job = nil
			G.Results(G.names[profile] .. " / " .. L[kind], lines, true)
		else
			C_Timer.After(0.01, Step)
		end
	end
	job = thread
	ns.Print(L["Searching gear. Use /fd gear stop to cancel."])
	Step()
end
