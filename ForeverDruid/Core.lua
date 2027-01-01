-- ForeverDruid core: namespace, events, profiles, movable anchors, shared visibility and
-- secret-value helpers.
--
-- WoW Forever runs Midnight's addon rules. The probe (v0.1.0, client 1.60.1.70790) showed the
-- player's mana, rage and energy are secret even out of combat; maximums and combo points are
-- readable; auras turn secret in combat. Addon code may pass secrets straight to widgets
-- (StatusBar:SetValue, FontString:SetFormattedText, Texture:SetTexture,
-- Cooldown:SetCooldownFromExpirationTime) but must not compare them, do arithmetic on them or test
-- them. Every module goes through ns.IsSecret / ns.Readable before using a value with Lua operators.

local ADDON, ns = ...
ForeverDruid = ns -- for /dump and debugging

local L = ns.L

---------------------------------------------------------------------------
-- Forever and druids only
---------------------------------------------------------------------------

-- Forever Druid is written against one client (WoW Forever) and one class. Anywhere else nothing
-- loads: every file after this one returns on its first line, so no frames, events or timers
-- exist. Only the names the client calls from outside (key bindings, the addon compartment, /fd)
-- stay defined, so pressing a bound key on another character does nothing instead of erroring.
-- A class the client can't name yet counts as "maybe a druid"; PLAYER_LOGIN checks again.
local function PlayerClass()
	local _, classFile = UnitClass("player")
	return classFile
end
local classAtLoad = PlayerClass()
ns.supported = WOW_PROJECT_ID == WOW_PROJECT_CAMELOT and (classAtLoad == nil or classAtLoad == "DRUID")

if not ns.supported then
	local function Quiet() end
	local function Explain()
		print("|cffff7d0aForever Druid|r: " .. L["only runs on a druid on WoW Forever; nothing is loaded on this character."])
	end
	ForeverDruid_ToggleUnlock, ForeverDruid_OpenQuickMenu, ForeverDruid_OpenOptions = Quiet, Quiet, Quiet
	ForeverDruid_OnAddonCompartmentClick = Explain
	ForeverDruid_OnAddonCompartmentEnter, ForeverDruid_OnAddonCompartmentLeave = Quiet, Quiet
	BINDING_HEADER_FOREVERDRUID = "Forever Druid"
	BINDING_NAME_FOREVERDRUID_UNLOCK = L["Unlock / lock the HUD"]
	BINDING_NAME_FOREVERDRUID_MENU = L["Minimap menu"]
	BINDING_NAME_FOREVERDRUID_OPTIONS = L["All settings"]
	SLASH_FOREVERDRUID1, SLASH_FOREVERDRUID2 = "/fd", "/foreverdruid"
	SlashCmdList.FOREVERDRUID = Explain
	return
end

ns.name = ADDON
-- The name players see. The folder, saved variables and frame names stay "ForeverDruid": renaming
-- them would lose everyone's settings and macros.
ns.DISPLAY_NAME = "Forever Druid"
ns.VERSION = C_AddOns.GetAddOnMetadata(ADDON, "Version") or "dev"
ns.modules = {}
ns.moduleOrder = {}
ns.anchors = {}

---------------------------------------------------------------------------
-- Output
---------------------------------------------------------------------------

local PREFIX = "|cffff7d0a" .. ns.DISPLAY_NAME .. "|r:"

function ns.Print(...)
	print(PREFIX, ...)
end

function ns.ReportError(err)
	local handler = geterrorhandler and geterrorhandler()
	if handler then
		handler(err)
	else
		ns.Print("error:", tostring(err))
	end
end

---------------------------------------------------------------------------
-- Secret values
---------------------------------------------------------------------------

local issecretvalue = issecretvalue

-- True when v is a secret value. Safe on any input.
function ns.IsSecret(v)
	return issecretvalue(v) and true or false
end

-- Returns v only when Lua may operate on it; nil for secrets.
function ns.Readable(v)
	if ns.IsSecret(v) then
		return nil
	end
	return v
end

-- Calls a C_Secrets predicate if the client has it. Returns true/false, or nil when unknown.
function ns.SecretPredicate(name, ...)
	local api = _G.C_Secrets
	local fn = api and api[name]
	if not fn then
		return nil
	end
	local ok, result = pcall(fn, ...)
	if not ok or ns.IsSecret(result) then
		return nil
	end
	return result and true or false
end

-- Combat state. PLAYER_REGEN_DISABLED fires just before InCombatLockdown() turns true, so anything
-- deciding "are we fighting?" from inside that event must use this instead.
ns.inCombat = false
function ns.InCombat()
	return ns.inCombat or InCombatLockdown()
end

-- Calls fn safely; returns the first result only when the call worked and the result is readable.
function ns.SafeReadable(fn, ...)
	local ok, result = pcall(fn, ...)
	if not ok then
		return nil
	end
	return ns.Readable(result)
end

-- A linear curve through the given x, y pairs. The client evaluates a hidden percentage against
-- it (UnitPowerPercent, UnitHealthPercent) and hands back a still-hidden result that a widget can
-- take, which is how every "show this below X%" feature works. nil if the client won't make one.
function ns.Curve(...)
	local ok, curve = pcall(C_CurveUtil.CreateCurve)
	if not ok or not curve then
		return nil
	end
	curve:SetType(Enum.LuaCurveType.Linear)
	for i = 1, select("#", ...), 2 do
		local x, y = select(i, ...)
		curve:AddPoint(x, y)
	end
	return curve
