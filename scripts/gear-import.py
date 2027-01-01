#!/usr/bin/env python3
"""Local converter for Forever combat-log excerpts and WoWSims StatWeightsResult JSON."""
import argparse
import csv
import json
import math
import re
import sys
from pathlib import Path

# WoWSims Forever proto/common.proto, Stat. Indices are zero based.
STATS = {
    0: "Strength", 1: "Agility", 2: "Stamina", 3: "Intellect", 4: "Healing",
    5: "SpellDamage", 6: "ArcaneSpellDamage", 10: "NatureSpellDamage",
    12: "SpellPenetration", 13: "Spirit", 14: "Ap", 16: "FeralAp", 17: "HitRating",
    18: "CritRating", 19: "HasteRating", 20: "ArmorPenetration", 21: "ExpertiseRating",
    22: "DefenseRating", 25: "DodgeRating", 27: "Armor", 28: "BonusArmor", 29: "Health",
    30: "Mana", 31: "Mp5", 32: "ArcaneResist", 33: "FireResist", 34: "FrostResist",
    35: "NatureResist", 36: "ShadowResist",
}
# ui/sim/constants/mechanics.ts and UnitStat.storedEpToShown. The numeric JSON
# contains per-rating EP. Pawn v1 carries the same weights per percentage point.
PER_PERCENT = {17: 10, 18: 14, 19: 10, 21: 10, 25: 12}
STAMP = re.compile(r"^\S+\s+(\d\d?):(\d\d):(\d\d(?:\.\d+)?)(?:[+-]\d+)?\s+(.+)$")
DAMAGE = {"SWING_DAMAGE", "SPELL_DAMAGE", "SPELL_PERIODIC_DAMAGE", "RANGE_DAMAGE",
          "DAMAGE_SHIELD", "DAMAGE_SPLIT", "ENVIRONMENTAL_DAMAGE"}


def number(v):
    if isinstance(v, bool) or not isinstance(v, (float, int)) or not math.isfinite(v) or abs(v) > 100000:
        raise ValueError("Expected a finite coefficient within +/-100000")
    return v


def weights(data, metric):
    group = data.get(metric, {})
    values = group.get("epValues", group.get("ep_values", {}))
    stats = values.get("stats", [])
    pseudo = values.get("pseudoStats", values.get("pseudo_stats", []))
    if not isinstance(stats, list) or not isinstance(pseudo, list):
        raise ValueError("Expected UnitStats arrays")
    scale = {}
    for i, key in STATS.items():
        if i < len(stats):
            value = number(stats[i])
            if value:
                scale[key] = number(value * PER_PERCENT.get(i, 1))
    if pseudo and pseudo[0]:
        scale["MeleeDps"] = number(pseudo[0])
    if not scale:
        raise ValueError("No nonzero Druid EP in that metric")
    fields = ",".join(f"{k}={v:.7f}" for k, v in scale.items())
    return f'( Pawn: v1: "Forever {metric}": Class=Druid,{fields} )'


