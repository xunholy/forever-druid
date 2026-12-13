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
| `/fd profile use <name>` | Use (or create) a profile on this character; `/reload` to apply |
| `/fd profile copy <name>` | Copy another profile's settings into yours; `/reload` to apply |
| `/fd profile reset` | Reset your profile to the defaults; `/reload` to apply |
| `/fd profile delete <name>` | Delete another profile (not the one you're using) |
| `/fd profile export` | A text string of your profile, to share |
| `/fd profile import` | Paste a profile string; it's added as a new profile |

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
- **Quick settings menu**
- **All settings**
