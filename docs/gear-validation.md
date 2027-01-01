# Gear Advisor validation checklist

Use the [player guide](gear-advisor.md) for the controls and assumptions.
The regression suite exercises a simulated Forever client. The right-hand column covers
checks that still require the game, a real combat log or the simulator UI.

| Requirement | Automated check | Check on a real character |
|---|---|---|
| Bear mitigation | Defense 439/440, avoidance, primary and bonus armor, Thick Hide, physical EH and minimums | Equip one item in Dire Bear with unchanged buffs. Compare the deltas under **Verify swap**. |
| Hit, Expertise and skill | 7.8% Hit against 8%, skill 300/301/305, frontal and rear attack tables, white crit | Confirm Feral skill and both accuracy fields on the sheet with and without Grovekeeper Armor. |
| Tank threat and survival | Independent raid mean, peak and DTPS calculations, crush and crit, magic resistance, rage and TPS by ability | Compare a stable portion of a fight with **Model**. Exclude phases with extra attacks or forced movement. |
| Cat and hybrid | AP, crit, attack position, white attacks, Shred and combo generation | Compare each form with its own saved baseline. Use WoWSims for a complete rotation. |
| Restoration, Balance, PvP and resistances | All 14 role panels, Intellect scaling, healing and spell Hit, school and level choices | Verify buffed mana, spell power and resistances. The PvP score does not model an opponent. |
| Item and loadout comparisons | Both hands, twin slots, identical spare items, unique categories, minimums, cap recovery and large searches | Check actual eligibility and item links. A bounded search retains 64 paths per stage. |
| Sets and temporary effects | Grovekeeper set thresholds, Mark of the Chosen uptime, Force of Will and on-use HP outside floors | Confirm observed buff IDs and timing. Review unpriced, shared-cooldown and encounter-specific effects. |
| Upgrade sources and enchants | Every catalogue row decodes. Both factions and all 17 inventory slots are ranked. Phase, weapon and enchant restrictions are checked. | Check availability on the realm, personal quest eligibility and actual rolls. |
| Tooltips and loot | Default tooltip, optional second role, saved sets, off-spec advice, unavailable stats and blocked combat actions | Try Shift, Alt, combat entry, a loot roll outside combat and a reload. The add-on takes no roll action. |
| WoWSims and personal weights | Equipment ordering, enchant IDs, active talent ranks, rating versus percentage units and invalidated imports | Inspect imported equipment, talent ranks, buffs and rotation before using EP. |
| Verification and history | Post-swap comparison, duplicate equipment events, threat transitions, 30-record limit and clearing | Verify local persistence across logout. Check whether threat status is readable in the encounter. |
| Offline log import | Synthetic Classic, modern and advanced layouts, energize offsets, swing duplicates, midnight and bad input | Compare the numeric summary to a single known fight before calibrating. |
| Restrictions and responsiveness | Hidden stats and links, search cancellation, obsolete result dismissal and combat window closure | Check for UI errors and frame-time impact in a full raid with a large inventory. |

## Reference calculations

- The default raid target uses 5,085.15 base damage, 337.47 AP, a 1.05 melee modifier
  and a 0.116 damage spread. The mean is
  `5085.15 × (1 + 337.47 × 0.00143 / 1.05 + 0.116 / 2) = 7717.23`.
  The high roll uses the full spread and gives 8,012.17 before armor.
- At level 60 facing level 63, a sheet with 440 Defense and 34% dodge has
  10% enemy miss and 33.4% adjusted dodge in this model. With zero crit exposure and
  15% crush chance the expected physical multiplier before armor is
  `1 − 0.434 + 0.5 × 0.15 = 0.641`.
- At 300 Feral skill the target's skill advantage is 15. Increasing skill to 301 moves
  the estimated Hit threshold from 8% to 7.8%. Expertise still has separate front and rear limits.
- Mark of the Champion (#23206) adds 150 AP against demons or undead. The comparison
  adjusts threat against those enemies without predicting an extra 150 permanent sheet AP.

The generator and checks use [WoWSims Forever at e8b2569](https://github.com/wowsims/forever/tree/e8b256906e33bcbfd9bc4af3ee9dc34d1b2371fb).
The key references are the [attack tables](https://github.com/wowsims/forever/blob/e8b256906e33bcbfd9bc4af3ee9dc34d1b2371fb/sim/core/target.go),
[enemy swing function](https://github.com/wowsims/forever/blob/e8b256906e33bcbfd9bc4af3ee9dc34d1b2371fb/sim/core/attack.go),
[constants](https://github.com/wowsims/forever/blob/e8b256906e33bcbfd9bc4af3ee9dc34d1b2371fb/sim/core/constants.go),
[form weapon damage](https://github.com/wowsims/forever/blob/e8b256906e33bcbfd9bc4af3ee9dc34d1b2371fb/sim/druid/forms.go),
[rage model](https://github.com/wowsims/forever/blob/e8b256906e33bcbfd9bc4af3ee9dc34d1b2371fb/sim/core/rage.go) and
[Pawn export](https://github.com/wowsims/forever/blob/e8b256906e33bcbfd9bc4af3ee9dc34d1b2371fb/ui/features/import-export/exporters/pawn_ep.ts).
The log converter follows the [damage](https://wowcoach.gg/docs/combat-log/damage-and-healing) and
[resource](https://wowcoach.gg/docs/combat-log/metadata-events) field layouts. Log formats vary by client build.

## Reproduce the checks

Run from the repository root. For catalogue regeneration provide a separate WoWSims
checkout at the pinned commit as described in [development](development.md#updating-gear-advisor-data).

```sh
luacheck ForeverDruid
luacheck tests
lua tests/run.lua
python3 -B tests/test_gear_import.py
bash scripts/package.sh
```

Confirm that the release archive contains one top-level `ForeverDruid` folder, every Lua
file listed in its TOC and no development probe.
