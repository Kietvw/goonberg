-- Arbitrage routes: the audit's worked examples (opus-math-arb). Each case builds both
-- markets' histories and checks the route that comes out (or that none does).
local fi, env = dofile("tools/tests/addon.lua")
fi.load("History")
local H = fi.History
local markets = { home = { items = {} }, neutral = { items = {} } }
function fi:Market(w) return markets[w] end
function fi:Item(id, realm) return realm.items[id] end
function fi:Price(id, realm) local it = realm.items[id]; return it and it.mkt end
fi.Suffix = { Variants = function() return nil end }
local deposit = 50
fi.Auctions = { DepositEach = function() return deposit end }
function fi:CutRate(m) return m == "neutral" and 0.15 or 0.05 end
fi.load("Arbitrage")
local ARB = fi.Arbitrage

local now = 1800000000
-- points: { hours ago, price, listed, sold }
local function hist(points)
  local h = {}
  for _, p in ipairs(points) do
    h[#h + 1] = now - p[1] * 3600; h[#h + 1] = p[2]; h[#h + 1] = p[3]; h[#h + 1] = p[4] or 0
  end
  return h
end
local function reset() markets.home.items, markets.neutral.items = {}, {} end
local function route(rows, from, to)
  for _, r in ipairs(rows) do if r.from == from and r.to == to then return r end end
end
-- home: 200 listed at 10g for 30 hours
local function homeDeep(id)
  local hp = {}
  for k = 30, 1, -1 do hp[#hp + 1] = { k, 100000, 200, 0 } end
  markets.home.items[id] = { h = hist(hp), mkt = 100000, min = 100000, qty = 200, seen = now - 3600,
    d = { 100000, 200 }, dt = now - 3600 }
end

-- --- B: a partial scan's dip that came back is not buyers ------------------------------
-- neutral: 100 listed at 20g, hourly for 30 hours; one scan 10 hours ago saw only 10
-- (history: sold 90) and the next, an hour later, saw 100 again. Nothing was sold.
do
  reset()
  local pts = {}
  for k = 30, 1, -1 do pts[#pts + 1] = k == 10 and { k, 200000, 10, 90 } or { k, 200000, 100, 0 } end
  markets.neutral.items[2] = { h = hist(pts), mkt = 200000, min = 199000, qty = 100, seen = now - 3600 }
  homeDeep(2)
  local buyers, pace = ARB.Buyers(markets.neutral.items[2], now)
  assert(buyers ~= true and pace == nil, "a dip that came back read as buyers: " .. tostring(pace))
  local r = route(ARB:Find(86400, now), "home", "neutral")
  assert(not r or r.net == nil, "B: a Net from no measured sales: " .. tostring(r and r.net))
  -- a real drop (no rebound) still counts as listings going
  pts = {}
  for k = 30, 1, -1 do pts[#pts + 1] = k <= 10 and { k, 200000, 60, k == 10 and 40 or 0 } or { k, 200000, 100, 0 } end
  markets.neutral.items[2] = { h = hist(pts), mkt = 200000, min = 199000, qty = 60, seen = now - 3600 }
  buyers, pace = ARB.Buyers(markets.neutral.items[2], now)
  assert(buyers == true and pace > 0, "a drop that stayed is buyers")
  -- price-pack points carry sold = -1: never sales
  pts = {}
  for k = 30, 1, -1 do pts[#pts + 1] = { k, 200000, 100, -1 } end
  assert(ARB.Buyers({ h = hist(pts) }, now) ~= true, "a price pack's -1 counted as sales")
end

print("ok")
