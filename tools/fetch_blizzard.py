#!/usr/bin/env python3
"""WoW Forever auction prices from Blizzard's Game Data API -> "Goonberg Data".

Run by .github/workflows/prices.yml. Needs a free Blizzard API client
(https://develop.battle.net/access/clients) in two environment variables:
    BLIZZARD_CLIENT_ID, BLIZZARD_CLIENT_SECRET
Optional: REGIONS (default "us,eu"), DATA_DIR (default ./data).

    fetch_blizzard.py snapshot          take a sample of every auction house now
    fetch_blizzard.py package <zip>     zip the market addons for release

Forever has one mega-realm per ruleset (Normal, PvP, Roleplay...) in each region, each
with three auction houses: Alliance, Horde and the neutral Blackwater one (Booty Bay,
Gadgetzan, Everlook). Blizzard refreshes the data about once an hour.

A snapshot records, per item, the same "market price" the addon uses (average of the
cheapest 15% of units) and how many are listed. Snapshots taken during a UTC day are
kept in DATA_DIR/Today/ and combined into that day's point (the median price, so one
odd moment doesn't decide it; the average quantity listed). Each market keeps the last
KEEP_DAYS days in DATA_DIR/Markets/GoonbergData_<REGION>_<Ruleset>_<House>/, a
load-on-demand addon that Goonberg Terminal loads only for the player's own market
(faction AH + neutral AH).

Blizzard's Forever API is undocumented, so this script is defensive and logs what it
finds; a house it can't place (unknown faction or ruleset) is skipped, never guessed.
"""
import base64
import gzip
import json
import math
import os
import re
import statistics
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
import zipfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from seedlib import DAY, read_seed, write_seed  # noqa: E402

KEEP_DAYS = 14  # a daily download for every market: 14 days keeps it ~25 MB
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
HOUSES = ("Alliance", "Horde", "Neutral")


def log(*a):
    print(*a, flush=True)


def interface():
    try:
        with open(os.path.join(ROOT, "GoonbergTerminal.toc"), encoding="utf-8") as f:
            m = re.search(r"^## Interface:\s*(\d+)", f.read(), re.M)
            return m.group(1) if m else "11508"
    except OSError:
        return "11508"


# --- Blizzard API -------------------------------------------------------------------
def http_json(url, token=None, data=None, auth=None, tries=4):
    for attempt in range(tries):
        req = urllib.request.Request(url, data=data)
        if token:
            req.add_header("Authorization", "Bearer " + token)
        if auth:
            req.add_header("Authorization", "Basic " + auth)
        req.add_header("Accept-Encoding", "identity")
        try:
            with urllib.request.urlopen(req, timeout=180) as r:
                return json.loads(r.read().decode("utf-8"))
        except urllib.error.HTTPError as e:
            if e.code in (404, 403):
                return None
            if attempt == tries - 1:
                raise
        except (urllib.error.URLError, TimeoutError):
            if attempt == tries - 1:
                raise
        time.sleep(2 ** attempt * 3)  # 429 and 5xx: back off and retry


def get_token(cid, secret):
    auth = base64.b64encode(("%s:%s" % (cid, secret)).encode()).decode()
    r = http_json("https://oauth.battle.net/token", data=b"grant_type=client_credentials", auth=auth)
    if not r or "access_token" not in r:
        raise SystemExit("Could not get a Blizzard API token: check BLIZZARD_CLIENT_ID / BLIZZARD_CLIENT_SECRET")
    return r["access_token"]


def api(region, path, token, **params):
    q = {"namespace": "dynamic-forever-" + region, "locale": "en_US"}
    q.update(params)
    url = "https://%s.api.blizzard.com%s?%s" % (region, path, urllib.parse.urlencode(q))
    return http_json(url, token=token)


def find_list(obj, *keys):
    """The first list under any of `keys` (the API's field names aren't documented)."""
    if isinstance(obj, dict):
        for k in keys:
            if isinstance(obj.get(k), list):
                return obj[k]
    return []


def name_of(x):
    if isinstance(x, dict):
        n = x.get("name")
        if isinstance(n, dict):  # localized names come as {"en_US": ...} without locale=
            n = n.get("en_US") or next(iter(n.values()), None)
        return n
    return x


def slug(s):
    return re.sub(r"[^A-Za-z0-9]", "", s or "")


def house_of(house_name):
    """'Alliance', 'Horde' or 'Neutral' (Blackwater), from the auction house's name."""
    n = (house_name or "").lower()
    if "alliance" in n:
        return "Alliance"
    if "horde" in n:
        return "Horde"
    if any(w in n for w in ("blackwater", "neutral", "steamwheedle", "goblin")):
        return "Neutral"
    return None


