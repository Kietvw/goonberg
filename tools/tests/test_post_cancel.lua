-- A whole book gone at once counts only its cheapest price level as bought, and
-- H.SoldListed counts only sales seen while the item stayed listed (opus-math-deals #2,
-- neon-math-deals M3).
local fi = dofile("tools/tests/addon.lua")
fi.load("History")
local H = fi.History
local DAY, HR = 86400, 3600
local now = 20000 * DAY

-- the books: 5 at 1g, 15 at 1g20s; next scan none listed
assert(H.BoughtFromDepth({10000, 5, 12000, 15}, 20, nil, 0) == 5, "the levels above the cheapest weren't bought")
assert(H.BoughtFromDepth({10000, 20}, 20, nil, 0) == 20, "one level gone is still bought")
assert(H.BoughtFromDepth({10000, 30}, 20, nil, 0) == 20, "never more than was listed")
-- something stayed listed: as before
assert(H.BoughtFromDepth({10000, 5, 12000, 15}, 20, {12000, 15}, 15) == 5)

-- through H.Record: a seller posts 5 at 1g and 15 at 1g20s, then pulls them all
local realm = { items = {} }
H.Record(realm, 1, now - 4 * HR, 10000, 10000, 20, 2, {10000, 5, 12000, 15})
assert(H.RecordGone(realm, 1, now - 2 * HR))
local it = realm.items[1]
assert(it.h[8] == 5, "the whole book counted as sold: " .. it.h[8])

-- opus t5_postcancel: one seller, 20 at 1g, every other scan (2 hours apart) none listed
realm.items = {}
local t, listed = now - 7 * DAY, false
while t < now - HR do
  if not listed then H.Record(realm, 2, t, 10000, 10000, 20, 1, {10000, 20})
  else H.RecordGone(realm, 2, t) end
  listed = not listed
  t = t + 2 * HR
end
it = realm.items[2]
assert(H.Stats(it, now).sold7 > 0, "a single level's sell-out still counts in est. sold")
assert(H.SoldListed(it, now) == 0, "no sale was seen while anything stayed listed")

-- real buyers: 100 listed, 10 sold an hour, never sold out
realm.items = {}
for k = 0, 10 do H.Record(realm, 3, now - (10 - k) * HR, 10000, 10000, 100 - 10 * k, 1) end
assert(H.SoldListed(realm.items[3], now) == 90 and H.SoldListed(realm.items[3], now, 1) == 90)
assert(H.SoldListed(nil, now) == 0)
print("ok")
