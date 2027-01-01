# Player guide

Everything Forever Druid does, roughly in the order you'll meet it. Settings live in
**Options > AddOns > Forever Druid**: a main page plus one page per feature. Hover any option for an
explanation. The [commands page](commands.md) lists the slash commands.

- [Getting started](#getting-started)
- [The HUD column](#the-hud-column)
- [Moving and arranging](#moving-and-arranging)
- [Cat Form](#cat-form)
- [Bear Form](#bear-form)
- [Caster form: healing and Balance](#caster-form-healing-and-balance)
- [Your target](#your-target)
- [Cooldowns](#cooldowns)
- [Buffs, procs and alerts](#buffs-procs-and-alerts)
- [Kill marker](#kill-marker)
- [Aggro radius](#aggro-radius)
- [Group play](#group-play)
- [Reminders and levelling](#reminders-and-levelling)
- [Macros](#macros)
- [Highest spell ranks](#highest-spell-ranks)
- [Item tooltips](#item-tooltips)
- [Working with the game's own](#working-with-the-games-own)
- [Profiles and sharing](#profiles-and-sharing)
- [Look and feel](#look-and-feel)

## Getting started

On your first login Forever Druid asks **how you play**: levelling, Feral damage, tank, healer or
Balance. Your choice switches on the parts that matter for it and off the rest, sets your
caster-form role and (if you tick the box) creates the matching macros. Then a short tour
shows where things are. Change your mind any time: **Choose how you play...** in the
settings, or `/fd style`.

The main settings page opens with **At a glance**: every part with an on/off box, a one-line status
("learning in Cat Form", "not offered by this client", "7 created") and a button to its own page.
`/fd <part>` jumps straight to a part's page, for example `/fd mana` or `/fd macros`.

## The HUD column

The combat HUD forms one centred column under your character. From top to bottom:

| Row | When it shows |
|---|---|
| My effects on target | Whenever you have a target |
| Energy / rage | Cat Form (energy) and Bear Form (rage) |
| Mana bar | Cat and Bear Form (caster form already has Blizzard's) |
| Five-second rule | Always, as a thin row; fills after you spend mana |
| Shift pips | Cat and Bear Form |
| Cooldowns | Always (optionally only in combat) |
| Buffs & procs | Whenever one of them is up |

A row that isn't showing takes no room, so the column closes up when you change form, and making
one piece bigger pushes the rest down rather than overlapping.

Separate from the column: **reminders** above your character, **alerts** just above the column,
and the **HoT tracker** to its left. The HUD can fade out of
combat (off by default) and hides while you're mounted, dead, on a taxi or in a vehicle. A faded
HUD comes back in full when you target an enemy or Prowl, before the fight starts.

## Moving and arranging

Right-click the minimap icon, type `/fd unlock`, or click **Move the HUD...** in the settings. Every
piece shows a green box with its name, filled with sample icons so empty rows have something to
place. A small bar at the top of the screen has **Done**, the grid, the sample icons and **Reset
positions**.

- **Drag any piece in the column** to move the whole column.
- **Shift-drag a piece** to pull it out and give it a spot of its own. Put it back with
  "Part of the stack" on its settings page, or `/fd reset`.
- **Hover a piece and use the arrow keys** to nudge it one pixel (Shift: ten).
- **`/fd grid`** shows an alignment grid with the screen centre marked.

**Right-click a piece** (while unlocked) for its own menu: its settings, hide it, change its size,
give it its own spot or put it back in the column, reset its position. Hovering a piece explains what it shows.

Click **Done** to lock it again, or right-click the minimap icon, or type `/fd lock`. A fight locks
it for you, and you can't unlock during one. Key
bindings for unlock, the minimap menu and the settings panel are under **Key Bindings > AddOns**.

**The minimap icon.** Left-click it for **All settings...** and **Move the HUD**; everything else is
in the settings window. Right-click goes straight to moving, Shift-click straight to the settings.
The same menu opens from Forever Druid's entry in the minimap addon menu. Drag the icon round the
minimap to move it. Hide it with **Show the minimap button** in the settings, or `/fd minimap`.

## Cat Form

**Energy bar.** Your energy, drawn by the client (addons can't read the number on Forever, but a
bar can display it). Forever's energy refills continuously rather than in two-second ticks, so
there's no tick to time.

**Combo points** are the game's own: on your target's portrait, and on the personal resource
display if you use it. Forever Druid doesn't draw a second set.

**Shift pips and the Powershift cue.** One pip per shift back into Cat Form your mana covers (up to
five). With the **Furor** talent, a "Powershift" cue appears in combat when your energy is at or
below the threshold you set (25% by default) and you can afford the shift. Your mana and energy stay hidden from the addon: the game
decides each pip and the cue itself. Thresholds are on the Powershift settings page.

**Mana bar.** Your mana while shapeshifted, coloured blue, orange under a quarter and red when
nearly out, with a mark at the cost of one shift back into your form.

**On your player frame too.** A second mana bar sits under the energy or rage bar on your player
frame in Cat and Bear Form, inside the frame's border: Forever's player frame already has the art
for a second power bar, and Forever Druid switches to it while the bar is showing and back when it
isn't. It follows the frame if you move or resize it. It and the HUD mana bar are switched on
separately on the Mana bar settings page, so you can run both, either or neither. Untick **Blend it
into the player frame** for a plain bar hanging under the frame, with its own height; either kind
can be nudged up or down.

**Let it bleed.** When your Rake, Rip, Pounce, Lacerate, Moonfire or Insect Swarm is ticking on an enemy below a health threshold (20% by
default), "Let it bleed - next target" appears above the target row. The game evaluates the
target's health; Forever Druid can't see it, so this is "nearly dead and bleeding", not a
guarantee. Tune the threshold on the target settings page.

## Bear Form

**Rage bar,** with Enrage, Bash, Frenzied Regeneration, Feral Charge and Barkskin on the cooldown
row. Shift pips and the Powershift cue work here too: with Furor, re-shifting gives 10 rage, and the
cue shows when rage is at or below 10%.

**Losing aggro.** In a group, "Losing aggro!" when someone is about to pull a mob off you, or just
after you lose one you were holding. Mobs another tank is meant to hold don't trigger it. Tick
"Also when solo" if you want it outside groups.

**Growl missed.** "Growl missed - taunt again!" when the mob still isn't on you shortly after a
Growl. It only speaks up when it's sure your target is the mob you taunted: not if another enemy was
under your mouse (FD Growl taunts that one first), and not if you've changed target since.

## Caster form: healing and Balance

Your caster-form role decides the cooldown row. By default it comes from your talents (a split
within two points counts as Feral, since that's usually a levelling druid); pick Healer, Balance
or Feral yourself under **Role** in the settings. Cat and Bear Form always use
their own role.

**Five-second rule.** Spending mana pauses your normal mana regeneration for five seconds. A thin
bar fills over those five seconds after each mana-costing cast.

**Healer:** Wild Growth, Nature's Swiftness, Swiftmend, Tranquility, Innervate and Rebirth on the cooldown row,
plus the [HoT tracker](#group-play).

**Balance:** Starfall, Force of Nature, Hurricane, Nature's Swiftness; Nature's Grace alerts;
warnings when Faerie Fire, Moonfire or Insect Swarm are missing from your target.

## Your target

**My effects on target** shows your DoTs on an enemy (Rake, Rip, Moonfire, Insect Swarm) or your
HoTs and buffs on a friend, with timers. The game draws them, so they keep up in combat.

**Debuffs to keep up.** In combat, a fixed spot to the left of the row for each debuff your role
should keep on an enemy: Faerie Fire (Cat), Demoralizing Roar and Faerie Fire (Bear), Faerie Fire,
Moonfire and Insect Swarm (Balance). While it's missing you see a dimmed red-framed icon; once it's
on, its real icon and timer take that spot. Another druid's Faerie Fire or a warrior's Demoralizing
Shout counts. A target immune to a debuff will keep showing it as missing.

## Cooldowns

The row shows cooldowns for your current role, limited to spells you know, plus the Skyborne
racials Read Leyline and Walk on Air. Each icon:

- flashes when its cooldown comes back
- dims when you can't use it right now
- turns blue when you're short on mana, rage or energy for it
- turns red when your target is out of range for it

These use the client's own checks, so they work in combat. Add your own spells with
`/fd cd add <role|all> <spell name>`, for example `/fd cd add bear Challenging Roar`.

## Buffs, procs and alerts

**Buffs & procs** shows Clearcasting, Tiger's Fury, Berserk, Barkskin, Enrage, Frenzied
Regeneration, Nature's Grasp, Innervate, Dash and Nature's Swiftness with timers, including ones you
gain mid-fight.

**Alerts** show Clearcasting and Nature's Grace as a large icon that flashes as they trigger. There's
no sound for procs: during a fight the game draws the buff but doesn't tell addons it arrived.
Losing aggro and a missed Growl can play one.

## Kill marker

Off by default; turn it on under **Kill marker** in the settings, or with `/fd toggle killmarker`.

It marks, on your target's health bar, how much damage your bleeds and DoTs still have to deal. If
the mob's health ends inside the mark, they will finish it without another cast, and a skull shows
on its portrait. It counts Rake, Rip, Pounce, Lacerate, Moonfire, Insect Swarm and Entangling
Roots, on each mob separately, so the mark is right when you come back to a mob you left bleeding.

Forever hides your target's health and debuffs from addons during a fight, so the kill marker
never reads either. It follows your own casts and the hits the game reports on the mob, and hands
its number to the game's own bars, which do the comparing.

Things to know:

- **It learns as you fight.** A spell's tooltip leaves out your attack power and spell power, so
  at first the mark runs short. After a fight or two it uses the real size of your ticks, taken
  from the hits themselves when the game shows them and from the game's damage meter when it
  doesn't. Sizes are kept per character, per spell rank, and for Rip per combo point count.
- **It calls a kill late sooner than early.** Crits aren't counted. A cast followed at once by a
  dodge, parry, miss or resist isn't counted, and a DoT that never ticks is dropped.
- **It only sees mobs on screen.** The game reports hits on your target, your focus and mobs with
  a nameplate. Turn on enemy nameplates to keep several mobs tracked; in instances, where the game
  hides which mob is which, they are what tells mobs apart.
- **English clients only.** The damage is read from the spell's tooltip wording.
- **Let it bleed** (in Your target) is separate and simpler: it shows below a health percentage
  whatever your DoTs have left.

`/fd kill` lists what it counts on your target and the tick sizes it has learned. `/fd kill reset`
forgets them, which is worth doing after a big change of gear if the mark looks wrong.

The method comes from the DoesItDie addon by Joe Greive, cut down to a druid's spells. If you run
DoesItDie as well, turn one of them off: they would draw over each other.

## Aggro radius

Every enemy nameplate gets a small dot and the mob's estimated aggro radius, such as `22y`. The dot
is red when you're inside that radius, orange when you might be, yellow when you're within 10 yards
of it (change the margin in its settings) and green when you're clear. Grey means the game gave no
distance reading. Friendly NPCs, enemy players, dead mobs
and neutral (yellow) mobs don't get one; neutral mobs can be switched on.

No game API gives a mob's aggro radius, and no public Forever source lists one, so it starts from
14 yards against a mob of your level, a yard more or less per level of difference, never under 5
or over 45. (The long-standing rule of thumb is 20, but the first pulls measured on Forever all came
out near 13.) A `??` mob shows `24y+`. Mind Soothe and Soothe
Animal take 10 yards off, as Forever's own spell data says.

**Threat, once a mob is fighting.** In a group the same spot switches to a colour for your threat on
that mob. In Bear Form green means it's safely on you, yellow that someone is
catching up, orange that you're about to lose it and red that someone else has it. In any other form the colours run the
other way, green for "not on you". Forever keeps the exact percentage from addons; if it ever shares
it, the number appears too. It's off when
you're alone (every mob is yours) unless you tick **Also when solo**, and it shows nothing where
Forever doesn't share threat.

**While you Prowl** mobs notice you much later than their normal radius, so the markers fade and
the warning sound stays quiet.

Then it learns from Forever itself. Each time a mob comes at you on its own, Forever Druid notes
your distance just before and at the pull; the radius lies between the two. A mob that has pulled
you shows its own measured radius with a star, `24y*`, and after three such pulls mobs you
haven't met use your measured average instead of 14. Only pulls where the mob came for you on its
own count: pulls you started, pulls while you Prowl and mobs that went for someone else are counted
but not kept. `/fd pulls` shows what it has learned and `/fd pulls reset`
starts again.

Your distance is a bracket such as 20–25 yards rather than an exact number, because Forever doesn't
give addons enemy positions; the colour accounts for that (orange means the bracket overlaps the
radius). While you Prowl, mobs only notice you much closer than this; the markers still show the
normal radius.

The markers sit on the nameplates, so they work with Plater and with Blizzard's nameplates, and
they stay up while you're mounted. Druids only, like the rest of Forever Druid.

## Group play

**HoT tracker** (on in a group). One row per member and you, with your Rejuvenation, Regrowth and
Wild Growth and their timers. A Rebirth icon appears next to someone who's dead and hasn't released,
if you have the seed for it, with Rebirth's own cooldown on it, and an Innervate icon fades in next to a healer
under about a third of their mana. Their mana is hidden from the addon; the game applies the fade.

**Click-to-heal** is the game's own. The click-binding button in the game's Keybindings options
sets what each click casts on a unit frame, and Edit Mode has a raid-style option for the party
frames if you want bars with your HoTs on them. Forever Druid no longer has heal frames of its own.

## Reminders and levelling

Out of combat, icons above your character for:

- missing **Mark of the Wild**, **Thorns** (in Bear Form by default; or always, or never), and
  **Omen of Clarity** where it's a castable buff (on Forever it isn't)
- low **Rebirth seeds** or **Gift of the Wild reagents**
- **party buffs** (off by default): each party member in sight without Mark of the Wild, and a
  tank without Thorns. Click the icon to cast it on them. It says nothing when the game hides
  their buffs
- **Skyborne:** not attuned to a ley line (click to Read Leyline)
- a **trainer visit** after each even level, until you open a druid trainer
- **unspent talent points**
- the **Bear Form** (level 10) and **Cat Form** (level 20) class quests, until you have the form

Mark of the Wild, Thorns and Omen of Clarity also show when they have two minutes left, so you can
refresh before a pull. Set the time, or 0 for only once it's gone, on the Reminders page.

Click a buff reminder to cast it, or **right-click** to hide it for 30 minutes. The trainer,
class-quest and talent reminders go away with **any click**: the trainer one until your next even
level, a class quest until your next level, talent points until the number changes.

**Reagent restock** (off by default, because it spends gold):
opening a vendor that sells them tops up the seed for your Rebirth rank and your Gift of the Wild
reagent to the amounts you set, only what you can afford.

## Macros

Macros are opt-in: nothing is written until you turn on **Create and update my druid macros** (on
the Macros settings page, or with `/fd macros on`) and tick the macros you want.
Forever Druid then writes those "FD ..." macros into your macro slots once you know their spells,
and keeps them up to date:

Each is named "FD " plus the spell it casts, in full where that fits the game's 16-character limit
(FD Mark, FD Roots and FD Swift Heal are the short ones). Macros that combine spells are named
for what the button is for: FD Survival, FD Travel, FD Ravage Opener.

| Macro | Does |
|---|---|
| FD Rejuvenation, FD Regrowth, FD Healing Touch | Heal your mouseover, friendly target or yourself. Hold Shift on FD Rejuvenation for Swiftmend |
| FD Mark, FD Thorns, FD Innervate | Buff your mouseover, friendly target or yourself without changing target. Hold Shift on FD Mark for Gift of the Wild |
| FD Rebirth | Bring back your dead mouseover or target: Rebirth in combat, Revive out of it. Only drops your form when there's someone dead to cast on |
| FD Maul, FD Claw | The ability plus auto-attack |
| FD Faerie Fire | Faerie Fire on your mouseover or target, the Feral version in Cat and Bear Form |
| FD Roots, FD Hibernate | Crowd control your mouseover or target; hold Shift for your focus |
| FD Cat Form, FD Bear Form | Into that form from caster or the other form, in one press; never takes you out of it |
| FD Powershift | Leave Cat Form and shift straight back in (Furor's energy); won't break Prowl |
| FD Reshift | Powershift whatever form you're in: Cat back into Cat, Bear back into Bear |
| FD Bear Rejuv | Out of Bear Form, Rejuvenation on you (or your mouseover), back into Bear Form, on one key. Stop once you're a bear again: another press starts over |
| FD Prowl | Tap: off your mount and into Cat Form. Tap: Prowl. Tap while prowling: leave Prowl, staying in Cat Form |
| FD Ravage Opener | Cat Form, then Prowl, then Ravage from stealth, then Shred (Claw before you learn it) |
| FD Barkskin | Barkskin in any form (Forever lets you cast it shifted) |
| FD Swift Heal | Nature's Swiftness into an instant Healing Touch |

Every macro starts unticked, these and the ones above. Tick the ones you want, or pick a play style
under "How do you play?" with its macro box ticked and it ticks the ones that suit it. The Macros page groups them (Healing, Forms and travel, Cat Form, Bear Form
and so on).

**Account or character slots.** The game has 120 general macro slots shared by every character on
the account, and 30 more for each character. FD macros go in the account's slots unless you say
otherwise, because all 47 fit there. **Put them all in** switches every FD macro between the two,
and the button on each row (Account or Character) moves just that one. A moved macro is put back
on the action buttons it was on. Things to know:

- Account macros show up in the macro window of every character, including ones that aren't
  druids. Use the character slots if you'd rather they didn't.
- If you have two druids, they share the account macros; each updates them for its own forms and
  bags when it logs in.
- The page shows how many slots are used in each place. A full one turns red, and each macro still
  waiting says "no free macro slot".
- Macros you've edited are never moved.

| Macro | Does |
|---|---|
| FD Growl | Growl your mouseover or target without changing target; shifts you into Bear Form first if needed |
| FD Bash | Bash your mouseover or target, or hold Shift for your focus (interrupts); shifts you into Bear Form first if needed |
| FD Maul Lacerate, FD Primal Bite, FD Swipe | Maul on your next swing plus Lacerate, Primal Bite (Forever's high-threat bite) or Swipe in one press, with auto-attack; shifts you into Bear Form first if needed |
| FD Berserk | Berserk, plus Tiger's Fury in Cat Form, in one press; shifts you into Cat Form first if you're in neither form |
| FD Feral Charge | Feral Charge your mouseover or target. Forever's version charges in Bear Form and leaps behind the target in Cat Form; from anything else it shifts you into Bear Form |
| FD Survival | Your best healing potion, Bear Form if you're not in it, then Frenzied Regeneration. Potions work in forms on Forever, so you stay a bear |
| FD Bear Wall | Your Bear Form defences on one key: Bear Form if you're not in it, then Enrage with Frenzied Regeneration, then Barkskin (from level 44). Three of those use the global cooldown, so keep pressing and each press casts the next one that's ready. Hold Shift in caster form for Rejuvenation on yourself first |
| FD Bear Engage | Opens a fight as a bear: Bear Form if you're not in it, then Enrage for rage and Feral Charge from 8 to 25 yards or Bash in melee, whichever fits your distance |
| FD Bear Weapon | Equips the weapon in your bags with the most Bear attack power and shifts into Bear Form. Hold Alt and press again to put your usual weapon back |
| FD Dash | Into Cat Form if you're not in it, then Dash |
| FD Pounce Opener | The stun opener: Cat Form, Prowl, Pounce, then Rake |
| FD Travel | Aquatic Form in water, Travel Form outdoors, Cat Form indoors. Press again to leave Travel or Aquatic Form; never knocks you out of Cat Form |
| FD Moonkin Form | Into Moonkin Form; never takes you out of it |
| FD Moonfire, FD Insect Swarm | Moonfire or Insect Swarm your mouseover or target, to dot several mobs without retargeting |
| FD Soothe Animal | Soothe the beast under your mouse or your target: its aggro radius shrinks by 10 yards, and the aggro radius markers show it |
| FD Hurricane | Hurricane at your cursor, no targeting circle |
| FD Heal or Wrath | Levelling: Healing Touch on a friend, Wrath on an enemy, Healing Touch on you with no target |
| FD Wild Growth | Wild Growth on your mouseover, friendly target or yourself |
| FD Cleanse | Abolish Poison (Cure Poison before you learn it) on your mouseover, friendly target or yourself; hold Shift for Remove Curse |
| FD Spirit Swap | Equips the highest-Spirit weapon in your bags and Innervates you (Innervate boosts Spirit-based regen). Hold Alt and press again to put your usual weapon back |
| FD Healthstone | Your best Healthstone, then your best healing potion on the next press, in any form |
| FD Trinkets | Both trinkets at once |
| FD Next Target | Drop a dead or friendly target, target the nearest enemy, start attacking (never breaks Prowl) |

The potion, Healthstone and weapon macros choose from what's in your bags and update as that
changes. Potions are ranked by how much they heal, so Forever's Discolored potions come first, and
ones too high for your level are skipped.

**Only the forms that block a spell are dropped.** Forever's spell data says which forms each spell
can still be cast in. Heals work in Tree of Life; buffs, Innervate, Rebirth, Revive and the cleanses
work in Moonkin Form and Tree of Life; Hurricane, Moonfire, Wrath and Hibernate work in Moonkin
Form. The macros leave you in those forms and drop the others.

**Why some take two presses.** The game only lets you use Prowl, or a caster spell, once it has
confirmed your form change, and that happens after a key press has finished. So the macros that
drop your form for a caster spell do it in one press when the game updates straight away, and
otherwise drop the form on the first press and cast on the second. They never cast blind or
leave you in a form you didn't ask for, and they never drop Prowl. FD Prowl and FD Powershift
work the same way.

Click **Pick up** next to a macro, then click an action bar slot. If you edit an FD macro,
Forever Druid leaves it alone from then on ("Restore edited macros" puts its version back). It never
touches a macro of yours that happens to share a name, and only deletes an FD macro when you untick
it or turn macro management off. Macro changes wait until you're out of combat.

## Highest spell ranks

Forever has Classic spell ranks, and an action button keeps the rank you put on it. With **Keep my
action bars on the highest rank** on (the default), learning a new rank switches every button with
an older rank of that spell to it, out of combat and never while you're dragging something. To keep
a spell downranked on purpose: `/fd ranks keep Healing Touch`. `/fd ranks now` runs it by hand. The
FD macros don't need this: `/cast` always uses your highest rank.

## Item tooltips

For role-specific advice, see [Gear Advisor](gear-advisor.md). Open `/fd gear` for a preview,
or `/fd gear bear` to turn on Bear comparisons. Hold Shift before hovering for more detail.
Use `/fd gear classic` to restore the default described below.

Item tooltips get a Forever Druid section that turns the item's stats into what they do for you.
Against what you're wearing in that slot it opens with a verdict, such as `vs Old Band: upgrade` or
`2 better, 4 worse`, then lists only the lines that change, each with the difference in brackets,
green when better and red when worse. A ring or trinket is compared with both of yours. Untick
**Only the stats that change** to list everything. The lines:

- **Cat and Bear attack power.** Cat is 2 per Strength, 1 per Agility, plus attack power; Bear is 2
  per Strength plus attack power. These are the Classic druid formulas.
- **Crit, hit, haste and dodge chance**, from Agility and from crit, hit, haste and dodge ratings.
- **Expertise** and **weapon DPS** when the item reports them. A two-handed weapon replaces both hands.
- **Health** from Stamina, **armor** including 2 per Agility, and **defense** from defense rating.
- **Mana** and **spell crit chance** from Intellect, **spell hit**, **healing**, **spell damage**,
  **mana per 5** and **Spirit**.

The crit, dodge, spell crit, rating and health rates come from the game, the same ones the
character sheet uses, so they follow your level. Forever sometimes hides those rates from addons;
then the tooltip shows the stat itself instead, such as `Agility +6`. Lines that are zero on both
items are left out. Turn it all off under **Druid values in item tooltips**. The verdict counts
lines; it doesn't weigh one stat against another.

## Working with the game's own

Two settings on the main page, both off by default:

- **Unlock the HUD while Edit Mode is open.** Opening the game's Edit Mode unlocks the HUD so you
  can place it with everything else; closing Edit Mode locks it again. A HUD you unlocked yourself
  stays unlocked.
- **Leave cooldowns and buffs to the Cooldown Manager.** While the game's Cooldown Manager is
  switched on, Forever Druid hides its own cooldown and buff rows. Switch the Cooldown Manager off
  and they come back. Your on/off setting for each row isn't changed.

## Profiles and sharing

Settings are stored in profiles shared across characters; everyone starts on `Default`.
Pick a profile, or make a new one from a copy of the current one, under **Profiles** on the main
settings page; it applies straight away. `/fd profile use Tank` does the same.
See [commands](commands.md#profiles) for copy, reset and delete. Profiles can't be changed during
combat.

**Reset this page** at the bottom of each part's settings puts just that part back to its defaults.

**Share this profile...** on the main settings page (or `/fd profile export`) gives you a text
string; **Import a profile...** adds someone else's string as a new profile without touching
yours. Imports are checked setting by setting, and never switch on anything that spends gold or
changes your macros and action bars.

## Look and feel

- **Icon style:** minimal (cropped with a thin frame) or Blizzard (the icon's own border)
- **Overall scale**, and a scale per part of the HUD
- **Opacity out of combat:** fully visible, faded, faint or hidden
- **Fully visible with an enemy targeted:** a faded HUD wakes up before the fight
- **Hide while mounted**
- **Smooth bars:** mana, energy and rage glide to new values

Menus, settings and the welcome tour are in English on every client. Spell names in macros and on
icons come from the game, in your client's language.
