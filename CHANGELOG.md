# Changelog

## Unreleased

**New**

- Optional Gear Advisor. Use `/fd gear bear` to compare drops for tanking. See thresholds,
  survival and threat together, save a second set or check your bags for upgrades. Other roles
  include Cat, Bear / Cat, Restoration and Balance. Use `/fd gear classic` to switch back.
  Two-handed weapons now compare against both hands in the original tooltip too.
- Gear planning for WoW Forever. Inspect stat priorities, estimate survival and threat by
  encounter, find bag combinations that preserve minimums, and compare phase gear and enchants.
  Set bonuses and known temporary effects appear separately. Save gear and talents for
  WoWSims, import EP or fight measurements, and verify projected stats after a swap.
  Loot suggestions and automatic history are opt-in. See the [player guide](docs/gear-advisor.md).
- Gear Advisor accounts for Feral Combat skill, fixed percentage enchants, creature-specific
  bonuses and capped spell Hit. The raid presets distinguish average swings from peak damage.
  Bag scans can compare a spare ring while equipped ring tooltips keep their original behaviour.
- Kill marker (off by default; its own settings page): marks on your target's health bar how much
  damage your bleeds and DoTs still have to deal, with a skull on the portrait once that's enough
  to kill it. It learns the real size of your ticks as you fight. `/fd kill` shows what it knows.
  Ported from DoesItDie by Joe Greive (MIT), for a druid's spells only.
- Reminders for your party (off by default; Reminders settings): an icon for each party member
  in sight without Mark of the Wild, and for a tank without Thorns. Click it to cast on them.
  Out of combat only, and it says nothing when the game hides their buffs.

- Unlock the HUD while the game's Edit Mode is open (off by default; main settings page), so the
  HUD can be placed along with everything else.
- Leave cooldowns and buffs to the game's Cooldown Manager (off by default): while it's switched
  on, Forever Druid's own cooldown and buff rows hide. The play style window offers it when the
  Cooldown Manager is on.
- While the HUD is unlocked, a small bar has Done, Grid, Sample icons and Reset positions. Closing it
  locks the HUD, and so does starting a fight.
- "Move it..." and "Reset this page" on every part's settings page, and a size menu when you
  right-click an unlocked piece.
- Mark of the Wild, Thorns and Omen of Clarity reminders appear when two minutes are left (adjustable).
- A faded HUD comes back in full when you target an enemy or Prowl, and fades out smoothly.
- Wild Growth on the healer cooldown row and in the HoT tracker, and Berserk on the Cat and Bear rows.

**Removed**
- Combo point pips, the click-to-heal frames and the form bar. The game has its own: combo points
  on your target's portrait, click bindings for its unit frames (in the Keybindings options), and
  the stance bar. Settings you had for these are ignored.
- The probe (`/fd probe` and the Diagnostics settings) is no longer in the release download. It's
  a development tool and still runs from a source checkout.

**Changed**
- Profiles apply at once: no `/reload` after switching, copying, resetting or importing. The settings
  page can create them.
- The minimap menu is two lines: All settings and Move the HUD. Everything else it held is in the
  settings window, including the unspent talent points reminder, which used to be only in the menu.
- The alert sound is for losing aggro and a missed Growl only. The game doesn't tell addons when a
  proc arrives in combat.
- Sliders and dropdowns in the settings are the game's current ones. The old slider came from a
  template Blizzard has marked deprecated; the choices that used to cycle on a click are menus.
- Forever Druid now loads only on a druid on WoW Forever. On any other class, or on another
  version of the game, nothing is loaded: no frames, no events, no saved data. `/fd` says why.
  `/fd probe` no longer works on other classes.
- Lighter in a fight. The aggro radius no longer re-reads Soothe and rebuilds every nameplate's
  label five times a second, the party panel and heal frames share one reading of your HoTs
  per member, the Powershift pips and cue update when your mana, energy or rage changes instead
  of on a timer, and cooldowns, alerts and the five-second-rule bar stop working when there's
  nothing to show.
