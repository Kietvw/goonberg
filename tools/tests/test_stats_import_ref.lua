-- H.Stats measures changes back from the item's latest price: an import newer than the
-- last scan is that price (neon-math-deals C20).
local fi = dofile("tools/tests/addon.lua")
fi.load("History")
local H = fi.History
local DAY = 86400
local T = 20000 * DAY + 18 * 3600
local D = -1
-- scanned 5 days ago at 10g; Auctionator's price a day ago, 15g, is the current one
local it = { h = {
  T - 6 * DAY, 80000, 10, D,
  T - 5 * DAY, 100000, 10, 0,
  T - 2 * DAY - 3600, 120000, 10, D,
  T - DAY, 150000, 10, D,
}, seen = T - 5 * DAY, imported = T - DAY, mkt = 150000, qty = 10, src = "Auctionator" }
local s = H.Stats(it, T)
assert(s.age == DAY, "the price is a day old, not " .. s.age / DAY .. " days")
assert(s.c24 and math.abs(s.c24 - 25) < 1e-9, "24h change from the day before the import, not 6 days back")
-- an import older than the scan: measured from the scan, as before
it.imported = T - 7 * DAY
assert(H.Stats(it, T).age == 5 * DAY)
-- nothing known: from now
assert(H.Stats({ h = {} }, T).age == 0)
print("ok")
