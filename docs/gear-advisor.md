# Gear Advisor

Enter Dire Bear out of combat and type `/fd gear bear`. Hover a drop to compare it with
your current equipment. Hold **Shift before hovering** to see the breakdown. For example,
if you have 7.8% Hit against a target requiring 8%, an extra 1% buys only 0.2 percentage
points of accuracy. If that swap also takes you from 440 to 439 Defense against a level 63
enemy, the first warning is the loss of crit immunity. The estimated incoming crit chance
rises by 0.04 percentage points.

The original all-form tooltip is the default. `/fd gear` alone previews the dashboard.
`/fd gear classic` restores the default. Item tooltips and equipment comparison must both
be enabled to see the advice. Change the role, optional second verdict, target level
difference, detail keys, enchant comparison and display preferences on the main settings page.

## Which set to use

Run `/fd gear` followed by a role. A fixed choice stays put when you shapeshift.

| Role | What to look for |
|---|---|
| `bear` | Progression. Check crit exposure, avoidance, armor and health alongside frontal threat stats |
| `dungeon` | The same comparison against enemies at most two levels above you |
| `threat` | Frontal accuracy, AP, weapon DPS, haste and crit first, with survival losses visible |
| `health` | Physical effective health, health and crit safety, with avoidance and mitigation alongside |
| `hybrid` | Bear survival and threat plus Cat damage from behind |
| `cat` | Rear attacks. Expertise past the dodge threshold gets no further credit |
| `healer`, `balance` | Healing or spell damage, casting stats and mana sustain |
| `pvp` | Bear survival and Cat pressure. No PvE accuracy or crit immunity verdict |
| `fire`, `nature`, `frost`, `shadow`, `arcane` | A selected resistance plus Bear survival and threat |
| `auto` | Follow the HUD role. Unshifted Feral uses hybrid, undecided caster uses the original tooltip |

Use **Refresh** after changing form, gear, talents or buffs. The panel is a snapshot.
Hover comparisons update independently. A question mark means the value is unavailable.
With unit stats restricted the advisor shows readable raw item differences where possible.
Combat closes both windows and limits the advisor to the hovered item's readable stats.

## Read a swap

- An upgrade improves at least one relevant group without a loss in another measured stat.
  A strong upgrade improves multiple groups or also crosses a useful threshold.
  Mixed outcomes show a trade-off. A lost threshold takes priority over a positive score.
- Rings and trinkets have two possible replacements. A staff replaces the main and off hand
  together. To evaluate an off-hand item while using a staff, equip the intended one-hander first.
- The default uses actual links. **Compare with equal enchants** removes the permanent
  enchant ID from both links when computing differences. Projecting those differences on
  the current sheet assumes the existing enchant can be reproduced.
- Check warnings for a unique-equipped conflict, a changed set count, missing stats,
  extra armor, trinkets and use effects. A changed set count does not tell you which bonus
  activates. Some passive effects, weapon stats and restrictions may be absent from the API.
- `/fd gear scan` checks the backpack and four regular bags on demand. It lists clear upgrades
  by replacement and counts incomplete comparisons. It never equips anything. Mixed results
  and threshold losses are left for manual review.

## Keep more than one set

1. Equip your raid tank set, enter Dire Bear and run `/fd gear save bear`.
2. Change to your Cat setup and run `/fd gear save cat`. Use `healer` or a resistance role
   the same way. Saving again for a role replaces that snapshot.
3. Hold **Alt before hovering** for short verdicts against saved sets. Add **Shift** for
   the full breakdown. A second role chosen in settings instead uses your current equipment.
4. Use `/fd gear delete cat` to remove the Cat snapshot.

Each snapshot includes the form, talents, equipment, visible stats and buffs reflected in
the sheet at save time. The display flags different saved talents. It rejects snapshots
from a different character level or client build. Rates for the item comparison still come
from the current client. Save again with comparable buffs for important choices. Sets,
manual effects and weights stay with this character and are omitted from profile sharing.

## How the estimates work

The advisor starts with the current sheet and adds the item's contribution minus everything
it replaces. This keeps passive bonuses already on the sheet from being added twice. Rating
conversions come from the client. All changes in percentages are percentage points.