- Soothe Animal on a mob can take up to a second to show in its aggro radius.
- Forever Druid sits under a "Druid" heading in the game's AddOns list.
- Macros are opt-in. Every macro starts unticked, and the "Also create the matching druid macros"
  box on the play style window starts unticked too. If you already had macros switched on, the
  ones you had stay ticked and nothing is deleted.

**Fixed**
- Your DoTs, HoTs, buffs and proc alerts now show and update during combat. Forever refuses to list
  auras for addons there, so the target row and HoT tracker froze and procs never appeared. The game's
  own aura containers draw them now.
- Missing debuffs and "Let it bleed" work in combat, for the same reason. Someone else's Rip no longer
  counts as yours.
- The Powershift cue finds Furor. It looked in the spellbook, where Forever doesn't list it.
- "Growl missed" stays quiet when the Growl went to the mob under your mouse or you've since changed
  target, and "Losing aggro!" doesn't fire while a fresh Growl is holding the mob.
- The Rebirth hint needs a seed, ignores members who have released, and shows Rebirth's cooldown.
- FD Rebirth no longer takes you out of Bear or Cat Form when there's nobody dead under your
  mouse or targeted. It used to drop the form first and then find it had nothing to cast.
- FD Rejuvenation, FD Mark, FD Cleanse and FD Rebirth are still created when the two-spell
  version is too long for a macro, which happens with long spell names in some languages: they
  fall back to the one spell. A macro with no shorter version now says "too long for a macro in
  this language" on the Macros page instead of "not created yet".
- The aggro radius could raise an error if the game hid a nameplate from addons.
- Your character keeps its settings profile, macro record and dismissed reminders when the game
  stops telling addons the realm name, which Blizzard has announced for Forever. They're saved
  under character name and realm, and a blank realm would have started the character afresh.
- FD Bear Rejuv's description said to keep pressing. One press too many starts it over and
  takes you out of Bear Form again, so it now says to stop once you're a bear.

## 0.9.0

**New**
- FD macros go in the account's 120 general macro slots by default, so all of them fit. Existing
  FD macros are moved there and put back on the action buttons that held them. Macros you edited
  stay where they are.
- The Macros page has a button on each macro to keep it in the account's slots or this character's
  own 30, a setting to move them all, and a slot count for both.
- A second mana bar on your player frame, under the energy or rage bar in Cat and Bear Form. It
  uses the frame's own art for a second power bar, so it sits inside the border like the bars
  above it, and follows the frame when you move or resize it. The HUD mana bar and this one are switched on
  separately, so you can have both, either or neither.
- FD Bear Wall, off until you tick it: Bear Form if you're not in it, then Enrage with Frenzied
  Regeneration, then Barkskin once you know it, one per press. Shift in caster form casts
  Rejuvenation on yourself first.
- FD Bear Engage, off until you tick it: Bear Form, Enrage, then Feral Charge from range or Bash
  up close.
- Account macros are shared: every character on the account sees them, and another druid keeps
  them up to date for its own forms when it logs in.

## 0.8.0

**New**
- 24 new macros, off until you tick them (play styles tick the ones that suit them): FD Growl,
  FD Bash, FD Maul Lacerate, FD Primal Bite, FD Swipe, FD Feral Charge, FD Survival, FD Bear
  Weapon, FD Berserk, FD Dash, FD Pounce Opener, FD Travel, FD Moonkin Form, FD Moonfire, FD Insect
  Swarm, FD Soothe Animal, FD Hurricane, FD Heal or Wrath, FD Wild Growth, FD Cleanse, FD Spirit
  Swap, FD Healthstone, FD Trinkets and FD Next Target. The potion and weapon
  ones pick the best item in your bags and follow it as your bags change.
- The Macros settings page is grouped by use and shows how many of your 30 character macro slots
  are taken, in red with a count of what's waiting once they're full.
- FD Spirit Swap and FD Bear Weapon put your usual weapon (and off-hand) back when pressed with
  Alt held.