def market_price(units):
    """units: list of (unit_price, qty). Same rule as History.MarketPrice in the addon."""
    units.sort()
    total = sum(q for _, q in units)
    want = max(1, math.ceil(total * 0.15))
    got = s = 0
    for p, q in units:
        take = min(q, want - got)
        s += p * take
        got += take
        if got >= want:
            break
    return (round(s / got) if got else 0), total


def collect(entries, units_by_item, price_field):
    for a in entries or []:
        if not isinstance(a, dict):
            continue
        item = a.get("item")
        item_id = item.get("id") if isinstance(item, dict) else item
        qty = a.get("quantity") or 0
        if not item_id or qty <= 0:
            continue
        if price_field == "unit_price":
            unit = a.get("unit_price")
        else:
            buyout = a.get("buyout")  # for a whole stack
            unit = buyout / qty if buyout else None
        if unit and unit > 0:
            units_by_item.setdefault(int(item_id), []).append((unit, qty))


def fetch_region(region, token):
    """-> {"US Normal - Horde": {item: (price, qty)}}"""
    rs = api(region, "/data/wow/ruleset/index", token)
    rulesets = find_list(rs, "rulesets", "results")
    if not rulesets:
        log("  %s: no rulesets returned (%s)" % (region, json.dumps(rs)[:300] if rs else "404/403"))
        return {}
    names = {r.get("id"): name_of(r) for r in rulesets if isinstance(r, dict)}
    log("  %s rulesets: %s" % (region, ", ".join("%s=%s" % kv for kv in names.items())))

    # The house lists may not be filtered by ruleset, so note every ruleset a house was
    # listed under and trust the house's own "ruleset" field first.
    listed = {}
    for rid in names:
        idx = api(region, "/data/wow/ruleset/%d/auctions/" % rid, token)
        for h in find_list(idx, "auctions", "auction_houses", "houses"):
            if isinstance(h, dict) and h.get("id") is not None:
                listed.setdefault(h["id"], {"house": h, "rulesets": []})["rulesets"].append(rid)
    log("  %s: %d auction houses" % (region, len(listed)))

    out = {}
    for hid, entry in listed.items():
        rid = entry["rulesets"][0]
        data = api(region, "/data/wow/ruleset/%d/auctions/%d" % (rid, hid), token)
        if not data:
            log("    house %s: no data" % hid)
            continue
        hname = name_of(data) or name_of(entry["house"])
        house = house_of(hname)
        rset = data.get("ruleset")
        rname = None
        if isinstance(rset, dict):
            rname = name_of(rset) or names.get(rset.get("id"))
        elif rset is not None:
            rname = names.get(rset)
        if not rname and len(entry["rulesets"]) == 1:
            rname = names.get(rid)  # only listed under one ruleset: that's its ruleset
        units = {}
        collect(data.get("auctions") if isinstance(data.get("auctions"), list) else [], units, "buyout")
        com = data.get("commodities")
        if isinstance(com, list):
            collect(com, units, "unit_price")
        elif com is not None:
            c = api(region, "/data/wow/ruleset/%d/auctions/%d/commodities" % (rid, hid), token)
            collect(find_list(c, "auctions"), units, "unit_price")
        log("    house %s %r: ruleset=%r -> %s, %d items" % (hid, hname, rname, house, len(units)))
        if house not in HOUSES or not rname:
            log("      skipped: can't tell %s" % ("which auction house" if house not in HOUSES else "its ruleset"))
            continue
        if not units:
            continue
        key = "%s %s - %s" % (region.upper(), rname, house)
        tgt = out.setdefault(key, {})
        for item, us in units.items():
            p, q = market_price(us)
            # the same market twice (shouldn't happen): keep the deeper one
            if p > 0 and (item not in tgt or q > tgt[item][1]):
                tgt[item] = (p, q)
    return out


# --- storage ------------------------------------------------------------------------
def addon_name(key):
    # "US Roleplay PvP - Neutral" -> GoonbergData_US_RoleplayPvP_Neutral
    left, house = key.rsplit(" - ", 1)
    region, ruleset = left.split(" ", 1)
    return "GoonbergData_%s_%s_%s" % (region, slug(ruleset), house)


def today_path(data_dir, key):
    return os.path.join(data_dir, "Today", addon_name(key) + ".json.gz")


def read_today(path, today):
    try:
        with gzip.open(path, "rt", encoding="utf-8") as f:
            t = json.load(f)
        if t.get("day") == today:
            return t
    except (OSError, ValueError):
        pass
    return {"day": today, "samples": 0, "items": {}}