end

---------------------------------------------------------------------------
-- Events and internal callbacks
---------------------------------------------------------------------------

local dispatcher = CreateFrame("Frame")
local listeners = {}
local callbacks = {}

local function Dispatch(list, name, ...)
	for i = 1, #list do
		local ok, err = pcall(list[i], name, ...)
		if not ok then
			ns.ReportError(err)
		end
	end
end

dispatcher:SetScript("OnEvent", function(_, event, ...)
	local list = listeners[event]
	if list then
		Dispatch(list, event, ...)
	end
end)

-- Subscribe to a game event. Unknown events (not present on this client) are ignored quietly.
function ns.On(event, fn)
	local list = listeners[event]
	if not list then
		local ok = pcall(dispatcher.RegisterEvent, dispatcher, event)
		if not ok then
			return false
		end
		list = {}
		listeners[event] = list
	end
	list[#list + 1] = fn
	return true
end

-- Subscribe to a unit event for one unit, filtered by the client (no unit-token comparisons in Lua).
local unitFrames = {}
function ns.OnUnit(event, unit, fn)
	local key = event .. "|" .. unit
	local frame = unitFrames[key]
	if not frame then
		frame = CreateFrame("Frame")
		local ok = pcall(frame.RegisterUnitEvent, frame, event, unit)
		if not ok then
			return false
		end
		frame.fdList = {}
		frame:SetScript("OnEvent", function(self, ev, ...)
			Dispatch(self.fdList, ev, ...)
		end)
		unitFrames[key] = frame
	end
	frame.fdList[#frame.fdList + 1] = fn
	return true
end

-- Internal messages between modules (e.g. "FD_ROLE_CHANGED").
function ns.Listen(message, fn)
	local list = callbacks[message]
	if not list then
		list = {}
		callbacks[message] = list
	end
	list[#list + 1] = fn
end

function ns.Fire(message, ...)
	local list = callbacks[message]
	if list then
		Dispatch(list, message, ...)
	end
end

-- Run fn once after `delay` even if requested many times (coalesces bursts of events).
local pending = {}
function ns.Debounce(key, delay, fn)
	if pending[key] then
		return
	end
	pending[key] = true
	C_Timer.After(delay or 0, function()
		pending[key] = nil
		local ok, err = pcall(fn)
		if not ok then
			ns.ReportError(err)
		end
	end)
end

---------------------------------------------------------------------------
-- Profiles
---------------------------------------------------------------------------

ns.defaults = {
	unlocked = false,
	positions = {},
	-- The combat HUD stacks itself into one column; `detached` pieces keep their own position.
	layout = { stack = true, gap = 4, detached = {} },
	minimap = { hide = false, angle = 200 }, -- degrees round the ring, 0 = right
	style = { icons = "minimal" },
	-- changesOnly: when comparing with an equipped item, leave out the lines that are the same on both.
	tooltips = { enabled = true, compare = true, changesOnly = true },
	gear = {
		profile = "classic", offset = 3, scores = true, loot = false, record = false, equalEnchants = false, warnings = true,
		offspec = "none", details = "SHIFT", secondary = "ALT", raw = false, summary = true, effectiveHealth = true,
	},
	preview = true, -- sample icons while unlocked
	-- enabled[key] = true/false (unset follows the macro's default). place = where FD macros go,
	-- "account" (the 120 general slots, seen by every character) or "character" (this character's
	-- 30); places[key] overrides it for one macro.
	macros = { manage = false, enabled = {}, place = "account", places = {} },
	ranks = { auto = true, keep = {} },
	role = "auto", -- caster-form role: auto (from talents), healer, balance or feral
	restock = { enabled = false, seeds = 5, thornroot = 10 }, -- buys reagents at vendors when on -- keep[lower-case spell name] = true: leave its rank alone
	grid = false, -- alignment grid while unlocked
	scale = 1.0,
	fadeOutOfCombat = 1.0, -- alpha of the combat HUD when out of combat
	wakeOnTarget = true, -- fully visible with an enemy targeted or while prowling, before the fight starts
	hideWhenMounted = true,
	editMode = false, -- unlock the HUD while the game's Edit Mode is open
	useCooldownManager = false, -- hide our cooldown and buff rows while the game's Cooldown Manager is on
	modules = {
		manabar = {
			enabled = true, scale = 1, width = 160, height = 10,
			alwaysShow = false, text = "value", colorByLevel = true, shiftMarker = true, smooth = true,
			-- Two bars, switched on separately: hud = in the HUD column, attach = under the player
			-- frame's power bar (attachHeight tall, nudged attachOffset pixels up or down).
			-- attachBlend = sit in the slot of the player frame's own second-power-bar art.
			hud = true, attach = true, attachBlend = true, attachHeight = 9, attachOffset = 0,
		},
		powerbar = { enabled = true, scale = 1, width = 160, height = 12, text = true, smooth = true },
		fsr = { enabled = true, scale = 1, width = 160, height = 4, casterOnly = false },
		cooldowns = {
			enabled = true, scale = 1, size = 30, spacing = 4,
			hideOutOfCombat = false, showNumbers = true, tooltips = false, racials = true,
			pulse = true, usableTint = true, rangeTint = true,
			extra = {},
		},
		buffs = { enabled = true, scale = 1, size = 28, spacing = 4 },
		targetauras = { enabled = true, scale = 1, size = 26, spacing = 3, max = 8, warnMissing = true,
			letItBleed = true, bleedThreshold = 0.2 },
		alerts = { enabled = true, scale = 1, size = 40, procs = true, threat = true, threatSolo = false, sound = false,
			growl = true },
		powershift = { enabled = true, scale = 1, size = 10, pips = true, cue = true, energyBelow = 0.25, rageBelow = 0.1 },
		party = { enabled = true, scale = 1, size = 20, width = 200, includeSelf = true, healerOnly = false,
			rebirthHint = true, innervateHint = true },
		-- Estimated aggro radius on enemy nameplates; margin = yards outside it that count as close.
		-- threat = once a mob is fighting, show your threat on it in the same spot (in a group, or solo
		-- too with threatSolo).
		aggroradius = { enabled = true, scale = 1, showText = true, showDistance = false, includeNeutral = false,
			sound = false, margin = 10, threat = true, threatSolo = false },
		-- What your DoTs still have to deal, on the target's health bar, and a skull when that kills it.
		killmarker = { enabled = false, scale = 1, marker = true, icon = true },
		reminders = {
			enabled = true, scale = 1, size = 30, clickToCast = true,
			markOfTheWild = true, thorns = false, thornsInBear = true, omenOfClarity = true, partyBuffs = false,
			expiring = 2, -- minutes left at which a buff counts as missing; 0 = only once it's gone
			reagents = true, reagentThreshold = 2, attuned = true, trainer = true, formQuests = true, talents = true,
		},
	},
	probe = { auto = true },
}

-- Settings of parts that were removed because Forever can't support them: the energy tick (Forever's
-- energy refills continuously, there are no ticks) and Next ability (Forever doesn't offer
-- Blizzard's rotation helper). Dropped from saved profiles so they don't linger.
local RETIRED_PARTS = { "energytick", "nextability" }

local function PruneRetired(profile)
	for _, key in ipairs(RETIRED_PARTS) do
		if type(profile.modules) == "table" then
			profile.modules[key] = nil
		end
		if type(profile.positions) == "table" then
			profile.positions[key] = nil
		end
		if type(profile.layout) == "table" and type(profile.layout.detached) == "table" then
			profile.layout.detached[key] = nil
		end
	end
	local modules = type(profile.modules) == "table" and profile.modules or {}
	if type(modules.powerbar) == "table" then
		modules.powerbar.tickSpark = nil
	end
	if type(modules.powershift) == "table" then
		modules.powershift.tickWindow = nil
	end
	return profile
end
ns.PruneRetired = PruneRetired

local function CopyDefaults(target, defaults)
	for key, value in pairs(defaults) do
		if type(value) == "table" then
			if type(target[key]) ~= "table" then
				target[key] = {}
			end
			CopyDefaults(target[key], value)
		elseif target[key] == nil then
			target[key] = value
		end
	end
	return target
end

local function DeepCopy(value)
	if type(value) ~= "table" then
		return value
	end
	local out = {}
	for k, v in pairs(value) do
		out[k] = DeepCopy(v)
	end
	return out
end

-- "Name - Realm". Blizzard has said Forever's realm name APIs will return "" (1.60.1 live update 2,
-- "coming soon"), which would rekey every character and drop its profile choice, so a blank realm
-- falls back to the one key already saved for this name.
local function CharacterKey(chars)
	local name = ns.SafeReadable(UnitName, "player") or "?"
	local realm = ns.SafeReadable(GetRealmName)
	if type(realm) == "string" and realm ~= "" then
		return name .. " - " .. realm
	end
	local blank = name .. " - " .. (realm == nil and "?" or "")
	if chars[blank] then
		return blank
	end
	local prefix, found = name .. " - ", nil
	for key in pairs(chars) do
		if type(key) == "string" and #key > #prefix and key:sub(1, #prefix) == prefix then
			if found then
				return blank -- the same name on two realms: can't tell them apart
			end
			found = key
		end
	end
	return found or blank
end

function ns.ModuleConfig(key)
	return ns.db.modules[key]
end

function ns.ProfileNames()
	local names = {}
	for name in pairs(ns.global.profiles) do
		names[#names + 1] = name
	end
	table.sort(names)
	return names
end

-- Point ns.db at the stored profile and bring everything on screen in line with it.
local function RebindProfile()
	ns.db = CopyDefaults(PruneRetired(ns.global.profiles[ns.profileName]), ns.defaults)
	ns.db.unlocked = false
	ns.ApplyProfile()
end

-- Changing profile re-places frames that hold secure buttons, so it has to wait for a fight to end.
local function RefuseInCombat()
	if InCombatLockdown() then
		ns.Print(L["profiles can't be changed during combat"])
		return true
	end
	return false
end

-- Switches this character to a profile, making it if it doesn't exist (as a copy of `from`, or with
-- the defaults). Takes effect at once. Returns false in combat.
function ns.UseProfile(name, from)
	if RefuseInCombat() then
		return false
	end
	if not ns.global.profiles[name] then
		ns.global.profiles[name] = from and DeepCopy(ns.global.profiles[from]) or {}
	end
	ns.SetUnlocked(false)
	ns.global.chars[ns.charKey] = name
	ns.profileName = name
	RebindProfile()
	return true
end

function ns.CopyProfileFrom(name)
	local source = ns.global.profiles[name]
	if not source or name == ns.profileName or RefuseInCombat() then
		return false
	end
	ns.global.profiles[ns.profileName] = DeepCopy(source)
	RebindProfile()
	return true
end

function ns.ResetProfile()
	if RefuseInCombat() then
		return false
	end
	ns.global.profiles[ns.profileName] = {}
	RebindProfile()
	return true
end

function ns.DeleteProfile(name)
	if name == ns.profileName or not ns.global.profiles[name] then
		return false
	end
	ns.global.profiles[name] = nil
	for char, profile in pairs(ns.global.chars) do
		if profile == name then
			ns.global.chars[char] = "Default"
		end
	end
	return true
end

local function InitDatabase()
	local global = type(ForeverDruidDB) == "table" and ForeverDruidDB or {}
	ForeverDruidDB = global
	global.profiles = global.profiles or {}
	global.chars = global.chars or {}

	ns.charKey = CharacterKey(global.chars)
	local profileName = global.chars[ns.charKey] or "Default"
	if not global.profiles[profileName] then
		-- v0.1.0 kept settings per character; carry them over into the first profile created.
		local legacy = type(ForeverDruidCharDB) == "table" and next(ForeverDruidCharDB) and ForeverDruidCharDB
		global.profiles[profileName] = legacy and DeepCopy(legacy) or {}
	end
	ForeverDruidCharDB = nil
	global.chars[ns.charKey] = profileName

	ns.global = global
	ns.profileName = profileName
	for _, profile in pairs(global.profiles) do
		if type(profile) == "table" then
			PruneRetired(profile)
		end
	end
	ns.db = CopyDefaults(global.profiles[profileName], ns.defaults)
end

---------------------------------------------------------------------------
-- Root frame: shared visibility (mounted, dead, vehicles) and out-of-combat fading
---------------------------------------------------------------------------

local root = CreateFrame("Frame", "ForeverDruidRoot", UIParent)
root:SetAllPoints(UIParent)
ns.root = root

local function SafeBool(fn, ...)
	local value = ns.SafeReadable(fn, ...)
	return value and true or false
end

-- About to fight: an enemy targeted, or prowling.
local function Alert()
	if not ns.db.wakeOnTarget then
		return false
	end
	return SafeBool(IsStealthed) or (SafeBool(UnitExists, "target") and SafeBool(UnitCanAttack, "player", "target")
		and not SafeBool(UnitIsDead, "target"))
end

-- The HUD appears at once when it's needed and eases out when it isn't.
local FADE_SECONDS = 0.5
local fader = CreateFrame("Frame")
local hudAlpha, fadeTarget = 1, 1

local function SetHudAlpha(alpha)
	hudAlpha = alpha
	for _, anchor in pairs(ns.anchors) do
		if anchor.fdFade then
			anchor:SetAlpha(alpha)
		end
	end
end

local function FadeStep(_, elapsed)
	SetHudAlpha(math.max(fadeTarget, hudAlpha - elapsed / FADE_SECONDS))
	if hudAlpha <= fadeTarget then
		fader:SetScript("OnUpdate", nil)
	end
end

function ns.FadeTo(alpha)
	fadeTarget = alpha
	if alpha >= hudAlpha then
		fader:SetScript("OnUpdate", nil)
		SetHudAlpha(alpha) -- also when nothing changed: a part switched on just now needs it
	else
		SetHudAlpha(hudAlpha)
		fader:SetScript("OnUpdate", FadeStep)
	end
end

function ns.UpdateVisibility()
	if not ns.db then
		return
	end
	local hidden = false
	if not ns.db.unlocked then
		if ns.db.hideWhenMounted and SafeBool(IsMounted) then
			hidden = true
		elseif SafeBool(UnitIsDeadOrGhost, "player") then
			hidden = true
		elseif SafeBool(UnitInVehicle, "player") or SafeBool(UnitOnTaxi, "player") then
			hidden = true
		end
	end
	root:SetShown(not hidden)
	root:SetScale(ns.db.scale or 1)

	ns.FadeTo((ns.InCombat() or ns.db.unlocked or Alert()) and 1 or (ns.db.fadeOutOfCombat or 1))
end

local function QueueVisibility()
	ns.Debounce("visibility", 0.05, ns.UpdateVisibility)
end
for _, event in ipairs({
	"PLAYER_ENTERING_WORLD", "PLAYER_MOUNT_DISPLAY_CHANGED", "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST",
	"UNIT_ENTERED_VEHICLE", "UNIT_EXITED_VEHICLE", "PLAYER_CONTROL_LOST", "PLAYER_CONTROL_GAINED",
	"PLAYER_TARGET_CHANGED", "UPDATE_STEALTH",
}) do
	ns.On(event, QueueVisibility)
end
-- Registered before any module, so the flag is set before their handlers run.
ns.On("PLAYER_REGEN_DISABLED", function()
	ns.inCombat = true
	-- Unlocked shows sample icons, which mustn't stand in for the real ones in a fight. Lockdown
	-- hasn't started yet, so this still works.
	if ns.db and ns.db.unlocked and ns.SetUnlocked(false) then
		ns.Print(L["locked: you're in a fight"])
	end
	-- Last moment keyboard capture may change before lockdown: let every key reach the game.
	for _, anchor in pairs(ns.anchors) do
		anchor:EnableKeyboard(false)
	end
	ns.UpdateVisibility()
end)
ns.On("PLAYER_REGEN_ENABLED", function()
	ns.inCombat = false
	-- Scale changes to secure anchors made during combat were deferred; apply them now.
	ns.ApplyScales()
end)

---------------------------------------------------------------------------
-- Movable anchors
---------------------------------------------------------------------------

local function SavePosition(anchor)
	local point, _, relativePoint, x, y = anchor:GetPoint(1)
	if point then
		ns.db.positions[anchor.fdKey] = { point, relativePoint, x, y }
	end
end

local function RestorePosition(anchor)
	local saved = ns.db.positions[anchor.fdKey]
	local p = saved or anchor.fdDefault
	anchor.fdStackedOn, anchor.fdStackGap = nil, nil -- no longer chained in the stack
	anchor:ClearAllPoints()
	anchor:SetPoint(p[1], anchor.fdSecure and UIParent or root, p[2], p[3], p[4])
end

-- An invisible, draggable container. Modules parent their widgets to it.
-- options.fade: follow the out-of-combat fade setting (combat HUD elements).
-- options.secure: the anchor will hold secure (click-to-cast) buttons. It is parented to UIParent
--   instead of the shared root, because hiding a parent of a secure frame is blocked in combat.
function ns.CreateAnchor(key, width, height, defaultPoint, label, options)
	local parent = (options and options.secure) and UIParent or root
	local anchor = CreateFrame("Frame", "ForeverDruid_" .. key, parent)
	anchor.fdKey = key
	anchor.fdSecure = options and options.secure or false
	anchor.fdDefault = defaultPoint
	anchor.fdFade = options and options.fade or false
	anchor:SetSize(width, height)
	anchor:SetMovable(true)
	anchor:SetClampedToScreen(true)
	anchor:RegisterForDrag("LeftButton")
	anchor:SetScript("OnDragStart", function(self)
		if self.fdSecure and InCombatLockdown() then
			return -- moving a frame that holds secure buttons is blocked in combat
		end
		self.fdMoving = ns.BeginDrag(self)
	end)
	anchor:SetScript("OnDragStop", function(self)
		local moving = self.fdMoving or self
		self.fdMoving = nil
		moving:StopMovingOrSizing()
		SavePosition(moving)
	end)
	-- Arrow keys nudge while hovering an unlocked piece; other keys pass through to the game.
	anchor:SetScript("OnEnter", function(self)
		if ns.db.unlocked and not InCombatLockdown() then
			self:EnableKeyboard(true)
			self:SetPropagateKeyboardInput(true)
		end
		if ns.db.unlocked and ns.ShowPieceTooltip then
			ns.ShowPieceTooltip(self)
		end
	end)
	anchor:SetScript("OnLeave", function(self)
		if not InCombatLockdown() then
			self:EnableKeyboard(false)
		end
		GameTooltip:Hide()
	end)
	-- Right-click while unlocked: this piece's own menu (settings, hide, column, reset).
	anchor:SetScript("OnMouseUp", function(self, button)
		if button == "RightButton" and ns.db.unlocked and ns.OpenPieceMenu then
			ns.OpenPieceMenu(self)
		end
	end)
	anchor:SetScript("OnKeyDown", function(self, pressed)
		if InCombatLockdown() then
			return
		end
		-- Pass the key on unless it's an arrow we used, even if nudging fails.
		self:SetPropagateKeyboardInput(true)
		local ok, handled = pcall(ns.Nudge, self, pressed, IsShiftKeyDown())
		if ok and handled then
			self:SetPropagateKeyboardInput(false)
		end
	end)

	local overlay = anchor:CreateTexture(nil, "OVERLAY")
	overlay:SetAllPoints()
	overlay:SetColorTexture(0.2, 0.8, 0.3, 0.35)
	anchor.fdOverlay = overlay

	local text = anchor:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	text:SetPoint("BOTTOM", anchor, "TOP", 0, 2)
	text:SetText(label or key)
	anchor.fdLabel = text

	ns.anchors[key] = anchor
	ns.ApplyAnchorScale(anchor)
	RestorePosition(anchor)
	ns.ApplyLockState(anchor)
	ns.WatchStackAnchor(anchor)
	return anchor
end

function ns.ApplyLockState(anchor)
	local unlocked = ns.db.unlocked
	if not unlocked and not InCombatLockdown() then
		anchor:EnableKeyboard(false) -- OnLeave may never fire once the mouse is turned off
	end
	anchor:EnableMouse(unlocked)
	anchor.fdOverlay:SetShown(unlocked)
	anchor.fdLabel:SetShown(unlocked)
end

-- Moving or re-enabling mouse on frames that hold secure buttons is blocked in combat.
function ns.SetUnlocked(unlocked)
	if InCombatLockdown() then
		ns.Print(L["can't unlock or lock during combat"])
		return false
	end
	ns.db.unlocked = unlocked and true or false
	for _, anchor in pairs(ns.anchors) do
		ns.ApplyLockState(anchor)
	end
	ns.LayoutStack() -- spacing grows while unlocked so each piece's name fits above it
	ns.UpdateGrid()
	ns.UpdateVisibility()
	ns.Fire("FD_LOCK_CHANGED", ns.db.unlocked)
	return true
end

function ns.ResetPositions()
	if InCombatLockdown() then
		ns.Print(L["can't move frames during combat"])
		return false
	end
	ns.db.positions = {}
	ns.db.layout.detached = {}
	for _, anchor in pairs(ns.anchors) do
		RestorePosition(anchor)
	end
	ns.ApplyLayout()
	return true
end

---------------------------------------------------------------------------
-- Automatic stack
--
-- The combat HUD pieces form one centred column under the character. A piece that is hidden
-- (combo points in Bear Form, the mana bar in caster form, a disabled module) takes no room, so
-- the column closes up instead of leaving a gap, and resizing a piece pushes the ones below it
-- down instead of overlapping them. Dragging any stacked piece moves the whole column;
-- shift-dragging pulls that piece out to a spot of its own.
---------------------------------------------------------------------------

-- Top to bottom. "My effects on target" keeps its row with or without a target, so it goes first
-- and the bars below it don't jump when a DoT lands. Reminders hold secure (click-to-cast)
-- buttons, which may not follow a frame that moves in combat, so they keep their own position.
ns.STACK_ORDER = { "targetauras", "powerbar", "manabar", "fsr", "powershift", "cooldowns", "buffs" }
local STACKABLE = {}
for _, key in ipairs(ns.STACK_ORDER) do
	STACKABLE[key] = true
end
local LABEL_ROOM = 12

-- The column hangs from this invisible point; its position is what gets saved.
local stackHead = CreateFrame("Frame", "ForeverDruid_Stack", root)
stackHead:SetSize(1, 1)
stackHead:SetMovable(true)
stackHead:SetClampedToScreen(true)
stackHead.fdKey = "stack"
stackHead.fdDefault = { "CENTER", "CENTER", 0, -125 }
ns.stackHead = stackHead

function ns.IsStackable(key)
	return STACKABLE[key] or false
end

function ns.IsStacked(anchor)
	if not (ns.db and ns.db.layout.stack and STACKABLE[anchor.fdKey]) then
		return false
	end
	return not ns.db.layout.detached[anchor.fdKey]
end

local laying = false
local function Layout()
	local gap = (ns.db.layout.gap or 4) + (ns.db.unlocked and LABEL_ROOM or 0)
	local previous
	for _, key in ipairs(ns.STACK_ORDER) do
		local anchor = ns.anchors[key]
		if anchor and ns.IsStacked(anchor) and anchor:IsShown() then
			local parent = previous or stackHead
			-- Buffs and target auras refresh several times a second; only re-anchor on a change.
			if anchor.fdStackedOn ~= parent or anchor.fdStackGap ~= gap then
				anchor:ClearAllPoints()
				if previous then
					anchor:SetPoint("TOP", previous, "BOTTOM", 0, -gap)
				else
					anchor:SetPoint("TOP", stackHead, "CENTER", 0, 0)
				end
				anchor.fdStackedOn, anchor.fdStackGap = parent, gap
			end
			previous = anchor
		end
	end
end

-- Re-chains the visible stacked pieces. Cheap, and only touches insecure frames, so it is safe
-- in combat. Sizes need no handling: each piece hangs from the bottom of the one above it.
function ns.LayoutStack()
	if not ns.db or laying then
		return
	end
	laying = true
	local ok, err = pcall(Layout)
	laying = false
	if not ok then
		ns.ReportError(err)
	end
end

-- After the stack setting or a piece's "part of the stack" option changes: pieces that left the
-- stack go back to their own saved (or default) spot, the rest re-chain.
function ns.ApplyLayout()
	if not ns.db then
		return
	end
	RestorePosition(stackHead)
	for key in pairs(STACKABLE) do
		local anchor = ns.anchors[key]
		if anchor and not ns.IsStacked(anchor) then
			RestorePosition(anchor)
		end
	end
	ns.LayoutStack()
end

-- Every show/hide of a stacked piece re-chains the column, wherever it comes from.
function ns.WatchStackAnchor(anchor)
	if not STACKABLE[anchor.fdKey] then
		return
	end
	if not stackHead.fdPlaced then
		stackHead.fdPlaced = true
		RestorePosition(stackHead)
	end
	for _, method in ipairs({ "Show", "Hide", "SetShown" }) do
		hooksecurefunc(anchor, method, ns.LayoutStack)
	end
	ns.LayoutStack()
end

-- Picks what a drag moves: the whole column, or (shift-drag) this piece on its own.
function ns.BeginDrag(anchor)
	if not ns.IsStacked(anchor) then
		anchor:StartMoving()
		return anchor
	end
	if IsShiftKeyDown() then
		-- Start moving first so the piece keeps its place on screen as it leaves the column.
		anchor:StartMoving()
		anchor.fdStackedOn, anchor.fdStackGap = nil, nil
		ns.db.layout.detached[anchor.fdKey] = true
		ns.LayoutStack()
		ns.Print(L["moved out of the stack; tick \"Part of the stack\" in /fd config to put it back"])
		return anchor
	end
	stackHead:StartMoving()
	return stackHead
end

-- Stacked pieces are all insecure frames, so these work in combat too.
function ns.SetStackEnabled(enabled)
	ns.db.layout.stack = enabled and true or false
	ns.ApplyLayout()
	return true
end

function ns.SetStacked(key, stacked)
	ns.db.layout.detached[key] = (not stacked) or nil
	ns.ApplyLayout()
	return true
end

-- One piece back to its default place (and back in the column if it's a column piece).
function ns.ResetPiece(key)
	if InCombatLockdown() then
		ns.Print(L["can't move frames during combat"])
		return false
	end
	ns.db.positions[key] = nil
	ns.db.layout.detached[key] = nil
	local anchor = ns.anchors[key]
	if anchor then
		RestorePosition(anchor)
	end
	ns.ApplyLayout()
	return true
end

local NUDGE = { UP = { 0, 1 }, DOWN = { 0, -1 }, LEFT = { -1, 0 }, RIGHT = { 1, 0 } }

-- Moves what a drag would move (the stack's head for a stacked piece) by 1px, or 10 with Shift.
-- Returns true when the key was an arrow.
function ns.Nudge(anchor, key, big)
	local dir = NUDGE[key]
	if not dir or not ns.db.unlocked then
		return false
	end
	local target = ns.IsStacked(anchor) and ns.stackHead or anchor
	local point, relativeTo, relativePoint, x, y = target:GetPoint(1)
	if not point then
		return true
	end
	local step = big and 10 or 1
	target:ClearAllPoints()
	target:SetPoint(point, relativeTo, relativePoint, (x or 0) + dir[1] * step, (y or 0) + dir[2] * step)
	SavePosition(target)
	return true
end

---------------------------------------------------------------------------
-- Alignment grid while unlocked
---------------------------------------------------------------------------

local grid
local GRID_STEP = 32

local function BuildGrid()
	grid = CreateFrame("Frame", "ForeverDruidGrid", UIParent)
	grid:SetAllPoints(UIParent)
	grid:SetFrameStrata("BACKGROUND")
	grid.lines = {}
	local function Line(vertical, offset, centre)
		local tex = grid:CreateTexture(nil, "BACKGROUND")
		if centre then
			tex:SetColorTexture(1, 0.3, 0.1, 0.55)
		else
			tex:SetColorTexture(1, 1, 1, 0.12)
		end
		if vertical then
			tex:SetWidth(1)
			tex:SetPoint("TOP", grid, "TOP", offset, 0)
			tex:SetPoint("BOTTOM", grid, "BOTTOM", offset, 0)
		else
			tex:SetHeight(1)
			tex:SetPoint("LEFT", grid, "LEFT", 0, offset)
			tex:SetPoint("RIGHT", grid, "RIGHT", 0, offset)
		end
		grid.lines[#grid.lines + 1] = tex
	end
	local w = (tonumber(UIParent:GetWidth()) or 1920) / 2
	local h = (tonumber(UIParent:GetHeight()) or 1080) / 2
	for x = 0, w, GRID_STEP do
		Line(true, x, x == 0)
		if x > 0 then
			Line(true, -x)
		end
	end
	for y = 0, h, GRID_STEP do
		Line(false, y, y == 0)
		if y > 0 then
			Line(false, -y)
		end
	end
end

function ns.UpdateGrid()
	local show = ns.db and ns.db.unlocked and ns.db.grid
	if show and not grid then
		BuildGrid()
	end
	if grid then
		grid:SetShown(show and true or false)
	end
end

-- Secure anchors sit outside the root, so they take the global scale themselves.
function ns.ApplyAnchorScale(anchor)
	if anchor.fdSecure and InCombatLockdown() then
		return
	end
	local cfg = ns.db.modules[anchor.fdKey]
	local scale = cfg and cfg.scale or 1
	if anchor.fdSecure then
		scale = scale * (ns.db.scale or 1)
	end
	anchor:SetScale(scale)
end

function ns.ApplyScales()
	for _, anchor in pairs(ns.anchors) do
		ns.ApplyAnchorScale(anchor)
	end
	ns.UpdateVisibility()
end

---------------------------------------------------------------------------
-- Modules
---------------------------------------------------------------------------

-- A module is a table with optional :Init() (once), :Enable(), :Disable() and :Refresh().
function ns.RegisterModule(key, module)
	module.key = key
	ns.modules[key] = module
	ns.moduleOrder[#ns.moduleOrder + 1] = key
	return module
end

local function SafeCall(module, method)
	local fn = module[method]
	if fn then
		local ok, err = pcall(fn, module)
		if not ok then
			ns.ReportError(err)
		end
	end
end

-- The game's Cooldown Manager (Blizzard_CooldownViewer) shows cooldowns and tracked buffs itself.
-- With "useCooldownManager" on, these rows step aside while it's enabled, and come back when it
-- isn't. Your own on/off setting for each row is left as it was.
local HANDED_OFF = { cooldowns = true, buffs = true }

function ns.CooldownManagerOn()
	local ok, available = pcall(C_CooldownViewer.IsCooldownViewerAvailable)
	if not ok or ns.IsSecret(available) or available ~= true then
		return false
	end
	return ns.SafeReadable(C_CVar.GetCVarBool, "cooldownViewerEnabled") == true
end

function ns.HandedOff(key)
	return HANDED_OFF[key] == true and ns.db.useCooldownManager == true and ns.CooldownManagerOn()
end

-- Starts or stops a module without touching its saved setting.
local function SetRunning(module, on)
	if on then
		if module.enabled then
			return
		end
		if not module.initialized then
			module.initialized = true
			SafeCall(module, "Init")
		end
		module.enabled = true
		SafeCall(module, "Enable")
		if ns.UpdateVisibility then
			ns.UpdateVisibility() -- apply the out-of-combat fade to the new anchor
		end
	elseif module.enabled then
		module.enabled = false
		SafeCall(module, "Disable")
	end
end

function ns.SetModuleEnabled(key, enabled)
	local module = ns.modules[key]
	if not module then
		return false
	end
	ns.db.modules[key].enabled = enabled and true or false
	SetRunning(module, enabled and not ns.HandedOff(key))
	return true
end

-- Re-checks the rows the Cooldown Manager can stand in for (the setting or the game's changed).
function ns.ApplyHandOff()
	for key in pairs(HANDED_OFF) do
		local module, cfg = ns.modules[key], ns.db.modules[key]
		if module and cfg then
			SetRunning(module, cfg.enabled and not ns.HandedOff(key))
		end
	end
	ns.LayoutStack()
end
ns.On("CVAR_UPDATE", function()
	if ns.db and ns.db.useCooldownManager then
		ns.Debounce("handoff", 0.2, ns.ApplyHandOff)
	end
end)

-- With "editMode" on, opening the game's Edit Mode unlocks the HUD so it can be placed alongside
-- everything else, and closing it locks the HUD again (only if Edit Mode was what unlocked it).
local unlockedByEditMode = false
EventRegistry:RegisterCallback("EditMode.Enter", function()
	if ns.db and ns.db.editMode and not ns.db.unlocked and not InCombatLockdown() then
		unlockedByEditMode = ns.SetUnlocked(true)
	end
end, ns)
EventRegistry:RegisterCallback("EditMode.Exit", function()
	if unlockedByEditMode then
		unlockedByEditMode = false
		if ns.db.unlocked and not InCombatLockdown() then
			ns.SetUnlocked(false)
		end
	end
end, ns)

-- Brings everything in line with ns.db after the profile behind it changed. Out of combat only.
function ns.ApplyProfile()
	for _, anchor in pairs(ns.anchors) do
		ns.ApplyAnchorScale(anchor)
		RestorePosition(anchor)
		ns.ApplyLockState(anchor)
	end
	ns.ApplyLayout()
	for _, key in ipairs(ns.moduleOrder) do
		SetRunning(ns.modules[key], ns.db.modules[key].enabled and not ns.HandedOff(key))
	end
	ns.UpdateRole()
	ns.RefreshModules()
	ns.RestyleAll()
	ns.UpdateGrid()
	ns.UpdateVisibility()
	ns.SetMinimapButtonShown(not ns.db.minimap.hide)
	ns.Fire("FD_LOCK_CHANGED", ns.db.unlocked)
	ns.Fire("FD_PROFILE_CHANGED", ns.profileName)
end

-- One part's settings back to their defaults. Whether it's on, and any cooldowns you added, stay.
function ns.ResetModule(key)
	local old = ns.db.modules[key]
	local fresh = CopyDefaults({}, ns.defaults.modules[key])
	fresh.enabled, fresh.extra = old.enabled, old.extra or fresh.extra
	ns.db.modules[key] = fresh
	ns.ApplyScales()
	if ns.modules[key].enabled then
		SafeCall(ns.modules[key], "Refresh")
	end
end

function ns.RefreshModules()
	for _, key in ipairs(ns.moduleOrder) do
		local module = ns.modules[key]
		if module.enabled then
			SafeCall(module, "Refresh")
		end
	end
end

---------------------------------------------------------------------------
-- Addon compartment (the minimap addon menu)
---------------------------------------------------------------------------

-- Same actions as the minimap button (MinimapButton.lua): menu, unlock, settings.
function ForeverDruid_OnAddonCompartmentClick(_, mouseButton, menuFrame)
	if ns.LauncherClick then
		ns.LauncherClick(menuFrame, mouseButton)
	elseif ns.OpenOptions then
		ns.OpenOptions()
	end
end

function ForeverDruid_OnAddonCompartmentEnter(_, frame)
	if ns.ShowLauncherTooltip then
		ns.ShowLauncherTooltip(frame)
	end
end

function ForeverDruid_OnAddonCompartmentLeave()
	GameTooltip:Hide()
end

---------------------------------------------------------------------------
-- Startup
---------------------------------------------------------------------------

ns.On("ADDON_LOADED", function(_, name)
	if name ~= ADDON then
		return
	end
	InitDatabase()
	ns.Fire("FD_DB_READY")
end)

ns.On("PLAYER_LOGIN", function()
	if PlayerClass() ~= "DRUID" then
		return -- the class wasn't known when the files loaded, and it isn't a druid: start nothing
	end
	ns.Fire("FD_LOGIN")
	for _, key in ipairs(ns.moduleOrder) do
		if ns.db.modules[key] and ns.db.modules[key].enabled then
			ns.SetModuleEnabled(key, true)
		end
	end
	ns.UpdateVisibility()

	if ns.global.lastVersion ~= ns.VERSION then
		if ns.global.lastVersion then
			ns.Print(L["updated to"], ns.VERSION, "-", L["type /fd for commands"])
		else
			ns.Print(L["loaded. Type /fd unlock to place things, /fd for all commands."])
		end
		ns.global.lastVersion = ns.VERSION
	end
end)
