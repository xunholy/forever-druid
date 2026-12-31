-- The settings panel: one page per part of the HUD, the At a glance overview and the Macros page.
-- Slash commands are in Commands.lua.

local _, ns = ...
if not ns.supported then
	return
end
local L = ns.L

---------------------------------------------------------------------------
-- Options panel
---------------------------------------------------------------------------

local panelCategory

function ns.OpenOptions(category)
	category = category or panelCategory
	if category then
		local id = category.GetID and category:GetID() or category.ID
		if id then
			Settings.OpenToCategory(id)
			return
		end
	end
	ns.Print(L["Open Options > AddOns > Forever Druid."])
end

-- Opens a part's own settings page (falls back to the main page).
function ns.OpenModuleSettings(key)
	ns.OpenOptions(ns.moduleCategories[key] or (key == "macros" and ns.macrosCategory) or nil)
end

-- Layout helper: widgets stack top to bottom inside a scroll child. Every widget takes an
-- optional tooltip as its last argument.
local Builder = {}
Builder.__index = Builder

local function NewBuilder(content)
	return setmetatable({ content = content, y = -16, refreshers = {} }, Builder)
end

local function Tip(widget, label, text)
	if not text then
		return
	end
	widget:SetScript("OnEnter", function(self)
		if GameTooltip then
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(label, 1, 0.82, 0)
			GameTooltip:AddLine(text, 1, 1, 1, true)
			GameTooltip:Show()
		end
	end)
	widget:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)
end

function Builder:Space(amount)
	self.y = self.y - (amount or 8)
end

function Builder:Header(text)
	self:Space(10)
	local header = self.content:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	header:SetPoint("TOPLEFT", 16, self.y)
	header:SetText(text)
	self.y = self.y - 24
	local line = self.content:CreateTexture(nil, "ARTWORK")
	line:SetColorTexture(1, 0.49, 0.04, 0.5)
	line:SetPoint("TOPLEFT", 16, self.y + 4)
	line:SetSize(560, 1)
end

function Builder:Note(text)
	local note = self.content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	note:SetPoint("TOPLEFT", 20, self.y)
	note:SetWidth(540)
	note:SetJustifyH("LEFT")
	note:SetText(text)
	-- Long notes wrap; leave room for every line.
	local height = note.GetStringHeight and note:GetStringHeight()
	self.y = self.y - math.max(18, (tonumber(height) or 0) + 6)
	return note
end

