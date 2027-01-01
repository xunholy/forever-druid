# Gear Advisor for WoW Forever

## Decide what to wear

1. Shift into Dire Bear out of combat. Run `/fd gear bear` and choose **Priorities**.
   Look at how much Hit actually helps, your incoming crit chance and your physical effective health (EH).
2. Choose **Encounter** for a particular fight and **Model** to inspect its assumptions.
   For a dungeon pull, use `/fd gear dungeon`. For time spent tanking and attacking from behind, try `/fd gear hybrid`.
3. Set any minimums you need. For example, `/fd gear minimum hp=8000 defense=440 hit=6` requires
   all three at once. Those are example requirements, not universal raid entry targets.
4. Hover an item. Hold **Shift before hovering** for projected totals, effects and the breakdown.
   **Scan bags** ranks individual upgrades. **Optimize** looks for combinations.
5. Use **Verify swap** before equipping a recommended change yourself. Keep your form, talents
   and buffs the same. Review the predicted and actual changes under **History**.

The original all-form tooltip is the default. `/fd gear` previews the dashboard and
`/fd gear classic` restores the original tooltip. Enable item tooltips and comparison
in Settings. Select a second role there and change the detail keys, enemy level difference,
warnings, scores and enchant assumptions. A fixed role stays selected when you shift.
The panel refreshes after gear, stats, form, talent and aura changes.

Combat closes the panels, stops searches and limits the tooltip to readable item data.
A question mark signals an unavailable value. When the game hides unit stats outside combat,
you may still see raw item differences. The advisor never equips items, rolls, trades, casts,
uploads data or sends its recommendations to the group.

## Read the verdict

Against a level 63 target at level 60 with 300 Feral skill, the estimated thresholds are
440 Defense, 8% Hit, 6.5% Expertise for dodge and 14% Expertise for parry. At 7.8% Hit,
another 1% removes only 0.2 percentage points of miss. If that swap also moves Defense
from 440 to 439, the advisor warns about losing crit immunity even with a positive score.
The estimated ordinary incoming melee crit chance rises by 0.04 percentage points.

- **Upgrade** means at least one relevant stat improves without a measured loss.
  Multiple improving groups or a useful threshold gain can produce **Strong upgrade**.
- **Prefer drop** and **Keep equipped** identify a trade-off using the role score.
  Close calls within 0.05 points remain trade-offs. Look for exactly what you lose.
- Minimums and lost caps take priority. Missing conversions, unresolved restrictions or
  unknown effects keep an item out of automatic recommendations. Check the actual tooltip.
- Rings and trinkets give separate choices. A staff removes both hands. An individual
  off-hand comparison needs a one-hander first. Optimize can plan both changes together.
- By default the comparison uses both actual item links. **Compare with equal enchants**
  removes their permanent enchant IDs and assumes you can reproduce your current enchant.
  Leave it off to measure what happens if you equip the item as it is.

### Role scores

**Priorities** (`/fd gear priorities`) changes one stat at a time against the current sheet.
Each row shows its increment. Compare equivalent amounts when deciding between two items.
The default level 60 feral score blends percentage changes in the outcomes below.
These proportions are defaults chosen for different goals. A personal EP scale replaces the blended score.
A positive point is a preference, not a promised percentage increase in DPS.

| Role | Mixed EH | Unhealed survival time | Bear threat | Cat damage |
|---|---:|---:|---:|---:|
| `bear` for progression | 50% | 35% | 15% | 0% |
| `health` for survival | 85% | 15% | 0% | 0% |
| `dungeon` for packs, up to two levels higher | 25% | 25% | 50% | 0% |
| `threat` | 10% | 10% | 80% | 0% |
| `hybrid` | 28% | 22% | 20% | 30% |
| `cat` attacking from behind | 0% | 0% | 0% | 100% |
| `bear` with the `farm` encounter | 15% | 10% | 75% | 0% |
| `bear` with the `adds` encounter | 25% | 20% | 25% | 30% |

The five resistance roles (`fire`, `frost`, `nature`, `shadow`, `arcane`) start with Bear
and add half the percentage change in magic EH. `healer` considers healing, crit, haste,
mana, MP5 and Spirit. `balance` weighs spell damage, Nature and Arcane, spell accuracy, crit,
haste and sustain. `pvp` combines health, armor, dodge, Cat AP and crit without PvE cap warnings.
`auto` follows the HUD role. Unshifted Feral uses hybrid and an undecided caster keeps the original tooltip.

