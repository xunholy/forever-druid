<p align="center">
  <img src="docs/icon.png" alt="Horde and Alliance crests over a Druid bear claw, with World of Warcraft Forever along the bronze rim" width="192" height="192">
</p>

<h1 align="center">Forever Druid</h1>

<h3 align="center">One druid addon for World of Warcraft: Forever, in place of the usual stack</h3>

<p align="center">A HUD that changes with your form: mana in Cat and Bear Form, energy, rage, your bleeds and HoTs.<br>
Built around what Forever's client lets addons read, which is less than Classic allowed.</p>

<p align="center">
  <a href="CHANGELOG.md"><img src="https://img.shields.io/badge/version-0.9.0-7b5fd0" alt="Version 0.9.0"></a>
  <a href="docs/forever-restrictions.md"><img src="https://img.shields.io/badge/WoW_Forever-interface_16001-c2572b" alt="WoW Forever, interface 16001"></a>
  <a href="docs/guide.md"><img src="https://img.shields.io/badge/class-druid_only-ff7d0a" alt="Class: druid only"></a>
  <a href="#licence"><img src="https://img.shields.io/badge/licence-Apache--2.0-3f6fd1" alt="Licence: Apache-2.0"></a>
</p>

<p align="center">
  <a href="#install"><b>Install</b></a>&emsp;
  <a href="docs/guide.md"><b>Player&nbsp;guide</b></a>&emsp;
  <a href="docs/commands.md"><b>Commands</b></a>&emsp;
  <a href="docs/troubleshooting.md"><b>Troubleshooting</b></a>&emsp;
  <a href="CHANGELOG.md"><b>Changelog</b></a>
</p>

> [!NOTE]
> **In playtesting on Forever's launch client.** Everything is covered by an automated test suite
> against a model of the client, but a lot of it is newer than any real play session. See
> [what's confirmed in game](docs/forever-restrictions.md#confirmed-in-game).

Forever Druid loads only on a druid on WoW Forever. On any other class or game version it loads
nothing.

## Features

### In Cat Form

- **Energy.** An energy bar under your character. Combo points stay on the game's own display.
- **Powershifting.** Pips show how many shifts your mana still covers, and a cue appears when
  energy is low and the shift is affordable.
- **Your bleeds.** Rake and Rip on the target with timers, and a hint to move on when a bleeding
  mob is nearly dead.

### In Bear Form

- **Rage and tanking cooldowns.** Enrage, Bash, Frenzied Regeneration and Feral Charge in one row.
- **Aggro warnings.** "Losing aggro!" when a mob turns to someone else, and "Growl missed" when a
  taunt doesn't take.
- **Missing debuffs.** A dimmed icon when Demoralizing Roar or Faerie Fire is off your target.

### Healing and Balance

- **HoT tracker.** Your HoTs on each party member, live in combat.
- **Hints.** Rebirth when someone dies, Innervate when a healer runs low.
- **Procs and upkeep.** Clearcasting and Nature's Grace alerts, a five-second-rule bar, and
  Moonfire and Insect Swarm warnings.

### In every form

- **Mana while shifted.** A mana bar that stays visible in Cat and Bear Form.
- **Aggro radius.** A marker on enemy nameplates that turns red when you're inside a mob's
  radius, and learns each mob's real radius from the ones that pull you.
- **Kill marker (optional).** How much damage your bleeds and DoTs still have to deal, marked on
  the target's health bar, with a skull when that's enough to kill it.
- **Reminders.** Click-to-cast icons for Mark of the Wild and Thorns, plus low reagents, trainer
  visits and unspent talent points. Optionally for party members missing a buff.
- **Tooltips.** Item stats turned into what they do for you in each form, compared with what
  you're wearing.
- **[Gear Advisor](docs/gear-advisor.md) (optional).** Try `/fd gear bear` to see if a drop
  would cost you crit immunity, how much Hit you could use and what happens to your physical
  effective health. Use `/fd gear priorities` to see what each stat buys you and `/fd gear optimize`
  to look for combinations across your bags. Compare a saved Cat or healing set, plan enchants
  and phase upgrades, and export gear and talents to WoWSims.
- **Macros, if you want them.** 47 druid macros kept up to date as you learn spells. Every one is
  off until you tick it.

## Install

1. Download the latest `ForeverDruid-*.zip` from [Releases](../../releases).
2. Extract the `ForeverDruid` folder into `World of Warcraft/_forever_/Interface/AddOns/`.
3. Start the game and tick Forever Druid in the AddOns list at character select. A `/reload`
   isn't enough for a first install.

On your first login it asks how you play (levelling, Feral, tank, healer or Balance) and sets
itself up for that.

## Using it

| Do this | To |
|---|---|
| Click the cat icon on the minimap | Open the settings, or move the HUD |
| Right-click it | Unlock the HUD and drag things, or lock it again |
| Shift-click it, or type `/fd config` | Go straight to the settings |
| Type `/fd gear` | Inspect stat priorities, compare sets, plan upgrades or copy gear and talents to WoWSims |
| Type `/fd` | List the commands |

Turn off other druid mana bars, which Forever Druid replaces. Rotation helpers such
as MaxDps don't work on Forever's client.

## Documentation

- [Player guide](docs/guide.md): every feature, what it shows and how to set it up
- [Commands and key bindings](docs/commands.md): all `/fd` commands
- [How it works on Forever](docs/forever-restrictions.md): what the client hides from addons, and
  what can't be done
- [Troubleshooting](docs/troubleshooting.md): when something doesn't show, and how to report a bug
- [Development](docs/development.md): code layout, tests, and rules for working with hidden values

## Reporting a problem

Open an [issue](../../issues/new/choose) with what you saw.
[Troubleshooting](docs/troubleshooting.md#reporting-a-bug) lists the two files that help, and what
to blank out before posting, since they name your characters and realm.

## Licence

Apache License 2.0. See [LICENSE](LICENSE) and [NOTICE](NOTICE).
