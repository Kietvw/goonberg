-- H.SoldAt: a dip is a scan that missed listings only when (nearly) all of the units
-- that left came back by a scan within 3 hours. A small sale followed by a scan that
-- still sees the lower stock is a sale (opus-math-arb, "SoldAt zeroes small sales").
local fi = dofile("tools/tests/addon.lua")
fi.load("History")
local H = fi.History
local t0, hr = 20000 * 86400, 3600

-- history of quantities, one scan an hour apart; each point's sold = the drop
local function hist(qs, gap)
  local h = {}
  for k, q in ipairs(qs) do
    local prev = qs[k - 1]
    local n = #h
    h[n + 1], h[n + 2], h[n + 3], h[n + 4] = t0 + (k - 1) * (gap or hr), 100, q, prev and math.max(0, prev - q) or 0
  end
  return h
end

-- 100 -> 95 -> 95: 5 sold (it used to be 0: 95 >= 90% of 100)
assert(H.SoldAt(hist({100, 95, 95}), 5) == 5, "a small sale followed by a steady scan is a sale")
-- 100 -> 50 -> 100: a scan that missed half the listings
assert(H.SoldAt(hist({100, 50, 100}), 5) == 0, "a dip that came back is not a sale")
-- 100 -> 95 -> 100: the five came back
assert(H.SoldAt(hist({100, 95, 100}), 5) == 0, "five gone and five back is not a sale")
-- 100 -> 50 -> 94: 44 of the 50 back is under 90% of them: 50 sold (and restocked)
assert(H.SoldAt(hist({100, 50, 94}), 5) == 50)
-- 100 -> 50 -> 95: 45 of 50 back is 90%: a dip
assert(H.SoldAt(hist({100, 50, 95}), 5) == 0)
-- the third scan over 3 hours later: no rebound test, as before
assert(H.SoldAt(hist({100, 50, 100}, 4 * hr), 5) == 50)
-- a sell-out that comes back in full is still a dip
assert(H.SoldAt(hist({100, 0, 100}), 5) == 0)

-- Stats over a deep, steady market: 1000 listed, 10 sold an hour for 12 hours
local qs = {}
for k = 1, 13 do qs[k] = 1000 - (k - 1) * 10 end
local it = { h = hist(qs), mkt = 100, qty = qs[13], seen = t0 + 12 * hr }
local s = H.Stats(it, t0 + 12 * hr)
assert(s.sold24 == 120, "every hour's 10 sold count: " .. s.sold24)
assert(s.soldPerDay == 240)
print("ok")