Use the intended form for totals. The hybrid estimate uses one sheet as a common baseline.
Outside Bear, the survival comparison falls back to health, armor and avoidance changes.
Save a real Cat set for Cat totals. Abilities use max-level assumptions. For levelling,
give more weight to the raw changes and character sheet.

## Configure encounters and minimums

`/fd gear encounter auto` uses `raid` by default, `trash` for dungeons and `magic` for
resistance roles. Choosing another preset clears scenario overrides. Enemy level difference
comes from Settings. Values below are planning inputs. Normal swings are pre-mitigation.
The first three presets use the simulator's tuned attack power, base swing damage and
damage spread. The columns show the mean and peak damage of a normal hit before armor.
Average incoming damage uses the mean. The two-hit burst check uses the peak.
The magic column is an assumed raw damage rate **per second** across the pull.
Special attacks, boss phase transitions and parry haste are outside this simple model.

| Preset | Targets | Mean / peak swing | Seconds per swing | Magic |
|---|---:|---:|---:|---|
| `raid` | 1 | 7,717 / 8,012 | 3 | 0 |
| `onyxia` | 1 | 7,042 / 7,309 | 2.5 | 300 Fire |
| `umbrinoth` | 1 | 5,954 / 5,954 | 2 | 344 Fire plus a 2,418 Shadow burst |
| `physical` | 1 | 6,200 | 2.5 | 0 |
| `magic` | 1 | 1,800 | 2.5 | 900 Shadow |
| `trash` | 4 | 1,450 | 2 | 70 Nature |
| `farm` | 1 | 2,500 | 2 | 0 |
| `adds` | 2 | 2,300 | 2.4 | 120 Arcane |

Use `/fd gear scenario hit=5000 swing=2.5 magic=350 school=fire targets=2` to tune a preset.
Here `hit` sets both mean and peak unless a custom `peak` is set. The peak is at least
the mean. For a non-crushing enemy use `crush=0`. For a particular creature type use
`/fd gear scenario mob=demon`. The other choices are `beast`, `dragonkin`, `elemental`,
`giant`, `humanoid`, `mechanical`, `undead` and `unknown`. Conditional AP and spell
damage count against matching enemies and stay off the permanent sheet.
Other inputs include enemy `armor` (3,731),
`duration` in seconds (180), `bleed` uptime (100%), resistance `piercing` (0) and
one Shadow `splash` for the burst calculation (0 except Umbrinoth).
Use `/fd gear scenario clear` to return to the preset.

`/fd gear minimum` displays thresholds for the active role. Set `hp`, `armor`, `defense`,
`eh`, any resistance school, or percentages for `hit`, `exp`, `avoid` and `dodge`.
Here `hit` is your melee Hit percentage. Set a field to zero to disable it.
`/fd gear minimum clear` resets only this role. A floor needs a readable projected total.
A minimum below an already reached cap still protects that cap.

## Find upgrades

- **Scan bags** checks the backpack and four regular bags once per distinct link.
  Positive trade-offs can appear alongside simple upgrades.
- **Optimize** considers all readable replacements in those bags and your equipped set.
  It can replace two pieces that only work together. For instance, a higher-Stamina helmet
  that drops Hit can work with a belt that restores it. Each physical copy can be used once.
  The final loadout must satisfy known unique groups, hand restrictions, floors and existing caps.
  The character can already be below a threshold. A new floor is how to require reaching it.
- At up to 4,096 combinations before pruning, the search is exhaustive over the eligible
  options. Larger searches keep the best 64 paths per step and may miss a better combination.
  Skipped counts include invalid or incomplete branches. The search runs in small batches,
  stops if its inputs change and can be cancelled with `/fd gear stop`.
- **Best by slot** ranks single-slot candidates against your current gear. Use
  `/fd gear phase 2` or `/fd gear bis main 2` for all available data through phase 2.
  Phase 1 is the default. A result shows its phase, ID, source when known and score.
  Check the sign before farming. A negative alternative is worse on this comparison.
- **Enchants** uses the equipped item, the known existing enchant and applicable alternatives.
  Try `/fd gear enchant hands`. An unknown old enchant suppresses advice for that slot.
  Confirm profession, reputation, quest, crafting and other acquisition requirements yourself.

Use an inventory slot number or `head`, `neck`, `shoulder`, `back`, `chest`, `wrist`,
`hands`, `waist`, `legs`, `feet`, `ring`, `ring2`, `trinket`, `trinket2`, `main`, `off` or
`relic`. With a slot selected, the list shows up to eight alternatives. With no slot,
it shows up to two per slot. Use **Previous** and **Next** for longer lists.

