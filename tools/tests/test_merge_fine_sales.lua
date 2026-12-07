-- H.Merge with fine (guild catch-up, a late local scan, /goon import file) works out
-- est. sold only for the points it adds and the scan right after one; the others keep
-- theirs (neon-math-deals C4).
local fi, env = dofile("tools/tests/addon.lua")
local DAY, HR = 86400, 3600
local now = 20000 * DAY + 12 * HR
env.time = function() return now end
fi.load("History")
local H = fi.History
local realm = { items = {} }

-- C4, resurrected sales: 100 listed (50 at 1g, 50 at 5g about to run out); 30 minutes
-- later the 50 at 5g are gone, which H.Record took as expired: 0 sold
local t0 = now - 6 * HR
H.Record(realm, 1, t0, 10000, 10000, 100, 2, {10000, 50, 50000, 50}, {50, 0})
local it = H.Record(realm, 1, t0 + 1800, 10000, 10000, 50, 1, {10000, 50})
assert(it.h[8] == 0)
-- a guildmate's scan 4 hours later is merged in
assert(H.Merge(realm, 1, {{t0 + 4 * HR, 10000, 45}}, {fine = true}) == 1)
it = realm.items[1]
assert(it.h[8] == 0, "the expired listings came back as " .. it.h[8] .. " sold")
assert(it.h[12] == 5, "the added scan's own sales")

-- C4, erased sales: a thinned bucket (sold 80, restocked 100 -> 110) keeps its 80
realm.items[2] = { h = { now - 3 * DAY, 1000, 100, 0, now - 3 * DAY + 5 * HR, 1000, 110, 80 } }
H.Merge(realm, 2, {{now - HR, 1000, 100}}, {fine = true})
assert(realm.items[2].h[8] == 80, "a thinned bucket's sales were lost")

-- a scan slotted in between two: the one after it is worked out from it, no higher than
-- what it had when its sales were measured from the scan before
realm.items[3] = { h = { now - 3 * HR, 1000, 100, 0, now - HR, 1000, 90, 5 } }
H.Merge(realm, 3, {{now - 2 * HR, 1000, 95}}, {fine = true})
local h = realm.items[3].h
assert(#h == 12 and h[8] == 5 and h[12] == 5)
realm.items[4] = { h = { now - 3 * HR, 1000, 100, 0, now - HR, 1000, 90, 2 } }
H.Merge(realm, 4, {{now - 2 * HR, 1000, 95}}, {fine = true})
h = realm.items[4].h
assert(h[8] == 5 and h[12] == 2, "the scan after the added one sold more than it had")
-- when the scan before was too long ago to measure anything, the added one measures it
realm.items[5] = { h = { now - 20 * HR, 1000, 100, 0, now, 1000, 80, 0 }, seen = now }
H.Merge(realm, 5, {{now - HR, 1000, 90}}, {fine = true})
h = realm.items[5].h
assert(h[8] == 0 and h[12] == 10)
print("ok")
