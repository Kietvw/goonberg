-- H.Compact thins old history; it must not change what was sold, nor swap a bucket's
-- price for a sold-out point's or a troll's (opus-math-deals #1, neon-math-deals C5).
local fi = dofile("tools/tests/addon.lua")
fi.load("History")
local H = fi.History
local DAY, HR = 86400, 3600
local now = 20000 * DAY + 12 * HR

local function add(h, t, m, q, s)
  local n = #h
  h[n + 1], h[n + 2], h[n + 3], h[n + 4] = t, m, q, s
end
local function compacted(it)
  return { h = H.Compact(it.h, now, H.STRIDE, 4), seen = it.seen, mkt = it.mkt, qty = it.qty }
end

-- opus-math-deals #1 (t2_compact): hourly scans 3-4 days ago, 100 listed throughout, but
-- every third scan (a guildmate's partial one) saw 50, recorded as 50 sold. Nothing sold.
local it = { h = {} }
local t0, prevQ = now - 4 * DAY, 100
for k = 0, 23 do
  local qty = (k % 3 == 1) and 50 or 100
  add(it.h, t0 + k * HR, 1000, qty, math.max(0, prevQ - qty))
  prevQ = qty
end
for k = 0, 5 do add(it.h, now - 6 * HR + k * HR, 1000, 100, 0) end
it.seen, it.mkt, it.qty = now - HR, 1000, 100
local before, after = H.Stats(it, now), H.Stats(compacted(it), now)
assert(before.sold7 == 0, "nothing sold before compaction")
assert(after.sold7 == 0, "compaction made " .. after.sold7 .. " sales out of dips that came back")
assert(after.soldPerDay == before.soldPerDay)

-- neon-math-deals C5: A 12:00 (100), a glitchy B 12:15 (10, 90 "sold"), C 12:30 (100)
it = { h = {} }
local d3 = math.floor((now - 3 * DAY) / DAY) * DAY + 12 * HR
add(it.h, d3, 1000, 100, 0)
add(it.h, d3 + 900, 1000, 10, 90)
add(it.h, d3 + 1800, 1000, 100, 0)
add(it.h, now - HR, 1000, 100, 0)
it.seen, it.mkt, it.qty = now - HR, 1000, 100
local c = compacted(it)
assert(#c.h == 8 and c.h[4] == 0, "a 15-minute dip is still not a sale once compacted")
assert(H.Stats(c, now).sold7 == H.Stats(it, now).sold7)

-- real sales in a bucket still add up: 100 -> 90 -> 80 within 6 hours
it = { h = {} }
add(it.h, d3, 1000, 100, 0)
add(it.h, d3 + HR, 1000, 90, 10)
add(it.h, d3 + 2 * HR, 1000, 80, 10)
add(it.h, now - HR, 1000, 80, 0)
it.seen, it.mkt, it.qty = now - HR, 1000, 80
c = compacted(it)
assert(c.h[4] == 20 and H.Stats(c, now).sold7 == 20 and H.Stats(it, now).sold7 == 20)

-- a bucket that ends sold out keeps its last price with that price's quantity (not 0)
it = { h = {} }
add(it.h, d3, 500, 10, 0)
add(it.h, d3 + 4 * HR, 0, 0, 10)
c = H.Compact(it.h, now, H.STRIDE, 4)
assert(#c == 4 and c[2] == 500 and c[3] == 10, "a price with no quantity: " .. c[2] .. " x" .. c[3])
assert(c[1] == d3 + 4 * HR and c[4] == 10, "the sell-out's time and its sales stay")

-- a troll's 23:55 listing doesn't become a whole day's price (days over 14 days old)
it = { h = {} }
local d20 = math.floor((now - 20 * DAY) / DAY) * DAY
add(it.h, d20 - 3 * HR, 100, 50, 0)
for k = 0, 19 do add(it.h, d20 + k * HR, 100, 50, 0) end
add(it.h, d20 + 23 * HR + 3300, 500, 1, 0)
add(it.h, d20 + DAY + HR, 100, 50, 0)
c = H.Compact(it.h, now, H.STRIDE, 4)
local found
for i = 1, #c, 4 do
  if c[i] >= d20 and c[i] < d20 + DAY then found = true; assert(c[i + 1] == 100 and c[i + 2] == 50, "the troll's price replaced the day's") end
end
assert(found)

-- the index (2 numbers a point, nothing summed) compacts as before
local idx = { now - 20 * DAY, 100, now - 20 * DAY + HR, 101, now, 102 }
local ci = H.Compact(idx, now, 2)
assert(#ci == 4 and ci[2] == 101 and ci[4] == 102)
print("ok")
