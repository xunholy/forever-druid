"""No network or client needed. Run with python3 -B tests/test_gear_import.py."""
import runpy
import unittest
from pathlib import Path

helper = runpy.run_path(str(Path(__file__).resolve().parents[1] / "scripts" / "gear-import.py"))
summarize, weights = helper["summarize"], helper["weights"]


def event(time, kind, fields, incoming=True):
    a = 'Creature-123,"Test Mob, the Great",0,0'
    b = 'Player-42,"Druid",0,0'
    return f"1/2/2026 {time}.0000-5  {kind},{a if incoming else b},{b if incoming else a},{fields}\n"


def values(fight, layout, buff=None):
    text = summarize(fight, "Player-42", layout, buff)
    return {key: float(value) for key, value in (p.split("=") for p in text.split())}


class ImportTest(unittest.TestCase):
    def test_ep(self):
        stats = [0] * 37
        stats[2], stats[16], stats[22] = 1.5, 0.75, 2
        data = {"tps": {"epValues": {"stats": stats, "pseudoStats": [13]}}}
        self.assertEqual(weights(data, "tps"), '( Pawn: v1: "Forever tps": Class=Druid,Stamina=1.5000000,'
                         'FeralAp=0.7500000,DefenseRating=2.0000000,MeleeDps=13.0000000 )')
        for invalid in (True, -1e7, float("inf"), float("nan"), 0, "1", None):
            with self.assertRaises(ValueError):
                weights({"dps": {"ep_values": {"stats": [invalid]}}}, "dps")

    def test_rating_units(self):
        raw = [0] * 26
        raw[17], raw[18], raw[21], raw[25] = .5, .1, .25, 1
        text = weights({"tps": {"epValues": {"stats": raw}}}, "tps")
        self.assertIn("HitRating=5.0000000,CritRating=1.4000000,ExpertiseRating=2.5000000,DodgeRating=12.0000000", text)

    def test_midnight(self):
        fight = [event("23:59:55", "SWING_DAMAGE", "200,-1,1,0,0,0,1,nil,nil"),
                 event("23:59:57", "SPELL_AURA_APPLIED", '123,"Buff",1,BUFF'),
                 event("23:59:58", "SPELL_ENERGIZE", '55,"Rage",1,30,1'),
                 event("00:00:00", "SWING_MISSED", "DODGE"),
                 event("00:00:01", "SPELL_AURA_REFRESH", '123,"Buff",1,BUFF'),
                 event("00:00:02", "SPELL_AURA_REMOVED", '123,"Buff",1,BUFF'),
                 event("00:00:03", "SWING_MISSED", "MISS"),
                 event("00:00:05", "SPELL_DAMAGE", '40,"Bite",1,700,-1,1,0,0,0,nil,nil,nil', False)]
        result = values(fight, "classic", 123)
        self.assertEqual(result, dict(seconds=10, dtps=20, dps=70, rage=3, swings=3, dodge=33.3333, miss=33.3333,
                                      crit=33.3333, proc=123, uptime=50))
        self.assertNotIn("Druid", summarize(fight, "Druid", "classic"))

    def test_modern_and_advanced(self):
        for layout, prefix in (("modern", ""), ("advanced", "0," * 19)):
            hit = prefix + "100,150,-1,1,0,0,50,1,nil,nil"
            fight = [event("00:00:00", "SWING_DAMAGE", hit), event("00:00:00", "SWING_DAMAGE_LANDED", hit),
                     event("00:00:01", "SPELL_PERIODIC_DAMAGE", '123,"Bleed",1,' + hit, False),
                     event("00:00:02", "SPELL_ENERGIZE", '55,"Rage",1,' + prefix + "30,0,1")]
            self.assertEqual(values(fight, layout), dict(seconds=2, dtps=50, dps=50, swings=1, crit=100,
                                                         miss=0, dodge=0, rage=15))

    def test_advanced_offsets(self):
        prefix = "Player-42,0000000000000000," + "0," * 17
        fight = [event("00:00:00", "ENVIRONMENTAL_DAMAGE", prefix + "Falling,150,200,-1,0x1,0,0,0,nil,nil,nil"),
                 event("00:00:01", "SPELL_PERIODIC_ENERGIZE", '55,"Rage",1,' + prefix + "10,0,1,100"),
                 event("00:00:02", "SWING_MISSED", "DODGE")]
        self.assertEqual(values(fight, "advanced")["rage"], 5)
        self.assertEqual(values(fight, "advanced")["dtps"], 75)
        with self.assertRaisesRegex(ValueError, "layout"):
            values(fight, "modern")
        with self.assertRaisesRegex(ValueError, "layout"):
            values(fight, "classic")

    def test_invalid_auras_and_times(self):
        fight = [event("00:00:01", "SWING_MISSED", "MISS"), event("00:00:03", "SWING_MISSED", "DODGE")]
        with self.assertRaises(ValueError):
            values(fight, "modern", -2)
        with self.assertRaises(ValueError):
            values(fight + [event("00:00:02", "SWING_MISSED", "MISS")], "modern")

    def test_reject_unusable_fights(self):
        with self.assertRaises(ValueError):
            values([], "modern")
        with self.assertRaises(ValueError):
            values([event("00:00:00", "SWING_MISSED", "MISS"), event("00:00:01", "SWING_DAMAGE", "bogus"),
                    event("00:00:02", "SWING_MISSED", "DODGE")], "modern")


if __name__ == "__main__":
    unittest.main()
