-- Keep the original all-forms comparison available alongside Gear Advisor.
local _, ns = ...
if not ns.supported then
	return
end
local L, M, G = ns.L, ns.tooltips, ns.gear

-- Every line the tooltip can show, in order: key, label, format ("%d" or "%.1f%%"), and how to
-- work it out from the raw stats. A conversion that comes back nil drops the line and shows the
-- raw stat instead (see RAW_LABELS).
local LINES = {
	{ "cat", "Cat attack power", "int" },
	{ "bear", "Bear attack power", "int" },
	{ "dps", "Weapon DPS", "decimal" }, { "expertise", "Expertise", "pct" },
	{ "critPct", "Crit chance", "pct" },
	{ "hitPct", "Hit chance", "pct" },
	{ "hastePct", "Haste", "pct" },
	{ "health", "Health", "int" },
	{ "armor", "Armor", "int" },
	{ "dodgePct", "Dodge chance", "pct" },
	{ "defense", "Defense", "int" },
	{ "mana", "Mana", "int" },
	{ "spellCritPct", "Spell crit chance", "pct" },
	{ "spellHitPct", "Spell hit chance", "pct" },
	{ "healing", "Healing", "int" },
	{ "spellDamage", "Spell damage", "int" },
	{ "mp5", "Mana per 5 sec", "int" },
	{ "spi", "Spirit", "int" },
}
-- Shown when a conversion is hidden: the stat itself.
local RAW_LINES = {
	{ "agi", "Agility" }, { "sta", "Stamina" }, { "int", "Intellect" }, { "crit", "Crit rating" },
	{ "hit", "Hit rating" }, { "haste", "Haste rating" }, { "dodge", "Dodge rating" },
	{ "defense", "Defense rating" }, { "expertise", "Expertise rating" },
}

-- Rounded the way it's shown: whole numbers, or percentages to up to two decimals.
local function Round(kind, value)
	local step = kind == "int" and 1 or 100
	local sign = value < 0 and -1 or 1
	return sign * math.floor(math.abs(value) * step + 0.5) / step
end

local function Signed(kind, value)
	value = Round(kind, value)
	local text = ("%.2f"):format(math.abs(value)):gsub("0$", "")
	if kind == "pct" then
		text = text .. "%"
	elseif kind == "int" then
		text = ("%d"):format(math.abs(value))
	end
	return (value < 0 and "-" or "+") .. text
end

local PLAIN, BETTER, WORSE, MIXED, SAME = { 0.9, 0.8, 0.5 }, { 0.3, 1, 0.3 }, { 1, 0.35, 0.35 }, { 1, 0.82, 0 }, { 0.6, 0.6, 0.6 }

-- The lines for one comparison (base = the equipped item's values, or nil for none), plus how many
-- got better and worse. With changesOnly, lines that don't change against the equipped item are
-- left out: a full list is up to sixteen lines, most of them the same on both items.
local function Compare(values, base, changesOnly)
	local lines, better, worse, unknown = {}, 0, 0, false
	-- One line: the item's value, then the change from what you wear (green better, red worse).
	-- Skipped when both round to nothing; a change too small to show leaves the line uncoloured.
	local function Add(label, kind, value, was)
		if value == nil or (base and was == nil) then
			unknown = true
			return
		end
		if Round(kind, value) == 0 and (was == nil or Round(kind, was) == 0) then
			return
		end
		local text = ("%s %s"):format(label, Signed(kind, value))
		local color = PLAIN
		local delta = was and Round(kind, value - was) or 0
		if delta ~= 0 then
			text = text .. (" (%s)"):format(Signed(kind, delta))
			if delta > 0 then
				color, better = BETTER, better + 1
			else
				color, worse = WORSE, worse + 1
			end
		elseif was and changesOnly then
			return
		end
		lines[#lines + 1] = { text, color[1], color[2], color[3] }
	end
	for _, line in ipairs(LINES) do
		local key, label, kind = line[1], line[2], line[3]
		local value = values[key]
		local was = base and base[key]
		if value ~= nil or was ~= nil then
			Add(L[label], kind, value, was)
		end
	end
	for _, line in ipairs(RAW_LINES) do
		local key, label = line[1], line[2]
		local value = values.raw[key]
		local was = base and base.raw[key]
		if value ~= nil or was ~= nil then
			-- If just one conversion was hidden, compare the same raw stat on both sides.
			Add(L[label], "int", values.source[key], base and base.source[key])
		end
	end
	return lines, better, worse, unknown
end

-- "vs Old Ring: upgrade", coloured: every changed line better, every one worse, or a count of each.
local function Verdict(name, better, worse, unknown)
	local text, color
	if unknown then
		text, color = L["Incomplete comparison"], MIXED
	elseif better > 0 and worse == 0 then
		text, color = L["upgrade"], BETTER
	elseif worse > 0 and better == 0 then
		text, color = L["downgrade"], WORSE
	elseif better > 0 then
		text, color = L["%d better, %d worse"]:format(better, worse), MIXED
	else
		text, color = L["the same for a druid"], SAME
	end
	return { ("%s %s: %s"):format(L["vs"], name or L["what you're wearing"], text), color[1], color[2], color[3] }
end

-- Tooltip lines as { text, r, g, b }: one comparison per equipped item the hovered one could
-- replace (two for rings and trinkets), each under a verdict line, or the item's own values when
-- there's nothing to compare against.
function M.Lines(link)
	local cfg = ns.db and ns.db.tooltips
	if not cfg or not cfg.enabled then
		return {}
	end
	local item = G.Item(link)
	if not item then
		return {}
	end
	local profile = G.Profile()
	local out = {}
	if profile ~= "classic" and cfg.compare and item.slot then
		local s = G.Snapshot()
		if s then
			out = G.Lines(item, s, profile)
			if #out > 0 then
				return out
			end
		else
			return G.RawLines(item)
		end
	end
	local values = G.Values(item.raw)
	for _, swap in ipairs(cfg.compare and G.Swaps(item, G.Inventory()) or {}) do
		if swap.missing or swap.needsMain then
			out[#out + 1] = { L["Incomplete comparison"], MIXED[1], MIXED[2], MIXED[3] }
		elseif #swap.old > 0 then
			local lines, better, worse, unknown = Compare(values, G.Values(swap.raw), cfg.changesOnly)
			out[#out + 1] = Verdict(G.SwapName(swap), better, worse, unknown)
			for _, line in ipairs(lines) do
				out[#out + 1] = line
			end
		end
	end
	if #out == 0 then
		out = Compare(values, nil, false)
	end
	return out
end

local function OnItem(tooltip)
	-- The main and linked-item tooltips only, not the side-by-side comparison ones.
	if not (tooltip and tooltip.GetItem) or (tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip) then
		return
	end
	local ok, _, link = pcall(tooltip.GetItem, tooltip)
	if not ok or ns.IsSecret(link) or type(link) ~= "string" then
		return
	end
	local lines = M.Lines(link)
	if #lines == 0 then
		return
	end
	tooltip:AddLine(ns.DISPLAY_NAME, 1, 0.49, 0.04)
	for _, line in ipairs(lines) do
		tooltip:AddLine(line[1], line[2], line[3], line[4])
	end
end
M.OnItem = OnItem

ns.Listen("FD_LOGIN", function()
	TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip)
		local ok, err = pcall(OnItem, tooltip)
		if not ok then
			ns.ReportError(err)
		end
	end)
end)