function Builder:Check(label, get, set, tip)
	local check = CreateFrame("CheckButton", nil, self.content, "UICheckButtonTemplate")
	check:SetPoint("TOPLEFT", 16, self.y)
	local text = self.content:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	text:SetPoint("LEFT", check, "RIGHT", 4, 0)
	text:SetText(label)
	check:SetScript("OnClick", function(widget)
		set(widget:GetChecked() and true or false)
	end)
	Tip(check, label, tip)
	self.refreshers[#self.refreshers + 1] = function()
		check:SetChecked(get() and true or false)
	end
	self.y = self.y - 28
	return check
end

-- The slider the game's own settings use (the old OptionsSliderTemplate is in Blizzard's
-- DeprecatedTemplates.xml): steppers at each end and the value on the right.
function Builder:Slider(label, minValue, maxValue, step, get, set, tip)
	local title = self.content:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	title:SetPoint("TOPLEFT", 24, self.y - 10)
	title:SetWidth(190)
	title:SetJustifyH("LEFT")
	title:SetText(label)
	local slider = CreateFrame("Frame", nil, self.content, "MinimalSliderWithSteppersTemplate")
	slider:SetPoint("TOPLEFT", 220, self.y)
	slider:SetWidth(250)
	local function Shown(value)
		return step < 1 and ("%.2f"):format(value) or tostring(math.floor(value + 0.5))
	end
	slider:Init(minValue, minValue, maxValue, (maxValue - minValue) / step, { [MinimalSliderWithSteppersMixin.Label.Right] = Shown })
	-- SetValue from a refresh fires the same event as a drag, so only a change made by hand is saved.
	local refreshing = false
	slider:RegisterCallback(MinimalSliderWithSteppersMixin.Event.OnValueChanged, function(_, value)
		if not refreshing then
			set(value)
		end
	end, slider)
	Tip(slider, label, tip)
	self.refreshers[#self.refreshers + 1] = function()
		refreshing = true
		slider:SetValue(get())
		refreshing = false
	end
	self.y = self.y - 44
	return slider
end

function Builder:Button(label, width, onClick, tip)
	local button = CreateFrame("Button", nil, self.content, "UIPanelButtonTemplate")
	button:SetSize(width or 160, 22)
	button:SetPoint("TOPLEFT", 20, self.y)
	button:SetText(label)
	button:SetScript("OnClick", onClick)
	Tip(button, label, tip)
	self.y = self.y - 28
	return button
end

-- A choice from a short list (or a function returning one), as the game's own dropdown. display(value) names a value; without
-- it the value itself is the text.
function Builder:Cycle(label, values, get, set, tip, display)
	local title = self.content:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	title:SetPoint("TOPLEFT", 24, self.y - 6)
	title:SetWidth(190)
	title:SetJustifyH("LEFT")
	title:SetText(label)
	local dropdown = CreateFrame("DropdownButton", nil, self.content, "WowStyle1DropdownTemplate")
	dropdown:SetPoint("TOPLEFT", 220, self.y)
	dropdown:SetWidth(display and 300 or 220)
	dropdown:SetupMenu(function(_, root)
		for _, value in ipairs(type(values) == "function" and values() or values) do
			root:CreateRadio(display and display(value) or L[value], function()
				return get() == value
			end, function()
				set(value)
			end)
		end
	end)
	Tip(dropdown, label, tip)
	self.refreshers[#self.refreshers + 1] = function()
		dropdown:GenerateMenu()
	end
	self.y = self.y - 32
	return dropdown
end

function Builder:Refresh()
	for _, refresh in ipairs(self.refreshers) do
		local ok, err = pcall(refresh)
		if not ok then
			ns.ReportError(err)
		end
	end
end

local function ModuleSetter(module, field, refresh)
	return function(value)
		ns.db.modules[module][field] = value
		if refresh == "scale" then
			ns.ApplyScales()
		end
		local m = ns.modules[module]
		if m and m.enabled and m.Refresh then
			m:Refresh()
		end
	end
end

local function ModuleGetter(module, field)
	return function()
		return ns.db.modules[module][field]
	end
end

local MODULE_TITLES = {
	powershift = "Powershift",
	alerts = "Alerts",
	party = "HoT tracker",
	powerbar = "Energy / rage",
	fsr = "Five-second rule",
	manabar = "Mana bar",
	cooldowns = "Cooldowns",
	buffs = "Buffs & procs",
	targetauras = "My effects on target",
	reminders = "Reminders",
	aggroradius = "Aggro radius",
	killmarker = "Kill marker",
}
ns.MODULE_TITLES = MODULE_TITLES

-- Settings pages in a sensible reading order, grouped: the HUD column, combat helpers, group, extras.
ns.PAGE_ORDER = {
	"targetauras", "powerbar", "manabar", "fsr", "powershift", "cooldowns", "buffs",
	"alerts", "aggroradius", "killmarker",
	"party",
	"reminders",
}
ns.moduleCategories = {}

local MODULE_NOTES = {
	powershift = "Pips for how many shifts your mana affords, and a Powershift cue in Cat or Bear Form when it's worth it (needs the Furor talent). The game checks your hidden mana and energy itself.", -- luacheck: no max line length
	alerts = "Clearcasting and Nature's Grace the moment they trigger, and a warning when you're losing aggro or a Growl misses in Bear Form.", -- luacheck: no max line length
	party = "In a group: your HoTs on each party member with timers, a Rebirth hint when someone is dead, and an Innervate hint when a healer runs low on mana.",
	powerbar = "Energy in Cat Form and rage in Bear Form.",
	fsr = "After you spend mana, your normal mana regeneration pauses for five seconds. This bar fills over those five seconds.",
	manabar = "Your mana while in Cat or Bear Form, with the cost of one shift marked: in the HUD, under your player frame, or both.",
	cooldowns = "Cooldowns for what you're doing right now, limited to spells you know.",
	buffs = "Clearcasting, Tiger's Fury, Barkskin, Enrage and other buffs, with timers.",
	targetauras = "Your DoTs on an enemy target or your HoTs on a friendly one.",
	reminders = "Out of combat only. Click a buff reminder to cast it.",
	killmarker = "Marks on your target's health bar how much damage your bleeds and DoTs still have to deal. If its health ends inside the mark, they'll finish it, and a skull shows on the portrait. Rake, Rip, Pounce, Lacerate, Moonfire, Insect Swarm and Entangling Roots.", -- luacheck: no max line length
	aggroradius = "A dot and the estimated aggro radius on each enemy nameplate: red when you're inside it, orange when you might be, yellow when you're close, green when you're clear. It learns each mob's real radius from the ones that pull you; a * marks a measured one.", -- luacheck: no max line length
}
ns.MODULE_NOTES = MODULE_NOTES

---------------------------------------------------------------------------
-- Pages
---------------------------------------------------------------------------

local pageCount = 0

-- One scrolling page. Returns its frame and a builder; call Finish(builder) when it's filled.
local function NewPage(name, title, subtitle)
	pageCount = pageCount + 1
	local panel = CreateFrame("Frame")
	panel.name = name
	local scroll = CreateFrame("ScrollFrame", "ForeverDruidOptionsScroll" .. pageCount, panel, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 0, -8)
	scroll:SetPoint("BOTTOMRIGHT", -28, 8)
	local content = CreateFrame("Frame", nil, scroll)
	content:SetSize(600, 1)
	scroll:SetScrollChild(content)
	local b = NewBuilder(content)
	local heading = content:CreateFontString(nil, "ARTWORK", "GameFontNormalHuge")
	heading:SetPoint("TOPLEFT", 16, b.y)
	heading:SetText(title)
	b.y = b.y - 34
	if subtitle then
		b:Note(subtitle)
	end
	b.panel = panel
	return panel, b
end

local function Finish(b)
	b.content:SetHeight(-b.y + 20)
	b.panel:SetScript("OnShow", function()
		b:Refresh()
	end)
	ns.Listen("FD_PROFILE_CHANGED", function()
		if b.panel:IsVisible() then
			b:Refresh()
		end
	end)
end

local function ConfirmReset()
	ns.Confirm(L["Put every piece of the HUD back in its default place?"], function()
		if ns.ResetPositions() then
			ns.Print(L["positions reset"])
		end
	end)
end
ns.ConfirmResetPositions = ConfirmReset

-- One-line status for a part, for the overview and /fd status.
function ns.ModuleStatus(key)
	local cfg = ns.db.modules[key]
	if not (cfg and cfg.enabled) then
		return "|cff808080" .. L["off"] .. "|r"
	end
	if ns.HandedOff(key) then
		return "|cffaaaaaa" .. L["left to the game's Cooldown Manager"] .. "|r"
	end
	local note
	if key == "powershift" then
		note = ns.HasTalent("furor") and L["Furor found: cue active"] or L["pips only (the cue needs Furor)"]
	elseif key == "party" then
		note = L["shows in a group"]
	elseif key == "aggroradius" then
		local stats = ns.aggro.Stats()
		note = stats.mobs > 0 and L["%d mobs measured from %d pulls"]:format(stats.mobs, stats.usable)
			or L["learning from your pulls"]
	elseif key == "killmarker" then
		local learned = #ns.dots.Learned()
		note = learned > 0 and L["%d tick sizes learned"]:format(learned) or L["learning your tick sizes"]
	elseif key == "reminders" then
		local count = ns.modules.reminders and ns.modules.reminders.active and #ns.modules.reminders.active or 0
		note = count > 0 and (count .. " " .. L["showing now"]) or L["nothing to remind you about"]
	end
	return "|cff40ff40" .. L["on"] .. "|r" .. (note and ("  |cffaaaaaa" .. note .. "|r") or "")
end

local function MacroSummary()
	if not (ns.db.macros.manage and ns.macros) then
		return "|cff808080" .. L["off"] .. "|r"
	end
	local ready, edited = 0, 0
	for _, def in ipairs(ns.macros.LIST) do
		local status = ns.macros.Status(def.key)
		if status == "ready" then
			ready = ready + 1
		elseif status == "edited" then
			edited = edited + 1
		end
	end
	return ("|cff40ff40%s|r  |cffaaaaaa%d %s%s|r"):format(L["on"], ready, L["created"],
		edited > 0 and (", " .. edited .. " " .. L["edited by you"]) or "")
end

-- "At a glance": every part with an on/off box, its status and a link to its page.
local function Overview(b)
	b:Header(L["At a glance"])
	local function Row(label, get, set, status, open)
		local check = CreateFrame("CheckButton", nil, b.content, "UICheckButtonTemplate")
		check:SetPoint("TOPLEFT", 16, b.y)
		check:SetSize(22, 22)
		local text = b.content:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		text:SetPoint("LEFT", check, "RIGHT", 2, 0)
		text:SetWidth(170)
		text:SetJustifyH("LEFT")
		text:SetText(label)
		local info = b.content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		info:SetPoint("LEFT", check, "LEFT", 200, 0)
		info:SetWidth(270)
		info:SetJustifyH("LEFT")
		local go = CreateFrame("Button", nil, b.content, "UIPanelButtonTemplate")
		go:SetSize(80, 20)
		go:SetPoint("LEFT", check, "LEFT", 480, 0)
		go:SetText(L["Settings"])
		go:SetScript("OnClick", open)
		check:SetScript("OnClick", function(widget)
			set(widget:GetChecked() and true or false)
			info:SetText(status())
		end)
		b.refreshers[#b.refreshers + 1] = function()
			check:SetChecked(get() and true or false)
			info:SetText(status())
		end
		b.y = b.y - 24
	end
	for _, key in ipairs(ns.PAGE_ORDER) do
		if ns.modules[key] then
			Row(L[MODULE_TITLES[key] or key], function()
				return ns.db.modules[key].enabled
			end, function(value)
				ns.SetModuleEnabled(key, value)
			end, function()
				return ns.ModuleStatus(key)
			end, function()
				ns.OpenModuleSettings(key)
			end)
		end
	end
	Row(L["Macros"], function()
		return ns.db.macros.manage
	end, function(value)
		ns.macros.SetManaged(value)
	end, MacroSummary, function()
		ns.OpenModuleSettings("macros")
	end)
end

local function MainPage()
	local panel, b = NewPage(ns.DISPLAY_NAME, ns.DISPLAY_NAME .. " |cffffffff" .. ns.VERSION .. "|r",
		L["A druid HUD for WoW Forever. Each part of the HUD has its own page in the list on the left."])
	b:Button(L["Choose how you play..."], 220, function()
		ns.ShowPlaystyle()
	end, L["Feral, tank, healer, Balance or levelling: switches on the parts that matter for it and off the rest. Change anything afterwards."])
	b:Button(L["Move the HUD..."], 220, ns.StartMoving,
		L["Closes this window and puts a green box round every piece, so you can drag them. Click Done when you're finished."])
	Overview(b)

	b:Header(L["Layout"])
	b:Button(L["Reset positions"], 160, ConfirmReset, L["Puts every piece back in its default place and back in the stack. Asks first."])
	b:Check(L["Stack the HUD automatically"], function()
		return ns.db.layout.stack
	end, function(value)
		ns.SetStackEnabled(value)
	end, L["One column under your character that closes up when a piece is hidden. Drag any piece to move it all; shift-drag a piece to give it its own spot."])
	b:Slider(L["Space between stacked pieces"], 0, 20, 1, function()
		return ns.db.layout.gap
	end, function(value)
		ns.db.layout.gap = value
		ns.LayoutStack()
	end, L["Gap in pixels between the pieces of the stack."])
	b:Check(L["Sample icons while unlocked"], function()
		return ns.db.preview
	end, function(value)
		ns.db.preview = value
		ns.Fire("FD_LOCK_CHANGED", ns.db.unlocked)
	end, L["Fills empty rows with example buffs, DoTs and reminders while unlocked, so you can see what you're arranging."])
	b:Check(L["Alignment grid while unlocked"], function()
		return ns.db.grid
	end, function(value)
		ns.db.grid = value
		ns.UpdateGrid()
	end, L["Shows a grid with the screen centre marked while the HUD is unlocked."])

	b:Header(L["Working with the game's own"])
	b:Check(L["Unlock the HUD while Edit Mode is open"], function()
		return ns.db.editMode
	end, function(value)
		ns.db.editMode = value
	end, L["Opening the game's Edit Mode unlocks the HUD so you can place it with everything else. Closing Edit Mode locks it again."])
	b:Check(L["Leave cooldowns and buffs to the Cooldown Manager"], function()
		return ns.db.useCooldownManager
	end, function(value)
		ns.db.useCooldownManager = value
		ns.ApplyHandOff()
	end, L["While the game's Cooldown Manager is switched on, Forever Druid hides its own cooldown and buff rows. Turn it off and they come back."])

	b:Header(L["Look"])
	b:Cycle(L["Icon style"], ns.ICON_STYLES, function()
		return ns.db.style.icons
	end, function(value)
		ns.db.style.icons = value
		ns.RestyleAll()
	end, L["minimal: icons cropped with a thin black frame. blizzard: the icon's own border, like action bars."])
	b:Slider(L["Overall scale"], 0.5, 2, 0.05, function()
		return ns.db.scale
	end, function(value)
		ns.db.scale = value
		ns.ApplyScales()
	end, L["Size of the whole HUD. Each part also has its own scale on its page."])
	b:Slider(L["Opacity out of combat"], 0, 1, 0.05, function()
		return ns.db.fadeOutOfCombat
	end, function(value)
		ns.db.fadeOutOfCombat = value
		ns.UpdateVisibility()
	end, L["How visible the HUD is outside a fight. It's always fully visible in combat."])
	b:Check(L["Fully visible with an enemy targeted"], function()
		return ns.db.wakeOnTarget
	end, function(value)
		ns.db.wakeOnTarget = value
		ns.UpdateVisibility()
	end, L["If you fade the HUD out of combat: bring it back as soon as you target an enemy or Prowl, before the fight starts."])
	b:Check(L["Hide while mounted"], function()
		return ns.db.hideWhenMounted
	end, function(value)
		ns.db.hideWhenMounted = value
		ns.UpdateVisibility()
	end, L["Hides the HUD and reminders while you're mounted. It's also hidden while dead, on a taxi or in a vehicle."])
	b:Check(L["Show the minimap button"], function()
		return not ns.db.minimap.hide
	end, function(value)
		if ns.SetMinimapButtonShown then
			ns.SetMinimapButtonShown(value)
		else
			ns.db.minimap.hide = not value
		end
	end, L["The cat icon on the minimap: left-click for a way into these settings, right-click to move the HUD. If you hide it, /fd config opens this window. Forever Druid is also in the minimap addon menu."]) -- luacheck: no max line length

	b:Check(L["Druid values in item tooltips"], function()
		return ns.db.tooltips.enabled
	end, function(value)
		ns.db.tooltips.enabled = value
	end, L["Adds what an item's stats do for you to its tooltip (attack power, crit, hit, dodge, health, armor, mana, healing and more), with the change from what you're wearing."]) -- luacheck: no max line length
	b:Check(L["Only the stats that change"], function()
		return ns.db.tooltips.changesOnly
	end, function(value)
		ns.db.tooltips.changesOnly = value
	end, L["When an item is compared with what you're wearing, leave out the lines that are the same on both. Untick to always list everything the item gives."])

	b:Header(L["Gear Advisor"])
	local function GearChoice(label, key, choices, tip)
		b:Cycle(L[label], choices, function()
			return ns.db.gear[key]
		end, function(value)
			ns.db.gear[key] = value
			ns.gear.Invalidate()
		end, L[tip], function(value)
			return ns.gear.names[value] or L[value]
		end)
	end
	GearChoice("Compare for", "profile", ns.GEAR_PROFILES, "Pick a role even in caster form. Follow role changes as you shift.")
	GearChoice("Also compare for", "offspec", ns.GEAR_OFFSPECS, "Use that role’s saved set when available, or your equipped gear.")
	GearChoice("Details key", "details", ns.GEAR_MODIFIERS, "Hold before hovering for avoidance, effective accuracy and projected totals.")
	GearChoice("Saved sets key", "secondary", ns.GEAR_MODIFIERS, "Hold before hovering to compare against saved equipment.")
	b:Slider(L["Enemy levels above you"], 0, 3, 1, function()
		return ns.gear.Offset()
	end, function(value)
		ns.db.gear.offset = math.floor(value + 0.5)
		ns.gear.Invalidate()
	end, L["Use 3 for raid bosses. Dungeon comparisons stop at +2 and PvP uses your own level."])
	local function GearCheck(label, key, tip)
		b:Check(L[label], function()
			return ns.db.gear[key]
		end, function(value)
			ns.db.gear[key] = value
			ns.gear.Invalidate()
		end, L[tip])
	end
	GearCheck("Estimated scores", "scores", "Show role scores. Shift expands the modeled changes for tanking.")
	GearCheck("Loot advice", "loot", "Suggest a main or secondary role out of combat. Never rolls for you.")
	GearCheck("Local gear history", "record", "Remember the last 30 comparisons and readable target threat summaries on this character.")
	GearCheck("Show recommendation", "summary", "Include a verdict for the selected role.")
	GearCheck("Show cap gains and excess", "warnings", "Losses always show.")
	GearCheck("Physical effective health", "effectiveHealth", "Show direct physical damage you can survive in Dire Bear, excluding avoidance.")
	GearCheck("Compare with equal enchants", "equalEnchants", "Remove enchant IDs on both sides to compare the underlying items.")
	GearCheck("Raw stats in details", "raw", "Include the unconverted item differences.")
	b:Button(L["Open Gear Advisor"], 210, function()
		ns.gear.Command("")
	end, L["See the character snapshot, save this set, scan bags or copy gear to WoWSims."])

	b:Header(L["Role"])
	b:Cycle(L["In caster form I'm a"], ns.CASTER_ROLES, function()
		return ns.db.role
	end, function(value)
		ns.db.role = value
		ns.UpdateRole()
	end, L["Decides which cooldowns show in caster form. auto: from where your talent points are (Feral wins a close call). Cat and Bear Form always show their own."]) -- luacheck: no max line length

	b:Header(L["Spells"])
	b:Check(L["Keep my action bars on the highest rank"], function()
		return ns.db.ranks.auto
	end, function(value)
		ns.db.ranks.auto = value
		if value then
			ns.ranks.Upgrade()
		end
	end, L["When you learn a new rank, every button with an older rank of that spell is switched to it (out of combat). To keep a spell downranked on purpose: /fd ranks keep <spell>."]) -- luacheck: no max line length

	b:Header(L["Profiles"])
	b:Cycle(L["This character uses"], ns.ProfileNames, function()
		return ns.profileName
	end, function(value)
		if value ~= ns.profileName then
			ns.UseProfile(value)
		end
	end, L["Characters on the same profile share every setting. Changes straight away, out of combat."], tostring)
	b:Button(L["New profile..."], 180, ns.NewProfile, L["Makes a copy of the profile you're using, under a new name, and switches this character to it."])
	b:Button(L["Share this profile..."], 180, function()
		ns.ShowShareWindow("export")
	end, L["Gives you a text string of this profile to paste on another character, another account or for a friend."])
	b:Button(L["Import a profile..."], 180, function()
		ns.ShowShareWindow("import")
	end, L["Paste a profile string from someone else. It's added as a new profile; yours isn't changed."])
	b:Button(L["Reset this profile"], 180, function()
		ns.Confirm(L["Reset every Forever Druid setting in this profile to its default?"], function()
			ns.ResetProfile()
		end)
	end, L["Puts every setting in the current profile back to its default. Asks first."])

	b:Header(L["Help"])
	b:Button(L["Show the welcome tour"], 180, function()
		ns.ShowTour()
	end)
	b:Button(L["What's new"], 180, function()
		ns.ShowWhatsNew()
	end)
	b:Note(L["Key bindings for unlock, the minimap menu and this window are under Key Bindings > AddOns > Forever Druid."])

	-- The probe is a development tool, left out of release builds.
	if ns.TakeSnapshot then
		b:Header(L["Diagnostics"])
		b:Check(L["Record probe snapshots automatically"], function()
			return ns.db.probe.auto
		end, function(value)
			ns.db.probe.auto = value
		end, L["At login and at the start of your first fight, saves what the game lets addons see. Helps tune Forever Druid to Forever."])
		b:Button(L["Take a snapshot now"], 180, function()
			ns.PrintSnapshot(ns.TakeSnapshot("manual"))
		end)
	end
	Finish(b)
	return panel
end

local MODULE_PAGES = {
	powershift = function(s)
		s:Check(L["Shift pips"], ModuleGetter("powershift", "pips"), ModuleSetter("powershift", "pips"),
			L["One pip per shift back into your form that your mana affords, up to five."])
		s:Check(L["Powershift cue"], ModuleGetter("powershift", "cue"), ModuleSetter("powershift", "cue"),
			L["In combat with Furor: shows when your energy (Cat) or rage (Bear) is low, and you can afford the shift."])
		s:Slider(L["Cat: energy at or below (%)"], 5, 60, 1, function()
			return math.floor(ns.db.modules.powershift.energyBelow * 100 + 0.5)
		end, function(value)
			ns.db.modules.powershift.energyBelow = math.floor(value + 0.5) / 100
		end)
		s:Slider(L["Bear: rage at or below (%)"], 0, 50, 1, function()
			return math.floor(ns.db.modules.powershift.rageBelow * 100 + 0.5)
		end, function(value)
			ns.db.modules.powershift.rageBelow = math.floor(value + 0.5) / 100
		end)
		s:Slider(L["Pip size"], 6, 24, 1, ModuleGetter("powershift", "size"), ModuleSetter("powershift", "size"))
	end,
	alerts = function(s)
		s:Check(L["Clearcasting and Nature's Grace"], ModuleGetter("alerts", "procs"), ModuleSetter("alerts", "procs"),
			L["A big icon with its timer that flashes as the proc triggers."])
		s:Check(L["Losing aggro in Bear Form"], ModuleGetter("alerts", "threat"), ModuleSetter("alerts", "threat"),
			L["Warns when your target is attacking, or about to attack, someone else. In groups only unless you tick the next box."])
		s:Check(L["Also when solo"], ModuleGetter("alerts", "threatSolo"), ModuleSetter("alerts", "threatSolo"))
		s:Check(L["Growl missed"], ModuleGetter("alerts", "growl"), ModuleSetter("alerts", "growl"),
			L["Says so when the mob you taunted still isn't on you shortly after."])
		s:Check(L["Sound with the warnings"], ModuleGetter("alerts", "sound"), ModuleSetter("alerts", "sound"),
			L["For losing aggro and a missed Growl. Procs are silent: the game doesn't tell addons about them during a fight, it only draws them."])
		s:Slider(L["Icon size"], 24, 80, 1, ModuleGetter("alerts", "size"), ModuleSetter("alerts", "size"))
	end,
	killmarker = function(s)
		s:Check(L["Mark the damage on the health bar"], ModuleGetter("killmarker", "marker"), ModuleSetter("killmarker", "marker"))
		s:Check(L["Skull on the portrait when it's enough to kill"], ModuleGetter("killmarker", "icon"),
			ModuleSetter("killmarker", "icon"))
		s:Note(L["The game hides your target's health from addons, so this never reads it: the game's own bars do the comparing. It starts from each spell's tooltip, which leaves out your attack and spell power, and learns the real size of your ticks as you fight. Until it has, the mark runs short. It leaves out crits and anything that might not have landed, so it calls a kill late sooner than early."]) -- luacheck: no max line length
		s:Button(L["What has it learned?"], 180, function()
			for _, line in ipairs(ns.modules.killmarker.Summary()) do
				ns.Print(line)
			end
		end)
		s:Button(L["Forget learned sizes"], 180, function()
			ns.dots.Reset()
			ns.Print(L["learned tick sizes cleared"])
		end)
	end,
	aggroradius = function(s)
		s:Check(L["Show the radius in yards"], ModuleGetter("aggroradius", "showText"), ModuleSetter("aggroradius", "showText"),
			L["16y next to the dot. 16y* is a radius measured from that mob's own pulls; 24y+ is a ?? mob."])
		s:Check(L["Add your distance"], ModuleGetter("aggroradius", "showDistance"), ModuleSetter("aggroradius", "showDistance"),
			L["The range bracket the game can prove, such as 22y 25-30. Forever doesn't give addons exact distances."])
		s:Check(L["Include neutral (yellow) mobs"], ModuleGetter("aggroradius", "includeNeutral"),
			ModuleSetter("aggroradius", "includeNeutral"), L["Neutral mobs don't attack on sight, so they're hidden by default."])
		s:Check(L["Play a sound when a radius reaches you"], ModuleGetter("aggroradius", "sound"),
			ModuleSetter("aggroradius", "sound"), L["Out of combat only, once per mob as it turns orange or red."])
		s:Slider(L["Close margin (yards)"], 0, 30, 1, ModuleGetter("aggroradius", "margin"), ModuleSetter("aggroradius", "margin"),
			L["How far outside the radius a mob turns yellow."])
		s:Check(L["Show my threat once a mob is fighting"], ModuleGetter("aggroradius", "threat"), ModuleSetter("aggroradius", "threat"),
			L["In the dot's place: a colour for your threat, read by your form. In Bear Form green means it's safely on you and red that someone else has it; in any other form green means it's not on you and red that it is. Hidden when Forever doesn't share threat."]) -- luacheck: no max line length
		s:Check(L["Also when solo"], ModuleGetter("aggroradius", "threatSolo"), ModuleSetter("aggroradius", "threatSolo"),
			L["Off by default: alone, every mob you fight is on you."])
		s:Note(L["While you Prowl, mobs only notice you much closer than this, so the markers fade and the sound stays quiet. They still show the normal radius, and pulls while stealthed aren't learned from."]) -- luacheck: no max line length
		s:Button(L["What has it learned?"], 180, function()
			for _, line in ipairs(ns.aggro.Summary()) do
				ns.Print(line)
			end
		end, L["Prints the pull log summary in chat. Same as /fd pulls."])
		s:Button(L["Forget learned radii"], 180, function()
			ns.Confirm(L["Clear the pull log and every aggro radius learned from it?"], function()
				ns.aggro.Forget()
				ns.Print(L["pull log and learned aggro radii cleared"])
			end)
		end, L["Starts learning again from the 14-yard default."])
	end,
	party = function(s)
		s:Check(L["Include yourself"], ModuleGetter("party", "includeSelf"), ModuleSetter("party", "includeSelf"))
		s:Check(L["Only when I'm healing"], ModuleGetter("party", "healerOnly"), ModuleSetter("party", "healerOnly"),
			L["Show the panel only when your role is healer (Restoration talents, or picked in settings)."])
		s:Check(L["Rebirth hint when someone dies"], ModuleGetter("party", "rebirthHint"), ModuleSetter("party", "rebirthHint"))
		s:Check(L["Innervate hint when a healer is low on mana"], ModuleGetter("party", "innervateHint"), ModuleSetter("party", "innervateHint"),
			L["Fades in under about a third of their mana. The game works out the fade itself; Forever Druid never sees their mana."])
		s:Slider(L["Icon size"], 14, 36, 1, ModuleGetter("party", "size"), ModuleSetter("party", "size"))
	end,
	powerbar = function(s)
		s:Check(L["Show the number"], ModuleGetter("powerbar", "text"), ModuleSetter("powerbar", "text"),
			L["Your energy or rage as a number on the bar."])
		s:Check(L["Smooth"], ModuleGetter("powerbar", "smooth"), ModuleSetter("powerbar", "smooth"),
			L["The bar glides to its new value instead of jumping."])
		s:Slider(L["Width"], 80, 400, 5, ModuleGetter("powerbar", "width"), ModuleSetter("powerbar", "width"))
		s:Slider(L["Height"], 4, 30, 1, ModuleGetter("powerbar", "height"), ModuleSetter("powerbar", "height"))
	end,
	fsr = function(s)
		s:Check(L["Hide in Cat and Bear Form"], ModuleGetter("fsr", "casterOnly"), ModuleSetter("fsr", "casterOnly"),
			L["Only show it in caster form. Leave it on in forms if you powershift."])
		s:Slider(L["Width"], 80, 400, 5, ModuleGetter("fsr", "width"), ModuleSetter("fsr", "width"))
		s:Slider(L["Height"], 2, 20, 1, ModuleGetter("fsr", "height"), ModuleSetter("fsr", "height"))
	end,
	manabar = function(s)
		s:Check(L["Show it in the HUD column"], ModuleGetter("manabar", "hud"), ModuleSetter("manabar", "hud"),
			L["The mana bar with the rest of the HUD under your character."])
		s:Check(L["Show it under my player frame"], ModuleGetter("manabar", "attach"), ModuleSetter("manabar", "attach"),
			L["A second mana bar attached under the energy or rage bar on your player frame, in Cat and Bear Form. It follows the frame if you move or resize it. You can have both, either or neither."]) -- luacheck: no max line length
		s:Check(L["Blend it into the player frame"], ModuleGetter("manabar", "attachBlend"), ModuleSetter("manabar", "attachBlend"),
			L["Uses the player frame's own art for a second power bar, so the mana bar sits inside the frame's border like the bars above it. Untick for a plain bar hanging under the frame, whose height you can set."]) -- luacheck: no max line length
		s:Slider(L["Player frame bar height"], 4, 20, 1, ModuleGetter("manabar", "attachHeight"), ModuleSetter("manabar", "attachHeight"))
		s:Slider(L["Player frame bar: nudge up or down"], -30, 30, 1, ModuleGetter("manabar", "attachOffset"), ModuleSetter("manabar", "attachOffset"),
			L["Moves the attached bar up or down a little, for example to clear the combo points under the frame."])
		s:Cycle(L["Text"], ns.modules.manabar.TEXT_MODES, ModuleGetter("manabar", "text"), ModuleSetter("manabar", "text"),
			L["What the bar's text shows: your mana, a percentage, both, or nothing."])
		s:Check(L["Colour by mana level"], ModuleGetter("manabar", "colorByLevel"), ModuleSetter("manabar", "colorByLevel"),
			L["Blue when you're fine, orange under a quarter, red when you're nearly out."])
		s:Check(L["Mark the cost of one shift"], ModuleGetter("manabar", "shiftMarker"), ModuleSetter("manabar", "shiftMarker"),
			L["A line on the bar at the mana one shift back into your form costs."])
		s:Check(L["Smooth"], ModuleGetter("manabar", "smooth"), ModuleSetter("manabar", "smooth"),
			L["The bar glides to its new value instead of jumping."])
		s:Check(L["Show in every form"], ModuleGetter("manabar", "alwaysShow"), ModuleSetter("manabar", "alwaysShow"),
			L["Also show it in caster form, where the game's own frame already shows mana."])
		s:Slider(L["HUD bar width"], 80, 400, 5, ModuleGetter("manabar", "width"), ModuleSetter("manabar", "width"))
		s:Slider(L["HUD bar height"], 4, 30, 1, ModuleGetter("manabar", "height"), ModuleSetter("manabar", "height"))
	end,
	cooldowns = function(s)
		s:Check(L["Flash when ready"], ModuleGetter("cooldowns", "pulse"), ModuleSetter("cooldowns", "pulse"),
			L["A quick flash on the icon when a cooldown comes back."])
		s:Check(L["Dim when unusable"], ModuleGetter("cooldowns", "usableTint"), ModuleSetter("cooldowns", "usableTint"),
			L["Grey when you can't use it right now, blue when you're short on mana, rage or energy."])
		s:Check(L["Red when out of range"], ModuleGetter("cooldowns", "rangeTint"), ModuleSetter("cooldowns", "rangeTint"),
			L["Red when your target is out of range for that spell."])
		s:Check(L["Countdown numbers"], ModuleGetter("cooldowns", "showNumbers"), ModuleSetter("cooldowns", "showNumbers"))
		s:Check(L["Tooltips on mouseover"], ModuleGetter("cooldowns", "tooltips"), ModuleSetter("cooldowns", "tooltips"),
			L["Show the spell tooltip when you hover an icon. Off by default so the icons don't catch your mouse."])
		s:Check(L["Include Skyborne racials"], ModuleGetter("cooldowns", "racials"), ModuleSetter("cooldowns", "racials"),
			L["Read Leyline and Walk on Air."])
		s:Check(L["Hide out of combat"], ModuleGetter("cooldowns", "hideOutOfCombat"), ModuleSetter("cooldowns", "hideOutOfCombat"))
		s:Slider(L["Icon size"], 16, 64, 1, ModuleGetter("cooldowns", "size"), ModuleSetter("cooldowns", "size"))
		s:Note(L["Add your own: /fd cd add <role|all> <spell name>"])
	end,
	buffs = function(s)
		s:Slider(L["Icon size"], 16, 64, 1, ModuleGetter("buffs", "size"), ModuleSetter("buffs", "size"))
	end,
	targetauras = function(s)
		s:Slider(L["Icon size"], 16, 64, 1, ModuleGetter("targetauras", "size"), ModuleSetter("targetauras", "size"))
		s:Slider(L["Most shown"], 1, 16, 1, ModuleGetter("targetauras", "max"), ModuleSetter("targetauras", "max"))
		s:Check(L["\"Let it bleed\" when it's nearly dead"], ModuleGetter("targetauras", "letItBleed"), ModuleSetter("targetauras", "letItBleed"),
			L["When your bleed or DoT is ticking on an enemy under the health set below, says so, so you can move to the next one. The game checks the health itself; addons can't see it."]) -- luacheck: no max line length
		s:Slider(L["Nearly dead below (%)"], 5, 40, 1, function()
			return math.floor((ns.db.modules.targetauras.bleedThreshold or 0.2) * 100 + 0.5)
		end, function(value)
			ns.db.modules.targetauras.bleedThreshold = math.floor(value + 0.5) / 100
		end, L["Rip and a full Rake finish more than a single Moonfire tick. Start at 20% and adjust to what you see."])
		s:Check(L["Show missing debuffs"], ModuleGetter("targetauras", "warnMissing"), ModuleSetter("targetauras", "warnMissing"),
			L["In combat, a dimmed red-framed icon for Faerie Fire, Demoralizing Roar (Bear), or Moonfire and Insect Swarm (Balance) when they're not on your enemy target. Once one lands, its timer takes the icon's place. Targets immune to a debuff will keep showing it."]) -- luacheck: no max line length
	end,
	reminders = function(s)
		s:Check(L["Click a reminder to cast it"], ModuleGetter("reminders", "clickToCast"), ModuleSetter("reminders", "clickToCast"))
		s:Check(L["Mark of the Wild"], ModuleGetter("reminders", "markOfTheWild"), ModuleSetter("reminders", "markOfTheWild"))
		s:Check(L["Omen of Clarity (only where it's a castable buff)"], ModuleGetter("reminders", "omenOfClarity"), ModuleSetter("reminders", "omenOfClarity"))
		s:Check(L["Thorns (always)"], ModuleGetter("reminders", "thorns"), ModuleSetter("reminders", "thorns"))
		s:Check(L["Thorns in Bear Form"], ModuleGetter("reminders", "thornsInBear"), ModuleSetter("reminders", "thornsInBear"))
		s:Slider(L["Warn before a buff runs out (minutes)"], 0, 10, 1, ModuleGetter("reminders", "expiring"), ModuleSetter("reminders", "expiring"),
			L["Also reminds you while one of these buffs is about to run out, with the minutes left. 0 waits until it's gone."])
		s:Check(L["Party members missing Mark of the Wild, and Thorns on the tank"], ModuleGetter("reminders", "partyBuffs"),
			ModuleSetter("reminders", "partyBuffs"),
			L["In a party, out of combat: an icon for each member in sight without Mark of the Wild, and for a tank without Thorns. Click it to cast on them."])
		s:Check(L["Low Rebirth / Gift of the Wild reagents"], ModuleGetter("reminders", "reagents"), ModuleSetter("reminders", "reagents"),
			L["Warns when you have fewer than two of the reagent."])
		s:Check(L["Skyborne: not attuned to a ley line"], ModuleGetter("reminders", "attuned"), ModuleSetter("reminders", "attuned"))
		s:Check(L["Trainer visit after levelling up"], ModuleGetter("reminders", "trainer"), ModuleSetter("reminders", "trainer"),
			L["Shows after each even level until you open a druid trainer."])
		s:Check(L["Bear and Cat Form class quests"], ModuleGetter("reminders", "formQuests"), ModuleSetter("reminders", "formQuests"),
			L["From level 10 (Bear Form) and 20 (Cat Form) until you have the form."])
		s:Check(L["Unspent talent points"], ModuleGetter("reminders", "talents"), ModuleSetter("reminders", "talents"))
		s:Header(L["Restock at vendors"])
		s:Check(L["Buy reagents when I open a vendor"], function()
			return ns.db.restock.enabled
		end, function(value)
			ns.db.restock.enabled = value
		end, L["Tops up Rebirth seeds and Gift of the Wild reagents to the amounts below, only from vendors that sell them, and only what you can afford. Off by default because it spends gold."]) -- luacheck: no max line length
		s:Slider(L["Rebirth seeds to carry"], 0, 20, 1, function()
			return ns.db.restock.seeds
		end, function(value)
			ns.db.restock.seeds = math.floor(value + 0.5)
		end)
		s:Slider(L["Gift of the Wild reagents to carry"], 0, 40, 1, function()
			return ns.db.restock.thornroot
		end, function(value)
			ns.db.restock.thornroot = math.floor(value + 0.5)
		end)
	end,
}

-- Parts drawn on the game's own frames: there's nothing of ours to drag.
local NOT_MOVABLE = { aggroradius = true, killmarker = true }

local function ModulePage(key)
	local title = L[MODULE_TITLES[key]]
	local panel, b = NewPage(title, title, L[MODULE_NOTES[key]])
	b:Check(L["Enabled"], ModuleGetter(key, "enabled"), function(value)
		ns.SetModuleEnabled(key, value)
	end)
	b:Slider(L["Scale"], 0.5, 2, 0.05, ModuleGetter(key, "scale"), ModuleSetter(key, "scale", "scale"))
	if ns.IsStackable(key) then
		b:Check(L["Part of the stack"], function()
			return not ns.db.layout.detached[key]
		end, function(value)
			ns.SetStacked(key, value)
		end, L["Untick to give this piece its own spot instead of sitting in the column."])
	end
	if MODULE_PAGES[key] then
		MODULE_PAGES[key](b)
	end
	b:Space(10)
	if not NOT_MOVABLE[key] then
		b:Button(L["Move it..."], 180, function()
			if not ns.db.modules[key].enabled then
				ns.SetModuleEnabled(key, true)
			end
			ns.StartMoving()
		end, L["Closes this window and unlocks the HUD so you can drag it. Turns this part on if it's off."])
	end
	b:Button(L["Reset this page"], 180, function()
		ns.Confirm(L["Put every setting on this page back to its default?"], function()
			ns.ResetModule(key)
			b:Refresh()
		end)
	end, L["Only this part. Where you moved it stays. Asks first."])
	Finish(b)
	return panel
end

local MACRO_STATUS = {
	ready = "|cff40ff40" .. L["ready"] .. "|r",
	edited = "|cffffd100" .. L["edited by you, left alone"] .. "|r",
	missing = "|cffaaaaaa" .. L["not created yet"] .. "|r",
	needs = "|cffaaaaaa" .. L["needs"] .. " %s|r",
	off = "|cff808080" .. L["off"] .. "|r",
	full = "|cffff5555" .. L["no free macro slot"] .. "|r",
	long = "|cffff5555" .. L["too long for a macro in this language"] .. "|r",
}

-- "Macro slots: 28 of 30 used (18 Forever Druid's)", in red with what's waiting when they're full.
local PLACE_LABEL = { account = "Account", character = "Character" }

-- "Account macros: 21 of 120 used (19 Forever Druid's)" and the same for this character, in red
-- with what's waiting when a place is full.
function ns.MacroSlotsText()
	local slots = ns.macros.Slots()
	local lines = {}
	for _, place in ipairs({ "account", "character" }) do
		local s = slots[place]
		local text = L[place == "account" and "Account macros (every character sees these): %d of %d used, %d of them Forever Druid's."
			or "This character's macros: %d of %d used, %d of them Forever Druid's."]:format(s.used, s.max, s.ours)
		if s.free <= 0 then
			text = "|cffff5555" .. text
			if s.waiting > 0 then
				text = text .. " " .. L["%d ticked macros have no slot there: move them, untick some, or delete macros in /macro."]:format(s.waiting)
			end
			text = text .. "|r"
		end
		lines[#lines + 1] = text
	end
	return table.concat(lines, "\n")
end

function ns.MacroStatusText(key)
	local status, extra = ns.macros.Status(key)
	local text = MACRO_STATUS[status] or status
	if status == "needs" then
		text = text:format(ns.SpellName(extra) or extra)
	end
	return text, status
end

local function MacrosPage()
	local panel, b = NewPage(L["Macros"], L["Macros"],
		L["Forever Druid can create druid macros and keep them up to date as you learn spells. Tick the ones you want, and choose for each whether it goes in the account's 120 general macro slots or this character's own 30. It only touches macros named \"FD ...\", and leaves alone any you've edited."]) -- luacheck: no max line length
	b:Check(L["Create and update my druid macros"], function()
		return ns.db.macros.manage
	end, function(value)
		ns.macros.SetManaged(value)
		b:Refresh()
	end, L["Turning this off deletes the FD macros Forever Druid made (not ones you've edited)."])
	b:Note(L["Click Pick up, then click an action bar slot to place a macro. Unticking a macro deletes it, unless you've edited it."])
	b:Cycle(L["Put them all in"], { "account", "character" }, function()
		return ns.db.macros.place == "character" and "character" or "account"
	end, function(value)
		ns.macros.SetPlaceForAll(value)
		b:Refresh()
	end, L["Account: the 120 general macro slots. Every character on the account sees those, and there's room for all the FD macros. Character: this character's own 30 slots. Changing it moves the macros Forever Druid made and puts them back on your action bars; the button on each row moves just that one."], -- luacheck: no max line length
		function(value)
			return L[value == "character" and "this character's slots" or "the account's slots"]
		end)
	local slots = b.content:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	slots:SetPoint("TOPLEFT", 16, b.y - 4)
	slots:SetWidth(560)
	slots:SetJustifyH("LEFT")
	b.y = b.y - 44
	panel.slots = slots
	b.refreshers[#b.refreshers + 1] = function()
		slots:SetText(ns.MacroSlotsText())
	end
	local function Row(def)
		local check = b:Check(def.name, function()
			return ns.macros.IsTicked(def.key)
		end, function(value)
			ns.macros.SetWanted(def.key, value)
			b:Refresh()
		end, L[def.desc])
		local status = b.content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		status:SetPoint("LEFT", check, "LEFT", 150, 0)
		status:SetWidth(190)
		status:SetJustifyH("LEFT")
		local place = CreateFrame("Button", nil, b.content, "UIPanelButtonTemplate")
		place:SetSize(86, 20)
		place:SetPoint("LEFT", check, "LEFT", 348, 0)
		place:SetScript("OnClick", function()
			ns.macros.SetPlace(def.key, ns.macros.Place(def.key) == "account" and "character" or "account")
			b:Refresh()
		end)
		Tip(place, def.name, L["Where this macro goes: the account's general slots or this character's own. Click to move it; it stays on your action bars."])
		local pick = CreateFrame("Button", nil, b.content, "UIPanelButtonTemplate")
		pick:SetSize(76, 20)
		pick:SetPoint("LEFT", check, "LEFT", 440, 0)
		pick:SetText(L["Pick up"])
		pick:SetScript("OnClick", function()
			ns.macros.PickUp(def.key)
		end)
		b.refreshers[#b.refreshers + 1] = function()
			local text, state = ns.MacroStatusText(def.key)
			status:SetText(text)
			place:SetText(L[PLACE_LABEL[ns.macros.Place(def.key)]])
			pick:SetEnabled(state == "ready" or state == "edited")
		end
	end
	for _, group in ipairs(ns.macros.GROUPS) do
		b:Header(L[group.label])
		for _, key in ipairs(group.keys) do
			Row(ns.macros.BY_KEY[key])
		end
	end
	b:Space(6)
	b:Button(L["Restore edited macros"], 200, function()
		ns.Confirm(L["Overwrite the FD macros you edited with Forever Druid's version?"], function()
			ns.Print(L["restored"] .. " " .. ns.macros.Restore())
			b:Refresh()
		end)
	end, L["Puts Forever Druid's text back into FD macros you changed. Asks first."])
	if ShowMacroFrame then
		b:Button(L["Open the macro window"], 200, function()
			ShowMacroFrame()
		end)
	end
	Finish(b)
	ns.Listen("FD_MACROS_CHANGED", function()
		if panel:IsVisible() then
			b:Refresh()
		end
	end)
	return panel
end

local function BuildPanel()
	panelCategory = Settings.RegisterCanvasLayoutCategory(MainPage(), ns.DISPLAY_NAME)
	Settings.RegisterAddOnCategory(panelCategory)
	if Settings.RegisterCanvasLayoutSubcategory then
		local listed = {}
		local order = {}
		for _, key in ipairs(ns.PAGE_ORDER) do
			if ns.modules[key] then
				order[#order + 1] = key
				listed[key] = true
			end
		end
		for _, key in ipairs(ns.moduleOrder) do
			if not listed[key] then
				order[#order + 1] = key
			end
		end
		for _, key in ipairs(order) do
			local ok, err = pcall(function()
				local page = ModulePage(key)
				ns.moduleCategories[key] = Settings.RegisterCanvasLayoutSubcategory(panelCategory, page, page.name)
			end)
			if not ok then
				ns.ReportError(err)
			end
		end
		local ok, err = pcall(function()
			local page = MacrosPage()
			ns.macrosCategory = Settings.RegisterCanvasLayoutSubcategory(panelCategory, page, page.name)
		end)
		if not ok then
			ns.ReportError(err)
		end
	end
end

ns.Listen("FD_LOGIN", function()
	local ok, err = pcall(BuildPanel)
	if not ok then
		ns.ReportError(err)
	end
end)
