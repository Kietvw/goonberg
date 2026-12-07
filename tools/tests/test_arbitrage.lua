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

-- a healthy neutral market at about 20g, 30 listed, 2 sold every 2 hours
local function neutralHealthy(id)
  local pts = {}
  for k = 72, 2, -2 do pts[#pts + 1] = { k, 200000, 30, 2 } end
  markets.neutral.items[id] = { h = hist(pts), mkt = 200000, min = 195000, qty = 30, seen = now - 2 * 3600 }
end

-- --- A: nothing listed on the buying side: no route ---------------------------------
-- home had 5 at 10g two hours ago; the scan an hour ago found none
do
  reset()
  neutralHealthy(1)
  local pts = {}
  for k = 72, 2, -2 do pts[#pts + 1] = { k, 100000, 5, 0 } end
  markets.home.items[1] = { h = hist(pts), mkt = 100000, min = 100000, qty = 5, seen = now - 2 * 3600,
    d = { 100000, 5 }, dt = now - 2 * 3600 }
  assert(route(ARB:Find(86400, now), "home", "neutral"), "A: the route before the sell-out")
  H.Record(markets.home, 1, now - 3600, 0, nil, 0, 0, nil)
  assert(not route(ARB:Find(86400, now), "home", "neutral"), "A: a route with nothing listed to buy")
end

-- --- C: no evidence of buyers where you'd sell: no route ------------------------------
-- neutral: 4 points over 20 hours, 3 listed, no sales (too little to tell)
do
  reset()
  markets.neutral.items[3] = { h = hist({ { 20, 200000, 3, 0 }, { 14, 200000, 3, 0 }, { 8, 200000, 3, 0 }, { 1, 200000, 3, 0 } }),
    mkt = 200000, min = 200000, qty = 3, seen = now - 3600 }
  homeDeep(3)
  assert(ARB.Buyers(markets.neutral.items[3], now) == nil)
  assert(not route(ARB:Find(86400, now), "home", "neutral"), "C: a route with no buyers seen")
end

-- --- a market selling at about 15g, buying side 5 at 10g and 50 at 12g -----------------
-- (opus-math-arb, Modelling C): neutral sells 10 every 5 hours (no rebounds)
local function marginCase()
  reset()
  local pts = {}
  for k = 60, 1, -5 do pts[#pts + 1] = { k, 150000, 40, 10 } end
  local h = hist(pts)
  markets.neutral.items[5] = { h = h, mkt = 150000, min = 155000, qty = 40, seen = h[#h - 3] }
  local hp = {}
  for k = 60, 1, -5 do hp[#hp + 1] = { k, 120000, 55, 0 } end
  local hh = hist(hp)
  markets.home.items[5] = { h = hh, mkt = 120000, min = 100000, qty = 55, seen = hh[#hh - 3],
    d = { 100000, 5, 120000, 50 }, dt = hh[#hh - 3] }
  return route(ARB:Find(86400, now), "home", "neutral")
end

-- --- Capital counts the deposit you pay up front ----------------------------------------
do
  deposit = 50
  local r = marginCase()
  assert(r and r.units > 0 and r.deposit == 50)
  assert(r.capital == r.cost + 50 * r.units, ("capital %s, cost %s, units %s"):format(r.capital, r.cost, r.units))
end

-- --- Net at the screen's Min margin: the 50 units at 12g (about 6%) aren't a 20% trade ----
do
  deposit = nil
  local r = marginCase()
  -- the row's margin is the cheapest unit's: about 27.5%, so it passes "Min margin 20%"
  assert(r.margin > 20 and r.margin < 30, "margin " .. r.margin)
  assert(r.units == 55, "the full walk: " .. r.units)
  local units, cost, net, top, capital = ARB.AtMargin(r, 20)
  assert(units == 5 and cost == 500000 and top == 100000 and capital == 500000, ("at 20%%: %s units, %s"):format(units, cost))
  assert(math.abs(net - 5 * (r.keep - 100000)) < 1e-6 and net > 0)
  -- at 5% every unit still counts, as before
  units, cost, net = ARB.AtMargin(r, 5)
  assert(units == 55 and cost == 6500000 and math.abs(net - r.net) < 1e-6)
end

print("ok")
