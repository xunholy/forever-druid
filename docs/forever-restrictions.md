# How Forever Druid works on Forever

WoW Forever runs on the modern (Midnight) game client with Classic gameplay. That client keeps a lot
of combat information away from addons. This page explains what's hidden, how Forever Druid still
shows it, and what no addon can do on Forever. It's why some familiar druid addons don't work
here, and why a few Forever Druid features are thresholds you tune rather than exact numbers.

## Hidden values

Some numbers reach addons as **hidden values**. An addon can hand a hidden value to one of the
game's own widgets (a bar, a text label, a cooldown spiral, an icon's transparency) and the game
draws it. What the addon can't do is look at it: compare it, do arithmetic on it, test it, or turn
it into text. Any attempt raises an error.

Forever Druid's probe recorded this on the launch client (1.60.1, build 70790):

| Information | Readable by addons? |
|---|---|
| Your mana, rage and energy | Hidden, **even out of combat** |
| Your maximum mana, rage and energy | Readable |
| Combo points | Readable |
| Your buffs and debuffs | Readable out of combat, hidden in combat |
| Spell cooldowns | Readable out of combat, hidden in combat |
| A target's health | Hidden (per the client's API documentation) |
| The combat log | Restricted (per the client's API documentation) |

## How Forever Druid shows hidden things

**Hand the value straight to a widget.** The energy, rage and mana bars and the numbers on them take
the hidden value as it is, and the game draws it. Cooldown spirals use the client's "duration objects", which draw
correctly in combat (the probe recorded zero failures).

**Let the game decide, with a curve.** The client can evaluate a hidden percentage against a curve
the addon supplies, and pass the result, still hidden, to a widget. Forever Druid uses that for any
"show this below X%" feature:

- the mana bar's colour and percentage
- the shift pips (one curve per pip, stepping at one, two, three... shifts' worth of mana)
- the Powershift cue: an outer frame faded by an "energy is low" curve, an inner frame faded by a
  "mana covers the shift" curve. The game multiplies the two transparencies, so the cue only shows
  when both are true. Forever Druid never learns either answer.
- "Let it bleed" (the target's health under your threshold)
- the Innervate hint (a healer's mana under about a third)

**Describe the row and let the game fill it.** In combat an addon can't list auras at all: asking
raises an error, and asking about one spell returns nothing. The client has a frame for this, the
aura container. The addon says whose auras, which spells and what a button looks like; the game
picks the auras and shows, hides and times the buttons, and never tells the addon what's there. The
target row, buffs, proc alerts and HoT tracker are all containers. Two features come from laying them
out cleverly:

- *Missing debuffs:* the "missing" icon is always there, and a one-aura container sits exactly on
  top. When the debuff is up, its icon covers the missing one.
- *"Let it bleed":* the message is part of a button that exists only while one of your DoTs is on the
  target, inside a frame faded by the target's health.

Containers match spell IDs, not names, and every rank has its own, so Forever Druid lists all the
ranks it knows (`ForeverDruid/Auras.lua`).

**Use the client's own yes/no answers.** "Is this spell usable?", "is the target in range?" and
"am I short on power?" come back as hidden booleans. The game can colour a texture from a hidden
boolean, which is how the cooldown icons' dim, blue and red tints work in combat.

**Check, then stay quiet.** Threat status is readable, so the aggro and Growl warnings use it, but
they check each time and show nothing if the answer is ever hidden or could be about another mob.

### Aggro radius

There's no aggro-radius API, and Forever gives addons enemy distances only as brackets, from range
checks such as "is this spell in range" (through LibRangeCheck-3.0, whose Forever support handles
hidden unit IDs). Enemy levels, attackability, reaction and combat state are readable on
nameplates, and so are debuffs on a mob out of combat, which is how Soothe is counted. The radius
itself is learned from pulls on this client, so it reflects Forever's server rather than any
private-server database.

## What no addon can do on Forever

- **Exact "will this bleed kill it" or time-to-die.** That needs the target's health as a number
  and the rate it's falling. Addons get neither. "Let it bleed" is the closest possible version.
- **Swing timers, threat meters, damage meters.** These are built on the combat log, which Forever
  restricts for addons.
- **Rotation helpers.** Anything that checks "energy above 40" or "Rip has under 2 seconds left"
  in Lua errors on Forever, which is why MaxDps throws constant errors here. Blizzard's own
  rotation helper, which does the maths inside the game, isn't offered on Forever either.
- **Energy tick timers.** Forever's energy refills continuously, not in two-second ticks, so
  there's nothing to time.
- **Exact shift counts.** Shift pips can show you have "at least three", but the addon can't read
  that number back to, say, write it in chat.

## Confirmed in game

From probe snapshots and bug logs on the launch client:

- the visibility table above
- cooldown spirals from duration objects (zero failures)
- talent points per tree, Skyborne spell IDs, Omen of Clarity being a passive rather than a buff
  you cast
- energy refilling continuously (no ticks), and Blizzard's rotation helper not being offered
- threat status being readable in combat, and the threat percentage not
- listing auras failing in every combat snapshot, Clearcasting included
- Furor missing from the spellbook, which is why talents are read from the talent tree
- several sessions with Forever Druid enabled and no errors from it

**Not yet seen in a real session** (built and tested against a model of the client, awaiting play):

- whether the curve-based features draw as intended
- the usable, power and range tints
- the aura containers: target row, buffs, proc alerts, HoT tracker, missing debuffs, "Let it bleed"
- the aggro and Growl warnings

The probe records each of these, so the next round of fixes comes from real data. If you play a
druid on Forever and run the development version, sharing your probe file helps; see [reporting a bug](troubleshooting.md#reporting-a-bug).

## Since launch

Checked on 22 December 2026 against Blizzard's hotfix notes (through 18 December) and the Warcraft
Wiki's API change lists. Nothing here has been re-run through the probe; it's a reading of the
notes against the code.

- **The client is still 1.60.1, interface 16001.** Blizzard has shipped newer builds of it (71542 is
  the latest seen here), all with the same interface number, so the TOC is current.
- **1.60.2 is on the test realm as interface 16002**, with the Hardcore ruleset. Its API changes
  remove `C_Navigation`, `Minimap:UpdateMouseoverAtPoint` and the old Taxi and Tabard frame
  functions, and make `UnitFullName` and `UnitNameUnmodified` hidden where `UnitName` already is.
  Forever Druid uses none of them. The TOC needs 16002 added when 1.60.2 goes live.
- **Realm names are going blank.** Blizzard has said `GetRealmName` will return an empty string on
  Forever. Settings are keyed by character name and realm, so Forever Druid now reuses the key it
  already saved for a character when the realm comes back empty.
- **Stamina gives 15 health a point (was 10) past the first 20,** from 1 December. The item
  tooltip takes health per Stamina from the client (`UnitHPPerStamina`) instead of assuming a
  figure. Whether the client's answer followed the hotfix hasn't been checked in game:
  `/dump UnitHPPerStamina("player")` shows it.
- **Balance talents were renamed and reworked** on 25 November (Improved Wrath is Starlight
  Wrath, Improved Moonfire is Moon and Stars, Moonfury became Dreamstate), and bear threat and
  mitigation were retuned on 7 December. Forever Druid doesn't name any of those talents and
  holds no threat or damage figures, so neither changes anything it shows.

## Where the facts come from

- **Probe:** Forever Druid's probe records what the live client allows. Its file is described in
  [troubleshooting](troubleshooting.md#the-probe-file).
- **Forever's client data:** spell effects (such as which spells change a mob's detection range)
  come from Forever's own game data as published on [wago.tools](https://wago.tools) under the
  product `wowf`.
- **API documentation:** API behaviour was checked against Blizzard's interface source for Forever
  (the `forever` branch of the community mirror at
  [Gethe/wow-ui-source](https://github.com/Gethe/wow-ui-source)), which includes the client's API
  documentation. That's where "hidden returns", "restricted" and "allowed with hidden arguments"
  come from.
