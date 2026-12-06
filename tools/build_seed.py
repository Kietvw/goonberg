#!/usr/bin/env python3
"""Build Addons/GoonbergTerminal_Seed/Data.lua: shared daily price history that ships with Goonberg Terminal.

Usage:
    python tools/build_seed.py [--region US] GoonbergTerminal.lua [more.lua ...]

Each argument is a GoonbergTerminal.lua SavedVariables file, found at
    World of Warcraft/_forever_/WTF/Account/<ACCOUNT>/SavedVariables/GoonbergTerminal.lua

Only prices leave the file: for every market, item and day, the median market price
and the average quantity listed. Character names, your P&L, alerts, watch lists and
settings are never read into the output. Days already in Addons/GoonbergTerminal_Seed/Data.lua are kept, so
running it again with a newer file (or someone else's) only adds to the history; a day
that's in the new files too is replaced, so pass everyone's files together.

How files are combined:
  - By market: region + ruleset + faction ("US PvP - Horde"), because realms of one kind
    share an auction house. Rulesets never mix. A realm whose name doesn't say its
    ruleset keeps to itself. --region is for realm names that don't say it.
  - Scans only. Days imported from Auctionator are left out (they hold the cheapest
    single listing of the day, not a market price), and so is older guild history, which
    can carry someone else's Auctionator days.
  - A scan that several files share (guild sync) counts once.
  - Prices far from what the item cost on the days around them are dropped.
"""
import argparse
import os
import re
import sys
import time
from statistics import median

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from seedlib import DAY, arr, read_saved, read_seed, write_seed  # noqa: E402

KEEP_DAYS = 60
MIN_DAYS = 2   # an item needs at least this many days to be worth shipping
OUTLIER = 5    # a price this many times over or under the usual one is dropped
AROUND = 7     # "usual" looks this many days each way
SAME_SCAN = 600  # the same price within this many seconds is one scan, seen by two people
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "Addons", "GoonbergTerminal_Seed", "Data.lua")

REGIONS = ("US", "EU", "KR", "TW", "CN")


def ruleset_from(text):
    """'CAMWOW US2 Realm 6 PvP' -> 'PvP'. Keep in step with M.RulesetFrom (Markets.lua)."""
    rp = pvp = normal = False
    for word in re.findall("[a-z]+", text.lower()):
        if word == "hardcore":
            return "Hardcore"
        if word in ("rppvp", "rpvp", "roleplayingpvp", "roleplaypvp"):
            rp = pvp = True
        elif word in ("rp", "roleplay", "roleplaying"):
            rp = True
        elif word == "pvp":
            pvp = True
        elif word in ("normal", "pve"):
            normal = True
    if rp:
        return "Roleplay PvP" if pvp else "Roleplay"
    return "PvP" if pvp else "Normal" if normal else None


def market_of(key, region):
    """'Realm - Faction' -> the market it's part of, the key itself when its ruleset can't
    be told, or None for what isn't a faction's auction house. No realm's name (Nov 20 patch,
    before Markets.lua) could be any ruleset's: None too."""
    realm, _, faction = key.rpartition(" - ")
    if faction not in ("Alliance", "Horde") or not realm.strip():
        return None
    ruleset = ruleset_from(realm)
    if not ruleset:
        return key
    named = re.search(r"\b(%s)\d*\b" % "|".join(REGIONS), realm)
    return "%s %s - %s" % (named.group(1) if named else region, ruleset, faction)


def is_daily(t):
    """Imported days sit at midday: of the player's own time zone (Auctionator) or UTC
    (guild history). Every zone is a whole number of quarter hours from UTC, and a scan
    lands on an exact one once in 900."""
    return t % 900 == 0


def unpack_hs(s):
    """An item's history as Goonberg 0.66+ saves it (History.lua H.Pack): base-36
    numbers joined by commas, 4 per scan, each time the gap from the one before."""
    out, prev = [], None
    for i, tok in enumerate(s.split(",")):
        if not tok:
            continue
        if tok[0] == "!":
            v = float(tok[1:])
        elif tok[0] == "-":
            v = -int(tok[1:], 36)
        else:
            v = int(tok, 36)
        if i % 4 == 0:
            v = v if prev is None else prev + v
            prev = v
        out.append(v)
    return out


def scans(it, first_day, last_t):
    """-> ([(time, price, qty)], how many imported days were left out)"""
    it = it or {}
    h = unpack_hs(it["hs"]) if isinstance(it.get("hs"), str) else arr(it.get("h") or {})
    out, skipped = [], 0
    for i in range(0, len(h) - 3, 4):
        t, mkt, qty = h[i], h[i + 1], h[i + 2] or 0
        if not t or not mkt or mkt <= 0 or t // DAY < first_day or t > last_t:
            continue
        if is_daily(t):
            skipped += 1
        else:
            out.append((int(t), mkt, qty))
    return out, skipped


