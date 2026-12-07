-- Arbitrage's "buyers" where you'd sell (neon-math-arb #6, #7):
--  - listings going count only at points that can't measure sales (daily / price pack);
--    at scans, a seller posting and pulling stock is not buyers
--  - a sell-out (nothing left listed) is not sales, as in H.SoldListed
--  - sales measured there and none sold: no route, whatever the listings did
--  - the rebound rule for listings going is H.SoldAt's (90% of the drop back, scans only)
--  - Goonberg Data's later count of 0 listed is "nothing to buy", even when its last price
--    is older than your scan
local fi, env = dofile("tools/tests/addon.lua")
fi.load("History")
local H = fi.History
local markets = { home = { items = {} }, neutral = { items = {} } }
function fi:Market(w) return markets[w] end
local itemOverride
function fi:Item(id, realm)
  if itemOverride then local v = itemOverride(id, realm); if v then return v end end
  return realm.items[id]
end
function fi:Price(id, realm) local it = realm.items[id]; return it and it.mkt end
fi.Suffix = { Variants = function() return nil end }
fi.Auctions = { DepositEach = function() return 50 end }
function fi:CutRate(m) return m == "neutral" and 0.15 or 0.05 end
fi.load("Arbitrage")
local ARB = fi.Arbitrage

local now = 1800000000
local D = H.DAILY
-- points: { hours ago, price, listed, sold }
local function hist(points)
  local h = {}
  for _, p in ipairs(points) do
    h[#h + 1] = now - p[1] * 3600; h[#h + 1] = p[2]; h[#h + 1] = p[3]; h[#h + 1] = p[4] or 0
  end
  return h
end
local function reset() markets.home.items, markets.neutral.items = {}, {}; itemOverride = nil end
local function route(from, to)
  for _, r in ipairs(ARB:Find(86400, now)) do if r.from == from and r.to == to then return r end end
end
-- home: 200 listed at 10g for 30 hours
local function homeDeep(id)
  local hp = {}
  for k = 30, 1, -1 do hp[#hp + 1] = { k, 100000, 200, 0 } end
  markets.home.items[id] = { h = hist(hp), mkt = 100000, min = 100000, qty = 200, seen = now - 3600,
    d = { 100000, 200 }, dt = now - 3600 }
end

-- --- A: stock posted and pulled, measured sales 0: no route ------------------------------
-- neutral: 10 listed at 20g, scanned every 2 hours for 72 hours, nothing sold; twice 20
-- more were posted and pulled again (30 -> 10). It used to read as buyers at 13.3 a day
-- and a route of 10 units, Net 69.1g.
do
  reset()
  local pts = {}
  for k = 72, 2, -2 do pts[#pts + 1] = { k, 200000, (k == 40 or k == 20) and 30 or 10, 0 } end
  markets.neutral.items[1] = { h = hist(pts), mkt = 200000, min = 199000, qty = 10, seen = now - 2 * 3600 }
  homeDeep(1)
  assert(H.Stats(markets.neutral.items[1], now).soldPerDay == 0)
  assert(ARB.Buyers(markets.neutral.items[1], now) == false, "A: posted and pulled read as buyers")
  assert(not route("home", "neutral"), "A: a route where none sold")
end

-- --- B3: a lone seller sells out and relists 6 hours later: no buyers ---------------------
do
  reset()
  local pts = {}
  for k = 72, 2, -2 do
    if k == 10 then pts[#pts + 1] = { k, 0, 0, 5 }
    elseif k == 8 or k == 6 then pts[#pts + 1] = { k, 0, 0, 0 }
    else pts[#pts + 1] = { k, 200000, 5, 0 } end
  end
  markets.neutral.items[1] = { h = hist(pts), mkt = 200000, min = 199000, qty = 5, seen = now - 2 * 3600 }
  homeDeep(1)
  assert(H.SoldListed(markets.neutral.items[1], now, 3) == 0)
  assert(ARB.Buyers(markets.neutral.items[1], now) ~= true, "B3: a sell-out read as buyers")
  assert(not route("home", "neutral"), "B3: a route from a sell-out")
end

-- --- real measured sales: the route is as before ----------------------------------------
-- neutral: 30 listed at 20g, 2 sold every 2 hours (24 a day) for 72 hours
do
  reset()
  local pts = {}
  for k = 72, 2, -2 do pts[#pts + 1] = { k, 200000, 30, 2 } end
  markets.neutral.items[1] = { h = hist(pts), mkt = 200000, min = 195000, qty = 30, seen = now - 2 * 3600 }
  homeDeep(1)
  local buyers, pace = ARB.Buyers(markets.neutral.items[1], now)
  assert(buyers == true and pace == 24)
  local r = route("home", "neutral")
  assert(r, "a real market lost its route")
  -- (the same numbers the code gave before the change) about 24.7 a day for 3 days, all
  -- at 10g; sold at just under the 19.5g listing
  assert(r.units == 74 and r.cap == 74 and math.abs(r.soldPerDay - 24.685714285714) < 1e-9
    and not r.paceFromListings, r.units)
  assert(r.sell == 194999 and r.cost == 7400000)
  assert(math.abs(r.net - 74 * (194999 * 0.85 - 100000)) < 1e-6)
end

-- --- price pack points only: listings going still say buyers (no sales measured) --------
do
  reset()
  local pts = {}
  for k = 30, 1, -1 do pts[#pts + 1] = { k, 200000, k <= 10 and 80 or 100, D } end
  assert(ARB.Buyers({ h = hist(pts) }, now) == true, "a pack's listings going are its only sign of buyers")
  -- the same drop at scans that measured no sales: not buyers
  pts = {}
  for k = 30, 1, -1 do pts[#pts + 1] = { k, 200000, k <= 10 and 80 or 100, 0 } end
  assert(ARB.Buyers({ h = hist(pts) }, now) ~= true)
  -- a pack-only market with listings going: a route paced by them, capped at what's listed
  pts = {}
  for k = 30, 1, -1 do pts[#pts + 1] = { k, 200000, k <= 10 and 20 or 40, D } end
  markets.neutral.items[1] = { h = hist(pts), mkt = 200000, min = 199000, qty = 20, seen = now - 3600 }
  homeDeep(1)
  local r = route("home", "neutral")
  assert(r and r.paceFromListings and r.units == 20 and r.soldPerDay > 0)
  -- the same with a few scans in it that watched 4 hours and saw nothing sold: no route
  pts = {}
  for k = 30, 1, -1 do pts[#pts + 1] = { k, 200000, k <= 10 and 20 or 40, k <= 4 and 0 or D } end
  markets.neutral.items[1].h = hist(pts)
  assert(H.Stats(markets.neutral.items[1], now).soldPerDay == 0)
  assert(not route("home", "neutral"), "measured 0 sold, paced by listings going")
end

-- --- the rebound rule for listings going: H.SoldAt's ------------------------------------
do
  -- pack points 100 -> 95; a scan an hour later sees 96 (not 95 + 90% of 5): 5 went
  local pts = {}
  for k = 30, 12, -1 do pts[#pts + 1] = { k, 200000, 100, D } end
  pts[#pts + 1] = { 11, 200000, 95, D }
  pts[#pts + 1] = { 10, 200000, 96, 0 }
  for k = 9, 1, -1 do pts[#pts + 1] = { k, 200000, 96, D } end
  local b, pace = ARB.Buyers({ h = hist(pts) }, now)
  assert(b == true and pace > 0, "a drop that didn't come back")
  -- ...the scan sees 100 again: a scan that missed listings
  pts[21] = { 10, 200000, 100, 0 }
  for k = 22, #pts do pts[k][3] = 100 end
  assert(ARB.Buyers({ h = hist(pts) }, now) ~= true, "a dip that came back")
  -- ...only a scan says they came back: a pack point at 100 doesn't
  pts[21] = { 10, 200000, 100, D }
  assert(ARB.Buyers({ h = hist(pts) }, now) == true)
end

-- --- #7: Goonberg Data's later count says none listed (its last price older) -------------
do
  reset()
  local pts = {}
  for k = 72, 2, -2 do pts[#pts + 1] = { k, 200000, 30, 2 } end
  markets.neutral.items[1] = { h = hist(pts), mkt = 200000, min = 195000, qty = 30, seen = now - 2 * 3600 }
  local hp = {}
  for k = 30, 1, -1 do hp[#hp + 1] = { k, 100000, 5, 0 } end
  local own = { h = hist(hp), mkt = 100000, min = 100000, qty = 5, seen = now - 3600, d = { 100000, 5 }, dt = now - 3600 }
  markets.home.items[1] = own
  assert(route("home", "neutral"), "the route before the snapshot")
  -- the view Pack.lua builds: own price and time (packT nil), the snapshot's 0 listed
  local view = setmetatable({ qty = 0 }, { __index = own })
  itemOverride = function(id, realm) if realm == markets.home and id == 1 then return view end end
  assert(not route("home", "neutral"), "a route with none listed to buy")
end

print("ok")