def summarize(lines, player, layout, buff=None):
    """Read one fight only. Use names locally and return numeric fields only."""
    if layout not in {"classic", "modern", "advanced"} or not player.strip():
        raise ValueError("Specify a log layout and an exact character name or GUID")
    if buff is not None and not 0 < buff <= 100000000:
        raise ValueError("Expected a positive aura spell ID")
    start = last = active = None
    taken = dealt = swings = dodges = misses = crits = rage = uptime = 0
    events = skipped = days = 0
    for line in lines:
        match = STAMP.match(line)
        if not match:
            continue
        h, m, sec, text = match.groups()
        now = int(h) * 3600 + int(m) * 60 + float(sec) + days * 86400
        row = next(csv.reader([text]))
        if len(row) < 9:
            continue
        kind = row[0]
        if kind not in DAMAGE and kind not in {"SWING_MISSED", "SPELL_ENERGIZE", "SPELL_PERIODIC_ENERGIZE",
                                              "SPELL_AURA_APPLIED", "SPELL_AURA_REFRESH", "SPELL_AURA_REMOVED"}:
            continue
        src, dst = player in row[1:3], player in row[5:7]
        if not src and not dst:
            continue
        if last is not None and now < last - 43200:
            days += 1
            now += 86400
        if last is not None and now < last:
            raise ValueError("Out-of-order events. Use one chronological fight excerpt")
        if kind in DAMAGE:
            pos = 9 if kind == "SWING_DAMAGE" else 10 if kind == "ENVIRONMENTAL_DAMAGE" else 12
            pos += 19 if layout == "advanced" else 0
            # Modern files add rawAmount after the effective amount. Ignore *_LANDED mirrors.
            critical = pos + (6 if layout == "classic" else 7)
            # Critical is followed by glancing, crushing and optionally off-hand.
            # The wrong layout can otherwise read the absorbed amount as a crit flag.
            if (len(row) not in (critical + 3, critical + 4)
                    or row[critical] not in ("nil", "1", "0", "true", "false")):
                skipped += 1
                continue
            amount = max(0, int(row[pos]))
            if src:
                dealt += amount
            if dst:
                taken += amount
                if kind == "SWING_DAMAGE":
                    swings += 1
                    crits += row[critical] in ("1", "true")
        elif kind == "SWING_MISSED" and dst and len(row) > 9:
            swings += 1
            dodges += row[9] == "DODGE"
            misses += row[9] == "MISS"
        elif kind.endswith("ENERGIZE") and dst:
            # Advanced logs insert the same 19 source/target fields before the
            # resource suffix as before a spell's damage suffix.
            pos = 31 if layout == "advanced" else 12
            resource = pos + (1 if layout == "classic" else 2)
            if not resource < len(row) <= resource + 2:
                skipped += 1
                continue
            if row[resource] != "1":
                continue
            rage += max(0, number(float(row[pos])))
        elif buff and dst and kind.startswith("SPELL_AURA_") and row[9:10] == [str(buff)]:
            if kind == "SPELL_AURA_REMOVED":
                if active is not None:
                    uptime += max(0, now - active)
                    active = None
            elif active is None:
                active = now
        else:
            continue
        start = now if start is None else start
        last = now
        events += 1
    if skipped:
        raise ValueError(f"{skipped} unreadable records. Verify --layout before calibrating")
    if start is None or last <= start or last - start > 86400 or events < 2:
        raise ValueError("Use a single fight with matching player GUID or exact name and log layout")
    seconds = last - start
    values = {"seconds": seconds, "dtps": taken / seconds, "dps": dealt / seconds}
    if swings:
        values.update(swings=swings, dodge=100 * dodges / swings, miss=100 * misses / swings,
                      crit=100 * crits / swings)
    if rage:
        values["rage"] = rage / seconds
    if buff:
        values.update(proc=buff, uptime=100 * (uptime + (last - active if active is not None else 0)) / seconds)
    return " ".join(f"{key}={v:.4f}" for key, v in values.items())


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("file", type=Path)
    source = parser.add_mutually_exclusive_group(required=True)
    source.add_argument("--player", help="Exact name or GUID in a single fight excerpt")
    source.add_argument("--ep", choices=("dps", "tps", "dtps", "hps", "tmi"), help="WoWSims EP metric")
    parser.add_argument("--layout", choices=("classic", "modern", "advanced"), default="advanced")
    parser.add_argument("--buff", type=int, help="Aura spell ID to measure")
    args = parser.parse_args()
    with args.file.open(encoding="utf-8-sig") as f:
        if args.ep:
            result = weights(json.load(f), args.ep)
        else:
            result = summarize(f, args.player, args.layout, args.buff)
    print(result)


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, TypeError, AttributeError, csv.Error) as exc:
        sys.exit(f"Import failed. {exc}")