def once(points):
    """The points without the copies guild sync made of them."""
    out, last = [], {}
    for t, p, q in sorted(points):
        if p in last and t - last[p][0] < SAME_SCAN and last[p][1] == q:
            continue
        last[p] = (t, q)
        out.append((t, p, q))
    return out


def without_outliers(points, known):
    """`points` without the ones far from the usual price of the days around them.
    `known` is what the seed already has: {day: (price, qty)}. -> (kept, dropped count)"""
    byday = {}
    for t, p, _ in points:
        byday.setdefault(t // DAY, []).append(p)
    daily = {d: p for d, (p, _) in known.items()}
    daily.update({d: median(ps) for d, ps in byday.items()})
    usual = {}
    for d in byday:
        near = [daily[n] for n in range(d - AROUND, d + AROUND + 1) if n in daily]  # each day, one vote
        if len(near) < 3:
            near = [p for n in range(d - AROUND, d + AROUND + 1)
                    for p in byday.get(n) or ([daily[n]] if n in daily else [])]
        if len(near) == 2 and max(near) > OUTLIER * min(near):
            usual[d] = None  # two prices, far apart: no telling which is right
        else:
            usual[d] = median(near)
    kept = [(t, p, q) for t, p, q in points
            if usual[t // DAY] and usual[t // DAY] / OUTLIER <= p <= usual[t // DAY] * OUTLIER]
    return kept, len(points) - len(kept)


def combine(seed, dbs, now, region="US"):
    """Adds the files' scans to `seed`, in place. dbs: [(name, saved data)]"""
    first_day = now // DAY - KEEP_DAYS
    last_t = now + DAY  # (a clock set wrong)
    fresh = {}  # market -> item -> [(time, price, qty)]
    for name, db in dbs:
        for key, r in sorted((db.get("realms") or {}).items()):
            r = r or {}
            market = market_of(key, region)
            if not market:
                if r.get("items"):
                    print("  %s: left out, %s (%s)" % (
                        key, "its realm has no name" if key.startswith(" - ") else "not a faction's auction house", name))
                continue
            n = skipped = 0
            for item, it in (r.get("items") or {}).items():
                points, s = scans(it, first_day, last_t)
                skipped += s
                if points:
                    n += 1
                    fresh.setdefault(market, {}).setdefault(int(item), []).extend(points)
            print("  %s -> %s: %d items, %d imported days left out (%s)" % (key, market, n, skipped, name))
            if market == key and not ruleset_from(key.rpartition(" - ")[0]):
                print("    (its ruleset can't be told from its name, so only this exact realm gets these)")

    for market, items in fresh.items():
        tgt, dropped = seed.setdefault(market, {}), 0
        for item, points in items.items():
            days = tgt.setdefault(item, {})
            kept, bad = without_outliers(once(points), days)
            dropped += bad
            byday = {}
            for t, p, q in kept:
                byday.setdefault(t // DAY, []).append((p, q))
            for d, pts in byday.items():
                days[d] = (max(1, round(median(p for p, _ in pts))), round(sum(q for _, q in pts) / len(pts)))
        print("  %s: %d prices dropped for being far off" % (market, dropped))
    return first_day


def main(argv):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("files", nargs="+", metavar="GoonbergTerminal.lua")
    ap.add_argument("--region", default="US", choices=REGIONS, help="for realm names that don't say (default US)")
    args = ap.parse_args(argv)
    dbs = []
    for path in args.files:
        try:
            db = read_saved(path)
            if not db.get("realms"):
                raise ValueError("it isn't Goonberg Terminal's saved data")
            dbs.append((os.path.basename(path), db))
        except (ValueError, KeyError, IndexError, OSError) as e:
            sys.exit("Can't read %s: %s. Nothing was written." % (path, e))
    now = int(time.time())
    seed = read_seed(OUT)
    first_day = combine(seed, dbs, now, args.region)
    total_items, total_points = write_seed(OUT, seed, now, first_day, MIN_DAYS)
    # (its add-on's TOC carries the build time, so the addon knows without loading
    # the data whether this market has had it)
    for suffix in ("", "_Camelot"):
        toc = os.path.join(os.path.dirname(OUT), "GoonbergTerminal_Seed%s.toc" % suffix)
        if os.path.exists(toc):
            text = open(toc, encoding="utf-8").read()
            text = re.sub(r"(?m)^## X-Built: *\d+", "## X-Built: %d" % now, text)
            open(toc, "w", encoding="utf-8", newline="\n").write(text)
    size = os.path.getsize(OUT)
    print("Wrote %s: %d items, %d days of prices, %.1f MB" % (os.path.normpath(OUT), total_items, total_points, size / 1e6))


if __name__ == "__main__":
    main(sys.argv[1:])
