-- H.PriceAt (the crafting overview's "7 days ago") skips a troll price, as every other
-- history reader does (neon-math-arb #13): a 1g herb with one 20g listing a week ago
-- made a recipe look 19g worse then than it was.
local fi = dofile("tools/tests/addon.lua")
fi.load("History")
local H = fi.History
local now = 1800000000
local week = now - 7 * 86400
local h = {}
local function add(t, m, q) h[#h + 1] = t; h[#h + 1] = m; h[#h + 1] = q; h[#h + 1] = 0 end
for k = 10, 1, -1 do add(week - k * 3600, 10000, 100) end
add(week, 200000, 1)                        -- one 20g listing: the troll price
for k = 1, 10 do add(week + k * 3600, 10000, 100) end
local it = { h = h }
assert(H.Spike(h, 41), "the 20g point is a spike")
assert(H.PriceAt(it, week, 2 * 86400) == 10000, "PriceAt took the troll price: " .. tostring(H.PriceAt(it, week, 2 * 86400)))
assert(H.PriceAt(it, week + 3600) == 10000)
-- a real move (many listed at the new price) isn't a spike
h[43] = 50
assert(H.PriceAt(it, week) == 200000)
-- nothing but the spike within maxAge (12 hours): none
local only = { h = { week - 86400, 10000, 100, 0, week, 200000, 1, 0 } }
assert(H.Spike(only.h, 5))
assert(H.PriceAt(only, week, 12 * 3600) == nil)
print("ok")