def write_today(path, t):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with gzip.open(path, "wt", encoding="utf-8") as f:
        json.dump(t, f, separators=(",", ":"))


def day_point(samples):
    """Today's point from its samples: the median price and the average listed."""
    prices = [p for p, _ in samples]
    return int(round(statistics.median(prices))), int(round(sum(q for _, q in samples) / len(samples)))


def write_market(data_dir, key, items_by_day, now):
    name = addon_name(key)
    folder = os.path.join(data_dir, "Markets", name)
    os.makedirs(folder, exist_ok=True)
    first_day = now // DAY - KEEP_DAYS
    n_items, n_points = write_seed(os.path.join(folder, "Data.lua"), {key: items_by_day}, now, first_day, 1, header=[
        "-- Goonberg Data for %s: daily Auction House prices from Blizzard's game data API." % key,
        "-- Built by tools/fetch_blizzard.py. Loaded on demand by Goonberg Terminal, only on this market.",
    ])
    house = key.rsplit(" - ", 1)[1]
    with open(os.path.join(folder, name + ".toc"), "w", newline="\n") as f:
        f.write("\n".join([
            "## Interface: " + interface(),
            "## Title: Goonberg Data |cff8b95a3(%s)|r" % key.replace(" - Neutral", " - Neutral AH"),
            "## Notes: Daily Auction House prices for Goonberg Terminal (%s). Loaded only on this market." % house,
            "## Author: Goonberg Terminal",
            "## LoadOnDemand: 1",
            "## Dependencies: GoonbergTerminal",
            "## X-Goonberg-Market: " + key,
            "## X-Goonberg-Built: %d" % now,
            "",
            "Data.lua",
            "",
        ]))
    return name, n_items, n_points


def add_snapshot(data_dir, markets, now):
    """markets: {key: {item: (price, qty)}} taken now -> today's samples and the history."""
    today = now // DAY
    written = []
    for key, items in sorted(markets.items()):
        tpath = today_path(data_dir, key)
        t = read_today(tpath, today)
        t["samples"] += 1
        for item, (p, q) in items.items():
            t["items"].setdefault(str(item), []).append([p, q])
        write_today(tpath, t)
        hist_path = os.path.join(data_dir, "Markets", addon_name(key), "Data.lua")
        history = read_seed(hist_path).get(key, {})
        for item, samples in t["items"].items():
            history.setdefault(int(item), {})[today] = day_point(samples)
        name, n_items, n_points = write_market(data_dir, key, history, now)
        size = os.path.getsize(os.path.join(data_dir, "Markets", name, "Data.lua")) / 1e6
        log("  %s: %d items now (sample %d today), %d items / %d points kept, %.1f MB" % (
            name, len(items), t["samples"], n_items, n_points, size))
        written.append(name)
    return written


def snapshot():
    cid, secret = os.environ.get("BLIZZARD_CLIENT_ID"), os.environ.get("BLIZZARD_CLIENT_SECRET")
    if not cid or not secret:
        log("BLIZZARD_CLIENT_ID / BLIZZARD_CLIENT_SECRET aren't set: nothing to do.")
        return 0
    data_dir = os.environ.get("DATA_DIR") or os.path.join(ROOT, "data")
    regions = [r.strip().lower() for r in (os.environ.get("REGIONS") or "us,eu").split(",") if r.strip()]
    now = int(time.time())
    token = get_token(cid, secret)
    written = []
    for region in regions:
        log("Fetching %s..." % region.upper())
        written += add_snapshot(data_dir, fetch_region(region, token), now)
    if not written:
        log("No markets were written. Blizzard's Forever API may have changed: see the log above.")
        return 1
    return 0


def package(out_zip):
    """Every market addon in one zip (the "Goonberg Data" download)."""
    data_dir = os.environ.get("DATA_DIR") or os.path.join(ROOT, "data")
    markets = os.path.join(data_dir, "Markets")
    names = sorted(n for n in os.listdir(markets) if n.startswith("GoonbergData_")) if os.path.isdir(markets) else []
    if not names:
        log("No market data to package.")
        return 1
    with zipfile.ZipFile(out_zip, "w", zipfile.ZIP_DEFLATED) as z:
        for n in names:
            for fn in sorted(os.listdir(os.path.join(markets, n))):
                z.write(os.path.join(markets, n, fn), "%s/%s" % (n, fn))
    log("Packaged %d markets into %s (%.1f MB)" % (len(names), out_zip, os.path.getsize(out_zip) / 1e6))
    return 0


def main(argv):
    cmd = argv[1] if len(argv) > 1 else "snapshot"
    if cmd == "snapshot":
        return snapshot()
    if cmd == "package" and len(argv) > 2:
        return package(argv[2])
    log(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv))