- FD Rejuvenation casts Swiftmend with Shift, FD Mark casts Gift of the Wild with Shift, FD Rebirth
  uses Revive out of combat, FD Roots and FD Hibernate cast on your focus with Shift, FD Prowl
  dismounts you first, and FD Ravage Opener moves on to Shred once the fight starts.
- Macros are named after their spell where it fits. Renamed: FD Rejuv (FD Rejuvenation), FD Heal
  Touch (FD Healing Touch), FD Shift Cat (FD Cat Form), FD Shift Bear (FD Bear Form), FD Faerie
  (FD Faerie Fire) and FD Opener (FD Ravage Opener). They keep their slot, so they stay on your
  action bars.

**Removed**
- The German, French and Spanish translations. They covered about half the text and had fallen
  behind; everything is English now. Macros still use your client's spell names.

**Fixed**
- FD Barkskin no longer drops your form: Forever lets you cast Barkskin shifted.
- Buff, heal and Balance macros no longer knock you out of Moonkin Form or Tree of Life when
  Forever still lets you cast that spell there.

## 0.7.0

**New**
- Item tooltips show what every stat does, not just attack power. Agility becomes crit, dodge,
  armor and Cat attack power; Intellect becomes mana and spell crit; Stamina becomes health; crit,
  hit, haste, dodge and defense ratings become their percentages. Each line has the change from
  what you're wearing. The rates come from the game, so they follow your level.
- A comparison opens with a verdict (`vs Old Band: upgrade`) and lists only the lines that change.
  Rings and trinkets are compared with both of yours.

## 0.6.0

**New**
- Aggro radius on enemy nameplates: a dot and the estimated radius (`22y`), red when you're inside
  it, orange when you might be, yellow when you're close and green when you're clear. Works with
  Plater.
- Once a mob is fighting, the marker shows your threat on it instead (in a group): green to red for
  your form, with your lead as a tank or how close you are to pulling it. Markers fade while you
  Prowl.
- It learns each mob's radius from the ones that pull you (`24y*`), and after three pulls uses your
  measured average for mobs you haven't met. Mind Soothe and Soothe Animal count, from Forever's own
  spell data. `/fd pulls` shows what it has learned.

**Fixed**
- The lint step in CI and `deploy.sh` now checks the addon and the tests separately. Run together,
  luacheck let the addon use client API it hadn't declared, because the test stub defines it.

## 0.5.0

**New**
- "How do you play?": levelling, Feral, tank, healer or Balance switches on the parts that matter,
  sets your role and can create the matching macros. Asked on first login; `/fd style` or the
  minimap menu after that.
- Right-click a piece while unlocked for its settings, hide it, column or own spot, reset its
  position. Hovering explains it.
- Settings open with "At a glance": every part with an on/off box, a status line and a link to its
  page. Pages are in a sensible order; "Party" is now "HoT tracker" and "Heal frames" is
  "Click-to-heal frames".
- Quick menu regrouped; `/fd <part>` opens a part's settings; mistyped commands suggest the
  closest one; grouped `/fd help`.
- Shift pips (how many shifts your mana affords) and a Powershift cue in Cat or Bear Form with
  Furor: energy or rage low and mana enough. Mana, energy and
  rage stay hidden; the client decides each pip and the cue from them.
- Click-to-heal party frames (off by default) on Blizzard's secure group header: five clicks you
  assign (target, heals, cures, Innervate, Rebirth, buffs), health, your HoTs and range per bar.
- Form bar (off by default): click-to-shift buttons, current form lit, mana costs.
- Item tooltips: Cat and Bear attack power and healing, with the change from your equipped item.
- "Growl missed" when threat shows you still don't have the mob after a Growl.
- "Let it bleed - next target" above the target row when one of your bleeds or DoTs is ticking on
  an enemy under a health threshold you set (20% by default). The game evaluates the target's
  health itself; Forever Druid never reads it.
