-- FI:Item tells whether its view is current without unpacking the item's saved history,
-- notices a changed lowest listing or auction count, and FI:ValuePrice looks at its
-- cache before building a view (neon-perf-scan #4, neon-math-deals nit 10,
-- opus-perf-open #2). Same answers as working them out afresh.
local fi, env = dofile("tools/tests/addon.lua")
local DAY, HR = 86400, 3600
local realm = { items = {} }
fi.db = { realms = { home = realm } }
function fi:Realm() return realm end
function fi:Market() return realm end
fi.settings = {}
local now = 20000 * DAY + 20 * HR
env.time = function() return now end
fi.load("History")
fi.load("Pack")
local H = fi.History

-- 3 days of your scans, saved packed
local h = {}
for k = 0, 11 do
  local n = #h
  h[n + 1], h[n + 2], h[n + 3], h[n + 4] = now - 3 * DAY + k * 6 * HR, 1000 + k * 10, 50, 0
end
local id = 5
realm.items[id] = { hs = H.Pack(h), mkt = 1100, qty = 50, seen = h[#h - 3], min = 1090, cnt = 3 }
H.WatchPacked()
local own = realm.items[id]
-- a pack, older than your last scan (your price wins)
assert(fi.Pack:Use("home", { v = 1, t = now - 2 * DAY, base = 19990, items = { [id] = "ru,10;8,ru,10;9,s8,12" }, market = "home" }, "home", now))

local v = fi:Item(id)
assert(v.mkt == 1100 and v.qty == 50 and fi:Price(id) == 1100)
assert(rawget(own, "h") == nil, "FI:Item unpacked the saved history for its price")
assert(fi:Item(id) == v, "the view was built again")

-- reading the view's history unpacks yours once; the view stays current
assert(#v.h > 0 and rawget(own, "h") ~= nil)
assert(fi:Item(id) == v, "a view built from the history as it is now was thrown away")

-- a scan: the view is built again, with it
H.Record(realm, id, now - HR, 900, 880, 60, 4)
local v2 = fi:Item(id)
assert(v2 ~= v and v2.mkt == 900 and v2.min == 880 and v2.h[#v2.h - 2] == 900)

-- only the lowest listing and the auction count change (a guildmate's scan reply after
-- a catch-up wrote the same price, count and time): the view follows
own.min, own.cnt = 870, 5
local v3 = fi:Item(id)
assert(v3 ~= v2 and v3.min == 870 and v3.cnt == 5, "the view kept the old lowest listing")

-- ValuePrice: the same as worked out afresh, and a cached answer builds no view
local function fresh()
  local p = fi:Price(id)
  local it = fi.Pack:Walk(realm, id, own)
  local usual = H.RecentValue(it, now, 3) or H.FairValue(it, now)
  return (usual and usual > 0 and usual < p) and usual or p
end
local calls, item = 0, fi.Item
fi.Item = function(...) calls = calls + 1; return item(...) end
assert(fi:ValuePrice(id) == fresh())
local before = calls
assert(fi:ValuePrice(id) == fresh() and calls == before, "a cached value built the view first")
H.Record(realm, id, now - 1800, 2000, 2000, 2, 1)
assert(fi:ValuePrice(id) == fresh() and calls == before + 1, "a new scan wasn't seen")
assert(fi:ValuePrice(id) < 2000, "never above its usual price")

print("ok")