The offline catalogue contains 2,662 selected pieces of Forever equipment, including
58 sets and 352 items with effect records. It uses the default variant and skips variable
rolls and area-dependent items in the shopping list. It filters by level and known faction
restrictions. The source and phase are from a pinned database. Your realm's availability,
specific rolls and character eligibility may differ. A catalogue entry alone does not
guarantee that an effect is modelled.

## Sets, procs and loot

- The second Grovekeeper Rage piece adds 7 Defense. The fourth adds 12 Expertise rating.
  Removing a piece can lose the bonus and cross a threshold. A multi-slot swap counts the
  final pieces together. Known utility effects are shown as notes. Conditional or unpriced
  bonuses may need manual review.
- On-use effects assume use on pull and on cooldown over the selected duration. For a proc,
  the estimate uses its rate, duration and internal cooldown. Chance-based estimates assume
  one eligible event per second or incoming swing cadence for supported defensive procs.
  Shared cooldowns, target restrictions and actual uptime can change the result.
  Approximate effect points are kept separate from permanent totals, floors and guaranteed EH.
- For a manual note, `/fd gear effect 12345 armor 1000 20` shows an average 200 armor
  for item 12345. It replaces automatic effect handling for that item and requires review.
  Remove with `/fd gear effect 12345 clear`.
- `/fd gear save bear` saves a snapshot. Equip your Cat or healing set and repeat with
  `cat` or `healer`. **Alt before hovering** compares saved sets. The optional second
  verdict uses a matching saved level and build when available, otherwise current equipment.
  `/fd gear compare cat` shows saved versus current stats and item changes.
  `/fd gear delete cat` removes that snapshot. Save again after changing level or build.
- `/fd gear loot on` enables local main-spec, off-spec or review prompts for readable
  out-of-combat rolls and item tooltips. Respect your group's loot rules. Use `loot off` to disable.

## What the model includes

The baseline is your current sheet. Only changes are applied, so existing passives are
already included. Rating conversions use the client. A stat change marked % is in percentage
points. Relative changes in outcomes like time to die and DPS are percentages.

| Metric | Calculation and assumptions |
|---|---|
| Armor | Multiply the change in base and bonus item armor plus Thick Hide by 2.8 for Bear or 4.6 for Dire Bear at 40+. Agility adds 2 armor separately. Flat effects stay separate. |
| Thick Hide | Each rank adds 1 base armor per Defense skill above 5 times your level. Only the change in eligible skill counts. |
| Health and AP | Client HP per Stamina with 4% more Stamina per Heart of the Wild rank for Bear. Strength adds 2 AP with 2% more Strength per rank for Cat. Cat gains 1 AP per Agility. |
| Defense | Each point changes dodge, miss and incoming crit risk by 0.04 points until capped. Equal-skill base miss and crit are 5%. Defense can still improve avoidance and armor beyond crit immunity. |
| Physical EH | HP divided by the fraction left after the client's armor reduction, capped at 75%. Excludes avoidance, bleeds, magic, healing and cooldowns. |
| Incoming damage | Average physical damage includes avoidance, crits and crushing swings. The default crush chance is 15% at a three-level disadvantage and zero below that. Avoidance and crits can push crushing blows off the table. Magic uses an average resistance reduction capped at 75%. Mixed EH weights health by physical and magic shares before avoidance. |
| Unhealed time and burst | HP divided by expected damage per second (DTPS). Burst margin subtracts two high physical swings, two seconds of average magic and any Shadow splash. Overlapping attacks, binary spells and actual mechanics can differ. |
| Outgoing attacks | Enemy skill versus Feral skill sets miss and dodge. Frontal attacks also face parry and block. White crit estimates include glancing and assume 1.8 extra points of aura suppression versus bosses. |
| Bear threat | A stationary, steady-state model with max-rank abilities, five Lacerate stacks when talented, Primal Bite on cooldown, Swipe on available globals up to three targets and rage-limited Maul queues. The breakdown includes white swings, Maul, Swipe, Bite, Lacerate and estimated threat from Blood Frenzy and Natural Reaction rage. Overflow is estimated from spending. |
| Cat pressure | Rear white attacks plus Shred at steady energy regeneration. Includes talent and weapon changes. Finishers, shifting, movement and a full rotation require simulation. |

## WoWSims, measurements and history

**WoWSims** (`/fd gear export`) opens a copy box for **Import → Addon**. It includes
the class, game flavor, equipment and talent string. Inspect IDs, enchants, suffixes,
empty slots and talent ranks. Check your buffs, rotation, position and fight in the simulator.
`/fd gear talents` lists the talent ranks read from the active build.

