-- Aggro radius: a coloured dot and the estimated aggro radius on each enemy nameplate, refreshed five
-- times a second. Red: you're inside the radius; orange: you might be; yellow: within the margin;
-- green: clear; grey: no range reading. The maths, the pull log and learning are in AggroData.lua.
--
-- Once a mob is fighting the radius no longer matters, so the same spot shows your threat on it
-- (in a group by default): green to red and your threat percentage. See A.Threat.
--
-- Markers are our own frames parented to the nameplate, so they work with Blizzard's plates and with
-- Plater, never touch the plate's fields, and aren't part of the HUD (they stay up while mounted).

local _, ns = ...
if not ns.supported then
	return
end
local A = ns.aggro

local TICK = 0.2
local MAX_PLATES = 40
local SOUND_THROTTLE = 3
local MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"

local module = ns.RegisterModule("aggroradius", {})

local markers = setmetatable({}, { __mode = "k" }) -- nameplate frame -> marker
local unitMarker = {} -- "nameplate3" -> the marker on that unit's plate
local state = {} -- "nameplate3" -> last reading (one table per token, rewritten in place)
local memo = {} -- "nameplate3" -> what A.ReadUnit keeps between readings of the same mob
local drawn = 0 -- bumped when a setting changes, so every marker is drawn again
local ticker
local lastSound = -math.huge

local function Config()
	return ns.ModuleConfig("aggroradius")
end

local function IsPlateUnit(unit)
	return type(unit) == "string" and unit:match("^nameplate%d+$") ~= nil
end

local function PlayerInCombat()
	local v = ns.SafeReadable(UnitAffectingCombat, "player")
	if v == nil then
		return ns.InCombat()
	end
	return v and true or false
end