- Party panel (in a group): your HoTs on each member with timers, a Rebirth hint when one is
  dead, and an Innervate hint that fades in when a healer is under about a third of their mana
  (the game does the fade from their hidden mana; the addon never reads it).
- Alerts: Clearcasting and Nature's Grace the moment they trigger, and "Losing aggro!" in Bear
  Form in groups. Each only shows when Forever lets addons read it in combat.
- Missing-debuff icons on enemy targets for your role: Faerie Fire, Demoralizing Roar (Bear),
  Moonfire and Insect Swarm (Balance). Only when the target's debuffs can be identified.
- Unspent talent point reminder; macros FD Faerie, FD Barkskin and FD Swift Heal.
- Highest-rank action bars: when you learn a new rank, every button holding an older rank of
  that spell switches to it (out of combat, never while you're dragging something).
  `/fd ranks keep <spell>` leaves a spell downranked on purpose; `/fd ranks now` runs it by hand.
- Energy bar in Cat Form and rage bar in Bear Form.
- Five-second-rule bar after every mana-costing cast.
- Choose your caster-form role (auto, healer, Balance, Feral). A talent split within two points
  now counts as Feral.
- Reminders for a trainer visit after each even level and for the Bear Form (10) and Cat Form
  (20) class quests. Optional reagent restock at vendors (off by default: it spends gold).
- Macro manager: turn it on and Forever Druid creates druid macros in your character's own slots
  (Rejuvenation, Regrowth and Healing Touch that drop your form first, mouseover Mark of the Wild,
  Thorns and Innervate, Maul and Claw with auto-attack, Cat and Bear powershifts, mouseover
  Entangling Roots, Hibernate and Rebirth, Prowl into Ravage). Each one appears when you learn its
  spells. Untick one to delete it; edit one and Forever Druid leaves it alone. Pick them up from
  the Macros settings page or the minimap menu. `/fd macros on | off | sync | restore`.
- Unlocking fills empty rows with sample buffs, DoTs, combo points and reminders, so you can see
  what you're arranging. Arrow keys nudge the piece under your mouse (Shift: 10px), and an
  optional grid marks the screen centre.
- Cooldowns flash when they come back, dim when you can't use them, turn blue when you're short on
  mana, rage or energy, and red when your target is out of range. Works in combat.
- Minimal or Blizzard-style icons, outlined countdown numbers, and a mana bar that glides.
- Welcome tour on first install and a "What's new" window after updates (never during a fight).
- Settings split into a page per part of the HUD, with a tooltip on every option. Resetting
  positions or a profile asks first.
- Key bindings under Key Bindings > AddOns: unlock, quick settings, all settings.
- Share a profile as a text string and import someone else's as a new profile.
- German, French and Spanish translations of the menus, settings and welcome tour.
- `/fd status` and the probe report Forever Druid's own CPU use when the game's profiler is on.

**New macros**
- FD Reshift: powershift whatever form you're in. A hidden secure button remembers your last form
  (Blizzard's state driver, works in combat), so the second press of a two-press powershift goes
  back into Cat or Bear, whichever you came from.
- FD Bear Rejuv: out of Bear Form, Rejuvenation, back into Bear Form, by pressing one key; it waits
  out the global cooldown before shifting back.

**Changed**
- The addon is now called Forever Druid in the AddOns list, settings, key bindings and chat. Its
  folder is still `ForeverDruid`, so your settings and macros carry over.
- Licensed under the Apache License 2.0 (was MIT).

**Removed** (Forever can't support them, confirmed from play data)
- The energy tick row and the tick spark on the energy bar: Forever's energy refills
  continuously, so there are no ticks to time.
- Next ability: Forever doesn't offer Blizzard's rotation helper.
- Their saved settings are cleared from your profiles.

**Fixed**
- Existing FD macros weren't being updated: the game stores macro text with a trailing line
  break, so every saved FD macro looked "edited by you" and was left alone (FD Shift Cat kept the
  old version that drops you to caster form). Text is now compared ignoring line endings.
- Reminders can be dismissed. Trainer, class-quest and talent reminders clear with a click (the
  trainer one returns at the next even level, a quest at your next level, talents when the count
  changes); buff, reagent and ley line reminders hide for 30 minutes on right-click, which never
  casts.
- FD macros no longer depend on a form change taking effect within one key press, which Forever's
  client doesn't do reliably. FD Shift Cat / Bear only shift you in (they could leave you in
  caster form). Caster-spell macros drop your form and stop if you're still shifted (one press or
  two, never an error). FD Prowl is now Cat Form, then a Prowl toggle. New FD Powershift and FD
  Opener (Ravage). Form numbers come from your stance bar and follow new forms.

## 0.4.0

**New**
- Minimap button. Left-click opens quick settings: turn any part of the HUD on or off, HUD size,
  fading out of combat, hide while mounted, mana bar text and forms, which reminders you get
  (Thorns never / in Bear Form / always), profiles, reset positions. Right-click unlocks the HUD
  for moving, shift-click opens all settings. Drag it to move it round the minimap.
- The minimap addon menu entry opens the same quick settings.
- Hide the button from its own menu or the options; `/fd minimap` brings it back.

## 0.3.0

**New**
- The HUD arranges itself into one column under your character. Pieces that aren't showing take
  no room, so changing form no longer leaves gaps, and making something bigger pushes the rest down
  instead of overlapping.
- Drag any piece to move the whole column. Shift-drag one to give it a spot of its own; "Part of
  the stack" in the options puts it back.
- Options: turn automatic stacking off, and set the space between pieces. `/fd stack on | off`.
- `/fd reset` also puts every piece back in the column.

**Fixed**
- Omen of Clarity can't be cast on Forever, so a reminder for it would never clear. Reminders now
  skip any spell the spellbook marks as passive, and the probe records which spells those are.

## 0.2.0

Built from what the 0.1.0 probe recorded on a live Forever client (1.60.1.70790): your mana, rage
and energy are hidden from addons even out of combat, maximums and combo points are readable, and
auras are hidden in combat.

**New**
- Combo point pips under the HUD, turning red at five points.
- Buffs & procs row: Clearcasting, Tiger's Fury, Barkskin, Nature's Grasp, Enrage, Frenzied
  Regeneration, Innervate, Dash and Nature's Swiftness, with timers.
- My effects on target: your DoTs on an enemy, or your HoTs on a friend, with timers that keep
  running in combat.
- Reminders are clickable: click Mark of the Wild, Thorns, Omen of Clarity or the ley line reminder
  to cast it.
- Thorns reminder in Bear Form (on by default); the all-forms Thorns reminder stays optional.
- Cooldown row: Faerie Fire (Feral), Feral Charge, Starfall, Force of Nature and Nature's Grasp,
  your Skyborne racials (Read Leyline, Walk on Air), countdown numbers, optional tooltips, and your
  own spells via `/fd cd add <role|all> <spell>`.
- Mana bar colours itself by mana level, can show a percentage, and marks what one shift costs.
- Profiles shared across characters: `/fd profile`.
- Full options panel (Options > AddOns > Forever Druid) with sliders for size and scale.
- Forever Druid in the minimap addon menu: left-click for options, right-click to unlock.
- Fade the HUD out of combat, and hide it while mounted, dead or on a taxi.

**Fixed**
- The energy tick timer couldn't learn on Forever because energy is never readable. It now works
  from the timing of energy updates and ignores the ones caused by your own casts.
- The Skyborne ley line reminder used the wrong spell name. It now uses Read Leyline (1259705) and
  the Attuned buff (1259691).
- Unlocking, locking and resetting positions are refused in combat instead of failing.

**Changed**
- Settings moved from per-character storage into profiles. Your 0.1.0 settings carry over.

## 0.1.0

First version: mana bar in Cat/Bear Form, energy tick timer, role-aware cooldown row, buff and
reagent reminders, Skyborne ley line reminder, and the diagnostic probe.
