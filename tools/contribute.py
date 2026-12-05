#!/usr/bin/env python3
"""Checks a player's shared price history before it can go into Addons/GoonbergTerminal_Seed/Data.lua.

    tools/contribute.py fetch <issue body file> <out dir>   downloads the attached file
    tools/contribute.py check <GoonbergShare.lua>            exits 1 with why if it's wrong

Run by .github/workflows/history.yml for the "Share price history" form. Anyone can fill
that in, so nothing is trusted: the attachment must be a GoonbergShare.lua (zipped or
not) from GitHub's own attachment storage, within size limits, holding exactly what
/goon share writes (market names with a faction, item numbers, and per item a list of
time, price, quantity, sold) and nothing else, every number in range. build_seed.py
then reads only prices from it, drops ones far off the usual, and a pull request shows
what it would add: a person merges it.
"""
import io
import json
import os
import re
import sys
import time
import urllib.request
import zipfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from seedlib import Reader  # noqa: E402

MAX_DOWNLOAD = 30 * 1024 * 1024    # what GitHub lets you attach is 25 MB
MAX_FILE = 120 * 1024 * 1024       # the .lua inside the zip
DAY = 86400
URL = re.compile(r"https://github\.com/(?:user-attachments/files/\d+/[\w.\-]+|[\w.\-]+/[\w.\-]+/files/\d+/[\w.\-]+)")
MARKET = re.compile(r"^[A-Za-z0-9' ]{0,48} - (Alliance|Horde|Neutral)$")
TOP_KEYS = {"v", "built", "realms"}


class Bad(Exception):
    pass


def fetch(body_path, out_dir):
    body = open(body_path, encoding="utf-8", errors="replace").read()
    urls = URL.findall(body)
    if not urls:
        raise Bad("There's no attached file. Drag the zipped GoonbergShare.lua into the form's box.")
    url = urls[0]
    req = urllib.request.Request(url, headers={"User-Agent": "goonberg-history"})
    with urllib.request.urlopen(req, timeout=60) as r:
        data = r.read(MAX_DOWNLOAD + 1)
    if len(data) > MAX_DOWNLOAD:
        raise Bad("The file is over 30 MB.")
    os.makedirs(out_dir, exist_ok=True)
    out = os.path.join(out_dir, "GoonbergShare.lua")
    if data[:2] == b"PK":
        z = zipfile.ZipFile(io.BytesIO(data))
        names = [i for i in z.infolist() if os.path.basename(i.filename) == "GoonbergShare.lua" and not i.is_dir()]
        if len(names) != 1:
            raise Bad("The zip has to hold one file, GoonbergShare.lua.")
        if names[0].file_size > MAX_FILE:
            raise Bad("GoonbergShare.lua is too big.")
        with z.open(names[0]) as src:
            data = src.read(MAX_FILE + 1)
        if len(data) > MAX_FILE:
            raise Bad("GoonbergShare.lua is too big.")
    with open(out, "wb") as f:
        f.write(data)
    return out


def num(x, lo, hi, what):
    if isinstance(x, bool) or not isinstance(x, (int, float)) or x != x or not lo <= x <= hi:
        raise Bad("A %s is out of range (%r)." % (what, x))
    return x


def check(path, now=None):
    now = now or int(time.time())
    text = open(path, encoding="utf-8", errors="strict").read()
    if "function" in text or "--[[" in text:
        raise Bad("That isn't a file /goon share wrote.")
    r = Reader(text)
    top = {}
    while r.peek()[0]:
        name = r.take()[1]
        r.take("=")
        top[name] = r.value()
    if set(top) != {"GoonbergShareDB"}:
        raise Bad("That isn't GoonbergShare.lua (it should hold GoonbergShareDB only).")
    db = top["GoonbergShareDB"]
    if not isinstance(db, dict) or set(db) - TOP_KEYS or db.get("v") != 1 or not isinstance(db.get("realms"), dict):
        raise Bad("GoonbergShare.lua is from another version or was changed: run /goon share again.")
    summary = {}
    for key, market in db["realms"].items():
        if not isinstance(key, str) or not MARKET.match(key):
            raise Bad("%r isn't a market name." % (key,))
        if not isinstance(market, dict) or set(market) - {"items"} or not isinstance(market.get("items"), dict):
            raise Bad("%s holds more than prices." % key)
        items = points = 0
        first = last = None
        for item, it in market["items"].items():
            num(item, 1, 10 ** 7, "item number")
            if not isinstance(it, dict) or set(it) != {"h"}:
                raise Bad("An item holds more than prices.")
            h = it["h"]
            h = [h[i] for i in range(1, len(h) + 1)] if isinstance(h, dict) else h
            if not isinstance(h, list) or not h or len(h) % 4:
                raise Bad("An item's history isn't time, price, quantity, sold.")
            for i in range(0, len(h), 4):
                t = num(h[i], now - 120 * DAY, now + 3600, "time")
                num(h[i + 1], 0, 99999999999, "price")  # (WoW's highest price: 9,999,999g 99s 99c)
                num(h[i + 2], 0, 10 ** 7, "quantity")
                num(h[i + 3], 0, 10 ** 7, "sold")
                first = t if first is None else min(first, t)
                last = t if last is None else max(last, t)
            items, points = items + 1, points + len(h) // 4
        summary[key] = {"items": items, "prices": points,
                        "from": time.strftime("%b %d", time.gmtime(first)) if first else "-",
                        "to": time.strftime("%b %d", time.gmtime(last)) if last else "-"}
    if not summary:
        raise Bad("It holds no prices: scan the Auction House, then /goon share.")
    return summary


def main(argv):
    try:
        if argv[:1] == ["fetch"]:
            print(fetch(argv[1], argv[2]))
        elif argv[:1] == ["check"]:
            print(json.dumps(check(argv[1])))
        else:
            sys.exit(__doc__)
    except Bad as e:
        print(str(e))
        sys.exit(1)
    except (UnicodeDecodeError, ValueError, KeyError, IndexError, zipfile.BadZipFile) as e:
        print("The file couldn't be read (%s). Run /goon share again and attach the new one." % type(e).__name__)
        sys.exit(1)


if __name__ == "__main__":
    main(sys.argv[1:])