local function CreateMarker(plate)
	local m = CreateFrame("Frame", nil, plate)
	m:SetSize(12, 12)
	m:SetPoint("RIGHT", plate, "LEFT", -2, 0)
	m:SetFrameLevel((plate:GetFrameLevel() or 0) + 10)
	local dot = m:CreateTexture(nil, "OVERLAY")
	dot:SetTexture("Interface\\Buttons\\WHITE8x8")
	dot:SetSize(10, 10)
	dot:SetPoint("RIGHT", m, "RIGHT")
	local mask = m:CreateMaskTexture()
	mask:SetTexture(MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	mask:SetAllPoints(dot)
	dot:AddMaskTexture(mask)
	local text = m:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	text:SetPoint("RIGHT", dot, "LEFT", -2, 0)
	m.dot, m.text = dot, text
	m:SetScale(Config().scale or 1)
	m:Hide()
	return m
end

local function MarkerFor(unit)
	local m = unitMarker[unit]
	if m then
		return m
	end
	local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
	if not ok or ns.IsSecret(plate) or not plate then
		return nil
	end
	m = markers[plate]
	if not m then
		m = CreateMarker(plate)
		markers[plate] = m
	end
	unitMarker[unit] = m
	return m
end

local function HideUnit(unit)
	local m = unitMarker[unit]
	if m then
		m:Hide()
	end
end

local STEALTH_ALPHA = 0.4

local function Show(m, cls, text, faded)
	local c = A.colors[cls] or A.colors.unknown
	m.dot:SetVertexColor(c[1], c[2], c[3])
	if m.shownText ~= text then
		m.text:SetText(text)
		m.shownText = text
	end
	m.text:SetTextColor(c[1], c[2], c[3])
	m:SetAlpha(faded and STEALTH_ALPHA or 1)
	m.state = cls
	m:Show()
end

-- Threat is worth showing in a group, where someone else can take or lose the mob.
local function ThreatWanted(cfg)
	return cfg.threat and (cfg.threatSolo or IsInGroup()) or false
end

function module.UpdateUnit(unit, now, playerInCombat, stealthed)
	local cfg = Config()
	local unitMemo = memo[unit]
	if not unitMemo then
		unitMemo = {}
		memo[unit] = unitMemo
	end
	local info = A.ReadUnit(unit, cfg, unitMemo)
	local prev = state[unit]

	if info and info.inCombat then
		-- The mob just entered combat. If it was calm a moment ago and so were you, log the pull.
		if prev and not prev.inCombat and not prev.playerInCombat then
			local pullMin, pullMax = A.GetRange(unit)
			local rec = A.RecordPull(unit, prev, info, pullMin, pullMax)
			if rec then
				A.Learn(rec)
			end
		end
		if prev then
			wipe(prev)
		else
			prev = {}
			state[unit] = prev
		end
		prev.inCombat = true
		local color, text
		if ThreatWanted(cfg) then
			color, text = A.Threat(unit, ns.form == "bear")
		end
		local m = color and MarkerFor(unit)
		if m then
			Show(m, color, cfg.showText and text or "")
			m.threat = true
		else
			HideUnit(unit)
		end
		return
	end
	if not info then
		state[unit] = nil
		HideUnit(unit)
		return
	end

	local minRange, maxRange = A.GetRange(unit)
	A.CountReading(minRange ~= nil, playerInCombat)
	local cls = A.Classify(info.radius, minRange, maxRange, cfg.margin)
	local m = MarkerFor(unit)
	-- Most passes change nothing: the same mob at the same range bracket. Only build the label and
	-- touch the marker when something it shows has changed (or it was hidden, or a setting changed).
	local same = prev and not prev.inCombat and prev.drawn == drawn and prev.marker == m
		and prev.state == cls and prev.radius == info.radius and prev.lowerBound == info.lowerBound
		and prev.source == info.source and prev.minRange == minRange and prev.maxRange == maxRange
		and prev.stealthed == stealthed
	if m and not (same and m:IsShown() and not m.threat) then
		-- While you Prowl, mobs notice you much later than this radius: fade the marker to say so.
		Show(m, cls, A.Label(info, minRange, maxRange, cfg), stealthed)
		m.threat = nil
	end

	if cfg.sound and not playerInCombat and not stealthed and prev and now - lastSound >= SOUND_THROTTLE then
		local was = A.SEVERITY[prev.state or "unknown"]
		if A.SEVERITY[cls] >= A.SEVERITY.edge and was < A.SEVERITY.edge then
			PlaySound(SOUNDKIT.RAID_WARNING)
			lastSound = now
		end
	end

	if not prev then
		prev = {}
		state[unit] = prev
	end
	prev.inCombat = false
	prev.radius = info.radius
	prev.lowerBound = info.lowerBound
	prev.auraModifier = info.auraModifier
	prev.source = info.source
	prev.minRange = minRange
	prev.maxRange = maxRange
	prev.state = cls
	prev.playerInCombat = playerInCombat
	prev.stealthed = stealthed
	prev.marker = m
	prev.drawn = drawn
end

function module.Tick()
	if not module.enabled then
		return
	end
	local now, playerInCombat = GetTime(), PlayerInCombat()
	local stealthed = ns.SafeReadable(IsStealthed) and true or false
	for unit in pairs(unitMarker) do
		module.UpdateUnit(unit, now, playerInCombat, stealthed)
	end
end

-- Picks up plates that already exist (after /reload or turning the part on).
local function SeedPlates()
	for i = 1, MAX_PLATES do
		local unit = "nameplate" .. i
		local exists = ns.SafeReadable(UnitExists, unit)
		if exists then
			MarkerFor(unit)
		end
	end
end

local function HideAll()
	for _, m in pairs(markers) do
		m:Hide()
	end
end

function module:Init()
	A.rangeCheck = LibStub and LibStub("LibRangeCheck-3.0", true) or nil
	if not A.rangeCheck then
		ns.Print(ns.L["Aggro radius: LibRangeCheck-3.0 didn't load, so distances are unavailable."])
	end
	A.Rebuild()
end

function module:Enable()
	if ticker then
		ticker:Cancel()
	end
	SeedPlates()
	ticker = C_Timer.NewTicker(TICK, module.Tick)
	module.Tick()
end

function module:Disable()
	if ticker then
		ticker:Cancel()
		ticker = nil
	end
	HideAll()
	wipe(state)
end

function module:Refresh()
	local scale = Config().scale or 1
	for _, m in pairs(markers) do
		m:SetScale(scale)
	end
	drawn = drawn + 1 -- the label or margin setting may have changed
	module.Tick()
end

ns.On("NAME_PLATE_UNIT_ADDED", function(_, unit)
	if not IsPlateUnit(unit) then
		return -- the settings preview fires this with a fake token
	end
	unitMarker[unit] = nil -- the token may now belong to a different plate
	state[unit] = nil
	memo[unit] = nil -- and to a different mob
	if module.enabled and MarkerFor(unit) then
		module.UpdateUnit(unit, GetTime(), PlayerInCombat(), ns.SafeReadable(IsStealthed) and true or false)
	end
end)

ns.On("NAME_PLATE_UNIT_REMOVED", function(_, unit)
	if IsPlateUnit(unit) then
		HideUnit(unit)
		unitMarker[unit] = nil
		state[unit] = nil
		memo[unit] = nil
	end
end)

-- You may have just Soothed something: read the plates' Soothe auras again on the next pass.
ns.OnUnit("UNIT_SPELLCAST_SUCCEEDED", "player", function()
	for _, unitMemo in pairs(memo) do
		unitMemo.modifierAt = nil
	end
end)

ns.OnUnit("UNIT_SPELLCAST_SENT", "player", function()
	A.NoteAction()
end)

ns.On("PLAYER_ENTER_COMBAT", function() -- auto-attack switched on
	A.NoteAction()
end)
