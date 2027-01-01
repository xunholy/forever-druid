# Commands and key bindings

`/fd` and `/foreverdruid` do the same thing. `/fd` or `/fd help` prints a short list in game, and a
mistyped command suggests the closest one.

## Everyday

| Command | Does |
|---|---|
| `/fd config` | Open the settings (Options > AddOns > Forever Druid) |
| `/fd style` | Choose how you play (levelling, Feral, tank, healer, Balance) |
| `/fd <part>` | Open that part's settings, e.g. `/fd mana`, `/fd macros`, `/fd cooldowns`, `/fd energy` |
| `/fd unlock` / `/fd lock` | Unlock the HUD to move it, lock it again (not in combat) |
| `/fd reset` | Every piece back to its default place and back in the column |
| `/fd grid` | Alignment grid while unlocked, on or off |
| `/fd minimap` | Show or hide the minimap button |
| `/fd status` | Your form, talent line, role, CPU use and which parts are on |
| `/fd tour` | Show the welcome tour again |
| `/fd whatsnew` | Show the latest release notes |

## Layout and parts

| Command | Does |
|---|---|
| `/fd stack on` / `off` | Automatic stacking of the HUD column |
| `/fd toggle <part>` | Turn one part on or off |

Part names for `/fd toggle`: `manabar`, `powerbar`, `fsr` (five-second rule),
`powershift`, `cooldowns`, `buffs`, `targetauras`, `reminders`, `alerts`, `party`,
`aggroradius`, `killmarker`.

## Cooldowns

| Command | Does |
|---|---|
| `/fd cd add <role> <spell>` | Track an extra spell for a role: `cat`, `bear`, `balance`, `healer`, `feral`, `caster` or `all` |
| `/fd cd remove <role> <spell>` | Stop tracking it |
| `/fd cd list` | Show the spells you've added |

## Macros

| Command | Does |
|---|---|
| `/fd macros` | List the FD macros and their state |
| `/fd macros on` / `off` | Turn macro management on or off (off deletes the FD macros Forever Druid made, not ones you edited) |
| `/fd macros sync` | Bring the macros up to date now |
| `/fd macros restore` | Overwrite FD macros you edited with Forever Druid's version (asks first) |

## Spell ranks

| Command | Does |
|---|---|
| `/fd ranks` | Show whether it's on and which spells you keep downranked |
| `/fd ranks on` / `off` | Keep action bars on your highest ranks |
| `/fd ranks now` | Upgrade lower ranks on your bars right now |
| `/fd ranks keep <spell>` | Leave that spell at whatever rank you put on your bars |
| `/fd ranks unkeep <spell>` | Keep it at the highest rank again |

## Profiles

| Command | Does |
|---|---|
| `/fd profile` | Show your profile and the others |
| `/fd profile use <name>` | Use (or create) a profile on this character |
| `/fd profile copy <name>` | Copy another profile's settings into yours |
| `/fd profile reset` | Reset your profile to the defaults |
| `/fd profile delete <name>` | Delete another profile (not the one you're using) |
| `/fd profile export` | A text string of your profile, to share |
| `/fd profile import` | Paste a profile string; it's added as a new profile |

## Gear Advisor

Open the [comparison guide](gear-advisor.md) for the role list, formulas and weight units.

| Command | What it does |
|---|---|
| `/fd gear` | Open or refresh the current snapshot without changing the tooltip |
| `/fd gear help` | List comparison roles and commands |
| `/fd gear bear` | Set a role and open the panel. Substitute another role, `auto` or `classic` |
| `/fd gear save [role]` | Replace this character's saved snapshot for a role |
| `/fd gear delete <role>` | Remove a saved snapshot |
| `/fd gear compare [role]` | Compare the saved sheet and equipment with your current set |
| `/fd gear priorities` | See what individual stat increases buy on your current gear |
| `/fd gear talents` | Inspect active ranks and the simulator talent string |
| `/fd gear encounter onyxia` | Load a fight preset. Use `encounter` to list choices or `encounter auto` to reset |
| `/fd gear scenario hit=5000 swing=3` | Set average swing damage and timing. Optional fields include `peak=5500 crush=15 mob=demon`. Use `scenario clear` to reset |
| `/fd gear model` | Inspect damage, unhealed time, burst, ability threat and rage estimates |
| `/fd gear minimum hp=8000 hit=6` | Require totals for this role. Use `minimum` to view and `minimum clear` to reset |
| `/fd gear scan` | Rank single-item upgrades from the backpack and four regular bags |
| `/fd gear optimize` | Find a combination of equipped and bag items that preserves caps and minimums |
| `/fd gear phase 2` | Include phase 2 sources. Use `phase 1` to reset |
| `/fd gear bis [slot] [phase]` | Find ranked alternatives and known sources, for example `bis main 2` |
| `/fd gear enchant [slot] [phase]` | Compare possible enchants with the current one |
| `/fd gear stop` | Stop the current search |
| `/fd gear loot on` | Enable local roll suggestions. Disable with `loot off` |
| `/fd gear check` | Verify the prediction after your next swap |
| `/fd gear record on` | Record swap and threat history locally. Disable with `record off` |
| `/fd gear history` | View the last 30 records. Remove with `history clear` |
| `/fd gear export` | Copy equipment and talents into WoWSims |
| `/fd gear import` | Paste a WoWSims Druid Pawn EP scale |
| `/fd gear measure` | Paste numeric observations. Remove the calibration with `measure clear` |
| `/fd gear weights hp=1 armor=0.2` | Set personal weights for the current role and gear. Remove with `/fd gear weights clear` |
| `/fd gear effect 12345 armor 1000 20` | Annotate item 12345 with 1,000 armor at 20% uptime. Remove with `/fd gear effect 12345 clear` |

## Diagnostics

| Command | Does |
|---|---|
| `/fd probe` | Development version only (not in release downloads): record a snapshot of what the client lets the addon read, and print a summary. Saved on `/reload` or logout |
| `/fd pulls` | What the aggro radius has learned: pulls logged, mobs measured, your measured base radius, and anything the client hid |
| `/fd pulls reset` | Clear the pull log and every radius learned from it |
| `/fd kill` | What the kill marker counts on your target, and the tick sizes it has learned |
| `/fd kill reset` | Forget every learned tick size |

## Key bindings

Under **Key Bindings > AddOns > Forever Druid**:

- **Unlock / lock the HUD**
- **Minimap menu**
- **All settings**