| Metric | Model |
|---|---|
| Dire Bear armor | At level 40+, 4.6 times the change in base item armor and Thick Hide armor, plus 2 per Agility. Extra armor is counted once and flagged for verification |
| Thick Hide | Each rank adds 1 base armor per Defense skill above 5 times your level. Only the change in eligible skill counts |
| Health and AP | Client health per Stamina, with 4% more Stamina per Heart of the Wild rank for Bear. Each Strength adds 2 AP, with 2% more Strength per rank for Cat. Cat also gets 1 AP per Agility |
| Incoming attacks | Defense changes dodge, enemy miss and incoming crit risk by 0.04 points per skill. Miss and crit start at 5% for equal skill. Defense can still improve avoidance and armor past crit immunity |
| Physical effective health | Maximum health divided by the fraction left after armor, using the client's attacker-level curve up to 75% reduction. Requires Bear form. Excludes avoidance, magic, bleeds, damage cooldowns and healing |
| Accuracy | Enemy skill minus Feral skill sets the miss and dodge thresholds. Attacks from the front can also be parried. Hit and Expertise are credited only for the remaining gaps |
| Auto-attack crit | Estimate after glancing, remaining miss and dodge, plus frontal parry and block. Assumes full additional 1.8-point aura suppression against bosses. Specials have different rules |

At level 60 with 300 Feral skill against level 63, the model gives 440 Defense for zero
ordinary incoming melee crit chance, 8% Hit, 6.5% Expertise for dodge and 14% for parry.
These are separate thresholds. They do not guarantee safety from other damage or predict
DPS, threat per second, healing per second or an individual encounter. The game may round
stats differently or apply other multipliers. Verify important swaps on the sheet.

The model follows the Forever [character sheet](https://github.com/Gethe/wow-ui-source/blob/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac/Interface/AddOns/Blizzard_UIPanels_Game/Camelot/PaperDollFrameStats.lua)
and WoWSims Forever's [melee tables](https://github.com/wowsims/forever/blob/e8b256906e33bcbfd9bc4af3ee9dc34d1b2371fb/sim/core/target.go),
[white crit calculation](https://github.com/wowsims/forever/blob/e8b256906e33bcbfd9bc4af3ee9dc34d1b2371fb/sim/core/character_sheet.go)
and [Thick Hide model](https://github.com/wowsims/forever/blob/e8b256906e33bcbfd9bc4af3ee9dc34d1b2371fb/sim/druid/talents_feral_combat.go).

## WoWSims and personal weights

`/fd gear export` opens a copy box. Paste the JSON into **WoWSims → Import → Addon**.
Only equipment, class and game flavor are included. Verify item IDs, enchants, random
suffixes and empty slots. Set your talents, buffs, rotation, position and encounter in
the simulator. Its importer may show a version warning because this is a gear-only export.

To show an optional linear estimate, use your own coefficients. For example,
`/fd gear weights hp=1 armor=0.2` values five armor like one health point. These numbers
are an example. Each new entry replaces all weights for the active role. `/fd gear weights clear`
removes the estimate. Use weights per **derived unit** rather than pasting raw rating weights.

| Keys | Unit |
|---|---|
| `hp armor defense bear cat dps mana spi mp5 healing damage` | One health, armor, Defense skill, Bear AP, Cat AP, weapon DPS, mana, Spirit, MP5, healing or spell damage |
| `crit haste dodge useHit rear parry spellHit spellCrit` | One percentage point. The three accuracy keys measure usable Hit, enemy dodge removed and enemy parry removed |
| `fire nature frost shadow arcane` | One point of that resistance |

A stale or incomplete estimate gets no numeric score. Recalibrate if your equipment, form,
talents, build, level, key sheet stats, enemy level difference or enchant mode change.
Custom points never override the safety warnings. Avoid weighting the same benefit twice.

For an effect with measured uptime, `/fd gear effect 12345 armor 1000 20` records one
manual effect for item 12345 and shows 200 average armor separately. Use an integer amount
and uptime from 0 to 100. Remove it with `/fd gear effect 12345 clear`. Temporary effects
do not count toward permanent defenses, weights or guaranteed effective health.

## Checks in the game

Compare a known single-stat swap before and after equipping it with identical buffs.
Check both ring slots and both hands, try a set piece and a trinket, then enter combat
with the dashboard open. Confirm the panel closes, the tooltip stops projecting stats
and advice returns after combat. Check a saved set after switching talents and after
`/reload`. Inspect the exported equipment in WoWSims before drawing conclusions.