Choose **Import EP** (`/fd gear import`) and paste the Druid scale from **Export → Pawn EP**.
The advisor interprets the simulator's shown Hit, Crit, Haste, Dodge and Expertise coefficients
per percentage point. It clips excess melee accuracy for PvE and caps Balance spell Hit at 17% against a target three levels higher. The optional local converter
also accepts a WoWSims StatWeightsResult JSON file and converts stored EP into those units.

```sh
python3 scripts/gear-import.py weights.json --ep tps
python3 scripts/gear-import.py fight.txt --player Player-123-ABC --layout advanced --buff 21970
```

For the second command, use one fight excerpt with the exact local GUID or name.
Choose `classic`, `modern` or `advanced` to match the damage record layout.
The advanced layout expects a 19-field block on damage and energize events. The helper prints a numeric summary. It never uploads the log. Check that the elapsed time,
damage and swing counts make sense. It uses the first and last matching events, omits duplicate
landed mirrors and counts explicitly logged rage gains. Missing events can bias the numbers.
Threat cannot be recovered from damage alone. Supply a known TPS separately if available.

Paste the summary into **Measure** or type `/fd gear measure dtps=540 tps=820`.
**Model** compares matching observations to its estimates. Positive DTPS, TPS and rage
observations in Bear, or DPS in Cat, scale corresponding predictions proportionally.
A matching `proc` spell ID and `uptime` percentage override the uptime estimate for that buff.
Dodge, crit, miss and swing counts are observations. Use `/fd gear measure clear` to reset.

Alternatively enter derived-unit weights with `/fd gear weights hp=1 armor=0.2`.
This example values five armor like one health. Use any subset of the following keys.

| Keys | Unit |
|---|---|
| `hp armor defense bear cat dps mana spi mp5 healing damage` | Health, armor, Defense skill, Bear AP, Cat AP, weapon DPS, mana, Spirit, MP5, healing or spell damage |
| `crit haste dodge useHit rear parry spellHit spellCrit` | Percentage points. The three physical accuracy keys measure usable Hit, dodge removed and parry removed |
| `fire nature frost shadow arcane` | One point of that resistance |

A new scale replaces the role's weights. Its EP replaces the default score on complete
comparisons, while caps and minimums still take priority. `/fd gear weights clear` removes it.
Recalibrate when equipment, talents, form, level, build, key stats, encounter or enchant mode
change. Stale weights and observations are ignored.

**Verify swap** (`/fd gear check`) records one comparison after the next equipment change.
`/fd gear record on` opts into ongoing swap history and readable target threat transitions.
A loss counts a transition from tanking to a lower status on the same target. Hidden readings
and target changes break the sequence. This is not a threat meter. `/fd gear record off`
stops continuous recording. **History** keeps the last 30 local records including explicit
checks and imports. Use `/fd gear history clear` to clear the list. Saved sets, measurements,
history, minimums and weights stay on this character and are omitted from profile sharing.

## Sources and verification

The model follows Forever's [character sheet](https://github.com/Gethe/wow-ui-source/blob/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac/Interface/AddOns/Blizzard_UIPanels_Game/Camelot/PaperDollFrameStats.lua)
and WoWSims Forever's [melee tables](https://github.com/wowsims/forever/blob/e8b256906e33bcbfd9bc4af3ee9dc34d1b2371fb/sim/core/target.go),
[feral talents](https://github.com/wowsims/forever/blob/e8b256906e33bcbfd9bc4af3ee9dc34d1b2371fb/sim/druid/talents_feral_combat.go),
[spell and rank data](https://github.com/wowsims/forever/blob/e8b256906e33bcbfd9bc4af3ee9dc34d1b2371fb/sim/core/spelldata/spells_auto_gen.go),
[trinket rules](https://github.com/wowsims/forever/blob/e8b256906e33bcbfd9bc4af3ee9dc34d1b2371fb/sim/common/forever/items_trinkets.go)
and [equipment and encounter database](https://github.com/wowsims/forever/tree/e8b256906e33bcbfd9bc4af3ee9dc34d1b2371fb/assets/database).
The [validation checklist](gear-validation.md) maps each feature to automated coverage and live checks.

For a live check, compare one known swap with identical buffs, test both ring and hand slots,
cross a set threshold and inspect a trinket. Verify the actual ratings, armor and weapon DPS.
Enter combat with the dashboard open, check the tooltip restrictions, then try the saved set
after a talent swap and a reload. Confirm the exported gear and talents in the simulator.
