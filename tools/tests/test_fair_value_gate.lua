-- H.FairValue's "3 points over 12 hours" counts only prices it uses (troll prices left
-- out), and the yardsticks leave out the price pack's latest point as they leave out
-- your latest scan (neon-math-deals nits 6 and 7).
local fi = dofile("tools/tests/addon.lua")
fi.load("History")
local H = fi.History
local DAY, HR = 86400, 3600
local now = 20000 * DAY + 20 * HR

-- one leftover 10x listing either side of the only real price, then the scan being judged
local it = { h = {
  now - 20 * HR, 10000, 1, 0,
  now - 10 * HR, 1000, 50, 0,
  now - HR, 10000, 1, 0,
  now, 1000, 50, 0,
}, seen = now }
assert(H.Spike(it.h, 1) and H.Spike(it.h, 9))
assert(H.FairValue(it, now) == nil, "a market value out of one real price")
-- three real prices over 12 hours: as before
it.h[2], it.h[3], it.h[10], it.h[11] = 1000, 50, 1000, 50
assert(H.FairValue(it, now) == 1000)

-- a pack view's latest price is the one being judged: left out like your latest scan
local view = { h = {
  now - 30 * HR, 1000, 50, -1,
  now - 20 * HR, 1000, 50, -1,
  now - 2 * HR, 500, 50, -1,
}, packT = now - 2 * HR, imported = now - 2 * HR }
assert(H.RecentValue(view, now, 3) == 1000, "the pack's own price dragged its yardstick")
assert(H.FairValue(view, now) == nil, "two prices are not enough")
print("ok")
