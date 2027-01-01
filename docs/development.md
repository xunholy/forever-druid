# Development

Forever Druid is plain Lua 5.1 for the WoW client. Its only library is LibRangeCheck-3.0 (with
LibStub), used for the aggro radius. A test suite runs the whole
addon against a model of the Forever client in standard Lua, so most work happens without starting
the game.

## Setup

You need Lua 5.4 or newer (`lua`, `luac`) and [luacheck](https://github.com/lunarmodules/luacheck).

```sh
lua tests/run.lua      # run the addon against the client model; exits non-zero on any failure
luacheck ForeverDruid && luacheck tests   # lint; separate runs, see .luacheckrc
FOREVER_ADDONS="/path/to/_forever_/Interface/AddOns" scripts/deploy.sh   # lint, test, copy into the game
scripts/package.sh     # test, then build dist/ForeverDruid-<version>.zip
```

On WSL the AddOns folder is usually under `/mnt/c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns`.

CI (`.github/workflows/ci.yml`) runs syntax checks, luacheck and the tests on every push and pull
request that touches the addon. Releases are covered in [PUBLISHING.md](PUBLISHING.md).

## One client, one class

Forever Druid runs on WoW Forever, on a druid, and nowhere else. `Core.lua` checks both as it loads
(`WOW_PROJECT_ID == WOW_PROJECT_CAMELOT`, and `UnitClass`) and sets `ns.supported`. Every other file
starts with `if not ns.supported then return end`, so on another class or client there are no
frames, events, timers or saved data; only `/fd`, the key bindings and the addon-compartment entry
stay defined, as no-ops. A new file needs that same first line.

Because of that, code doesn't test whether an API exists before calling it. If the Forever
interface source documents it (see [where the facts come from](forever-restrictions.md#where-the-facts-come-from)),
call it. Guard only what Forever really may refuse: a secret result, a protected action in combat,
another addon having replaced a Blizzard frame. `Probe.lua` is the exception: recording what exists
is its job.

## The rule that shapes everything: hidden values

On Forever, many values reach addon code as **secrets** (see
[How it works on Forever](forever-restrictions.md)). Addon code that compares, does arithmetic on,
concatenates, formats, indexes or boolean-tests a secret raises an error. In practice:

- **Check before you touch.** `ns.IsSecret(v)` must come before any `==`, `<`, `and`/`or`, `if v`,
  `tostring` or `..`. `ns.Readable(v)` returns `v` or nil. `ns.SafeReadable(fn, ...)` calls an API
  and returns a readable result or nil.
- **Never `x and y or z` on a value that might be secret.** `ok and alpha or 0` boolean-tests
  `alpha`. Use an explicit `if ok then ... else ... end`.
- **Widgets take secrets.** `SetValue`, `SetText`, `SetFormattedText`, `SetTexture`, `SetAlpha`,
  `SetVertexColorFromBoolean`, `SetCooldownFromExpirationTime` and
  `SetCooldownFromDurationObject` accept them. Pass hidden values straight through.
- **Thresholds go through curves.** `UnitPowerPercent` and `UnitHealthPercent` take a
  `C_CurveUtil` curve (build one with `ns.Curve(x1, y1, x2, y2, ...)`); the client evaluates it and the (still hidden) result can drive an alpha.
  Nest frames to AND two conditions.
- **Auras go through `Auras.lua`.** Never list or look up auras for anything shown in combat:
  `GetUnitAuras` raises there and the by-spell lookups return nil, which looks like "not there"
  (check `ns.AurasHidden()`). `ns.CreateAuraRow` and `ns.CreateAuraSlot` wrap the client's
  aura container. Its buttons can only be touched as they're made or while auras aren't hidden. The
  test client enforces both; `W.SeenIn(frame)` tells a test what the player would see.
- **When in doubt, stay quiet.** A feature that needs a readable answer checks for it and shows
  nothing if it's hidden, and counts that in its `stats` table for the probe.

The test stub's secrets raise on every operation Lua lets a table intercept. Lua can't intercept a
plain truthiness test or `==` against a non-table, so those two mistakes are caught by review, not
by the tests.

## Combat lockdown

Secure frames (click-to-cast reminders, the FD Reshift button) and their ancestors can't be
shown, hidden, moved, re-attributed or created by addon code in combat. `PLAYER_REGEN_DISABLED`
fires just before `InCombatLockdown()` turns true, which is the last moment to hide secure buttons.
`ns.InCombat()` is true from that event on. Code that changes secure frames checks
`InCombatLockdown()`, sets a pending flag, and replays on `PLAYER_REGEN_ENABLED`. Secure anchors are
parented to `UIParent`, never to the shared root, which hides in combat situations.

## Layout of the code

The `.toc` load order is the dependency order:

| File | Role |
|---|---|
| `Locale.lua` | `ns.L`: returns the English string it is asked for |
| `Core.lua` | The Forever-and-druid check (`ns.supported`), namespace, event helpers (`ns.On`, `ns.OnUnit`, `ns.Listen`/`ns.Fire`, `ns.Debounce`), secret helpers, profiles and defaults, the shared root frame and visibility, movable anchors, the automatic stack, nudging and the grid, the module system |
| `Spells.lua` | The spell catalogue (`ns.SPELLS`, keyed names with fallback IDs), spellbook scan (`ns.KnownSpell`, `ns.IsCastable`, ranks, passives), player aura lookup |
| `Spec.lua` | Form detection, talent trees, unspent points, role (`ns.role`), `FD_FORM_CHANGED` / `FD_ROLE_CHANGED` |
| `Libs/` | Vendored LibStub and LibRangeCheck-3.0 (v39 from upstream main, MIT); see `NOTICE` |
| `Widgets.lua` | The shared icon widget and its styles, usable/range tints, the ready pulse, preview samples |
| `AggroData.lua` | `ns.aggro`: aggro radius estimate, Forever's detect-range auras, the pull log in `ForeverDruidProbe.aggro` and learning from it. `Modules/AggroRadius.lua` draws it on nameplates |
| `DotData.lua` | `ns.dots`: your DoTs on each mob from your casts and `UNIT_COMBAT`, what they have left, and tick sizes learned from readable ticks or the damage meter. Ported from DoesItDie (MIT; see `NOTICE`), druid spells only. Display is `Modules/KillMarker.lua` |
| `Modules/*.lua` | One file per HUD part, each registered with `ns.RegisterModule` |
| `Probe.lua` | Snapshots of what the client exposes, capability checks, CPU use. Development only: it sits in the TOC's `#@do-not-package@` block and release zips leave it out, so nothing else may depend on it being loaded |
| `Onboarding.lua` | Welcome tour, What's new (`ns.RELEASE_NOTES`), confirmation popups, windows |
| `Share.lua` | Profile export/import: serializer, base64, a data-only parser, import validation |
| `MacroList.lua` | The FD macros: names, spells needed, text and page groups |
| `Macros.lua` | Creating, updating and deleting them, and the FD Reshift button |
| `Ranks.lua` | Highest-rank action bar upgrades |
| `Leveling.lua` | Reagent restock, trainer and class-quest reminders |
| `GearItems.lua` | Item stat keys, conversions, link cache and slot replacements |
| `GearModel.lua` | Out-of-combat character snapshot, caps and estimated changes |
| `GearAdvisor.lua` | Profiles, comparisons, restrictions and advice lines |
| `GearData.lua`, `GearCatalog1.lua` through `GearCatalog4.lua` | Generated Forever talents, effects, enchants, sets and lazy equipment records |
| `GearEffects.lua` | Final set counts, proc estimates, permanent stat aggregation and unique categories |
| `GearScores.lua` | Encounters, level 60 combat estimates, scoring and minimums |
| `GearPlanner.lua` | Read-only bag search, combinations, phase lists, enchants and loot suggestions |
| `GearJournal.lua` | Local measurement and Pawn imports, swap verification, threat transitions and history |
| `GearPanel.lua` | Command entry point, sheet summaries, per-character calibration identity and WoWSims export |
| `GearUI.lua` | Dashboard, priorities, paged results, imports and encounter controls |
| `Tooltip.lua` | Original all-form comparison and shared tooltip entry point |
| `Commands.lua` | Slash commands (`/fd ...`) and key bindings |
| `Options.lua` | The settings pages |
| `MinimapButton.lua` | Minimap button and its menu, and the menu of an unlocked piece |

### What the game already does

Before adding a HUD part, or when Forever's interface changes, check whether the client now does
the job. Paths are in the Forever interface source (`Gethe/wow-ui-source`, branch `forever`,
commit `d9c22e3`).

| Part | Decision | Why |
|---|---|---|
| Combo points | Removed | The client draws druid combo points on the target portrait (`Blizzard_UnitFrame/Camelot/ComboFrame.lua:14-32`, reading `GetComboPoints` at `:101`) and has a druid bar for the personal resource display (`Blizzard_UnitFrame/Camelot/DruidComboPointBar.xml:4`, used at `Blizzard_PersonalResourceDisplay/Camelot/Blizzard_PersonalResourceDisplay.lua:11`) |
| Click-to-heal frames | Removed | Click bindings are in the client: the button in the Keybindings settings (`Blizzard_SettingsDefinitions_Frame/Mainline/KeybindingsOverrides.lua:38-45`, not overridden by `Camelot/KeybindingsOverrides.lua`), executed for any secure unit button (`Blizzard_FrameXML/SecureTemplates.lua:844-853`), with `C_ClickBindings` in Forever's API docs. Raid-style party frames are an Edit Mode setting (`Blizzard_EditMode/Shared/EditModeSettingDisplayInfo.lua:224`) |
| Form bar | Removed | The client's stance bar lists your forms from `GetNumShapeshiftForms` (`Blizzard_ActionBar/Shared/StanceBar.lua:30-31`). Ours only added the mana cost, which the mana bar's shift marker and the Powershift pips already show |
| Cooldowns, Buffs | Kept | The client's Cooldown Manager is on for Forever (`Blizzard_SettingsDefinitions_Frame/Camelot/InterfaceOverrides.lua:52-54`), but what it lists comes from game data the interface source doesn't show, and it doesn't switch rows by form. Check it in game before removing these |
| Alerts | Kept | Nothing in the client warns before you lose aggro in Bear Form or when a Growl misses. Its spoken aggro alert (`Blizzard_CombatAudioAlerts/Blizzard_CombatAudioAlertManager.lua:1267-1270`) fires once you're targeted |
| Kill marker | Added | Nothing in the client shows what your DoTs have left against a mob's health. The Cooldown Manager and nameplates show that a DoT is up and for how long, not what it will still deal |
| HoT tracker (Party) | Kept | The party frames show buffs, but not a per-member row of your own HoTs with timers, or the Rebirth and Innervate hints |

### Modules

```lua
local M = ns.RegisterModule("mything", {})
function M:Init() end     -- once, the first time it's enabled: create the anchor, register events
function M:Enable() end   -- when switched on (and at login if enabled)
function M:Disable() end  -- when switched off
function M:Refresh() end  -- after a setting changes
```

Defaults go in `ns.defaults.modules.mything` in `Core.lua` (at least `enabled` and `scale`), a
title, note and settings page in `Options.lua`, and the file in the `.toc`. To join the HUD column,
add the key to `ns.STACK_ORDER`. Anchors come from
`ns.CreateAnchor(key, w, h, defaultPoint, label, { fade =, secure = })`.

Events from the game use `ns.On(event, fn)` and `ns.OnUnit(event, unit, fn)`. Internal messages use
`ns.Fire` / `ns.Listen`: `FD_LOGIN`, `FD_SPELLS_CHANGED`, `FD_FORM_CHANGED`, `FD_ROLE_CHANGED`,
`FD_LOCK_CHANGED`, `FD_REMINDERS_CHANGED`, `FD_MACROS_CHANGED`.

## Keeping it cheap

The HUD redraws on events that fire many times a second in a fight (`UNIT_POWER_FREQUENT`,
`UNIT_AURA`, `SPELL_UPDATE_COOLDOWN`) and on a few timers. In those paths:

- Don't build a closure or a table per call. `pcall(fn, a, b)` with a function defined once, not
  `pcall(function() ... end)`; pass `ns.Debounce` a function made once in `Init`.
- Keep answers that only change on a known event until that event: localized name sets and
  candidate spell IDs until `FD_SPELLS_CHANGED`, the shift cost until maximum mana or the form
  changes, your HoTs on a unit until that unit's `UNIT_AURA`.
- Only re-anchor or re-label a widget when what it shows changed.
- A timer checks that there's something to watch before doing work (a target, a group, a proc).

## Tests

`tests/wow_stub.lua` is a model of the Forever client built from probe data and the client's API
documentation:

- secret values that raise on use
- combat lockdown that refuses changes to secure frames
- the real event order around combat
- curves, duration objects and shapeshift forms
- auras that go secret in combat
- macros, action bars and the cursor
- spell ranks, merchants, party members and Blizzard's secure group header
- tooltips, Settings and the Menu system

`tests/run.lua` runs the suites in `tests/suites/` (`core`, `hud`, `setup`, `macros`, `aggro`), which play through scenarios with it: login, each form, combat, mounting, profiles,
imports, macros and so on. A run fails on any Lua error, blocked protected action or failed
expectation.

When you add a feature, add a scenario, and include the case where the client hides what the
feature needs. If the stub lacks an API, add it to the stub modelled on the API docs. Never make
the stub more permissive than the client.

The [Gear Advisor guide](gear-advisor.md) lists assumptions and live checks. Its suite uses
synthetic rates, including a deliberately simple armor curve, to catch hard-coded conversions.
A test that changes the stats behind an existing item link should fire `GET_ITEM_INFO_RECEIVED`.
The development probe records the keys returned by `GetItemStats` for each equipped slot in
`gearKeys` outside combat. Check a real item there before extending the mapping.

### Updating Gear Advisor data

Run `python3 -B tests/test_gear_import.py` to test offline log and EP conversion. This needs
only Python 3.10+ and synthetic input. The Lua suite includes `tests/suites/planning.lua`
for combinations, floor enforcement, set breakpoints, proc uptime, calibration and combat events.
`tests/suites/validation.lua` checks named item effects, enemy damage, all role views, both
factions and all equipment slots. See the [validation checklist](gear-validation.md) for the
remaining live-client checks.

To regenerate the offline data, check out [wowsims/forever](https://github.com/wowsims/forever)
at `e8b256906e33bcbfd9bc4af3ee9dc34d1b2371fb` and run
`python3 scripts/gear-data.py /path/to/forever`. The input files are `assets/database/db.json`,
`assets/database/tooltips.json` and `ui/sim/talents/trees/druid.json`.
The generated Lua ships in the TOC. Neither Python nor a network connection is needed by the addon.

When updating the pin, check stat indices against `proto/common.proto`, rating units against
`ui/sim/constants/mechanics.ts`, class and item restrictions, talent IDs, set spells, effects
and the licence notice. Review the catalogue counts and phase options, update the fixtures
and guide, and run `bash scripts/package.sh` after the separate lint and test runs.

## Probe-driven changes

Behaviour that depends on what Forever allows starts as a probe check, ships quiet-when-hidden,
and is tuned from real snapshots. When a probe result changes what the stub should do, update the
stub first, then the code.

## Style

Tabs, `local` everything, short comments that explain *why*. Player-facing text goes through
`L[...]`. Release notes in `ns.RELEASE_NOTES` describe what a player gets, not how it's built.
