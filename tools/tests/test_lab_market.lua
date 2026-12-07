-- The Lab: a strategy that lost gold on average isn't ranked even when its average %
-- looks good; switching market mid-test drops the test; the days covered are read
-- from saved (packed) histories without unpacking them, the same as from unpacked ones;
-- an item with too few prices of its own still isn't counted as tested.
local fi, env = dofile("tools/tests/addon.lua")
local frames = {}
local makeFrame = env.CreateFrame
env.CreateFrame = function(...) local f = makeFrame(...); frames[#frames + 1] = f; return f end
local NOW = 1800000000
env.time = function() return NOW end
local home, neutral = { items = {}, lastScan = 1 }, { items = {}, lastScan = 1 }
fi.db = { realms = { home = home, neutral = neutral } }
fi.market = "home"
local shown = home
function fi:Realm() return shown end
function fi:CutRate(m) return ((m or self.market) == "neutral") and 0.15 or 0.05 end
function fi:Item(id) return shown.items[id] end
fi.Pack = { Items = function() return {} end, Walk = function(_, _, _, own) return own end,
  Time = function() return nil end, Days = function() return {} end }
fi.Auctions = { DepositEach = function() return 0 end }
fi.Alerts = { List = function() return {} end }
fi.load("History")
fi.load("Lab")
local H, LB = fi.History, fi.Lab
H.Stats = function() return { soldPerDay = 5 } end
local worker = frames[#frames]
local done = 0
fi:On("FI_LAB_DONE", function() done = done + 1 end)
local function finish()
  for _ = 1, 100 do
    if not LB.running then return end
    worker.OnUpdate()
  end
end

-- 1. neon C19: Monday -> Tuesday three weeks running: 10g -> 14g, 10g -> 14g, 100g -> 80g.
-- +29%, +29%, -26%: averages +10% and wins 2 of 3, but loses 6.8g a trade on average.
local function weeks(trades)
  local s = { days = {}, price = {}, sold = {}, dep = 0 }
  local d0 = 20000 -- (moved on to a Monday)
  while LB.Weekday(d0) ~= 1 do d0 = d0 + 1 end
  for w = 0, #trades - 1 do
    for k = 0, 6 do
      local d = d0 + w * 7 + k
      s.days[#s.days + 1] = d
      s.price[d] = k == 0 and trades[w + 1][1] or k == 1 and trades[w + 1][2] or 120000
      s.sold[d] = 5
    end
  end
  return s
end
local series = {}
function LB:Series(id) return series[id] end
series[1] = weeks({ { 100000, 140000 }, { 100000, 140000 }, { 1000000, 800000 } })
series[2] = weeks({ { 100000, 140000 }, { 100000, 140000 }, { 100000, 140000 } })
home.items[1] = { h = { NOW, 1, 1, 0 } }
home.items[2] = { h = { NOW, 1, 1, 0 } }
for k = 1, 8 do
  local h = home.items[1].h
  h[#h + 1], h[#h + 2], h[#h + 3], h[#h + 4] = NOW + k, 1, 1, 0
end
home.items[2].h = home.items[1].h
-- 4. and one with too few prices of its own
home.items[3] = { h = { NOW, 1, 1, 0 } }
series[3] = series[2]
LB:Run({ basket = "All", strategy = "weekly", buyDow = 1, sellDow = 2 })
finish()
assert(done == 1 and LB.results, "the test finished")
local ranked = {}
for _, row in ipairs(LB.results.rows) do ranked[row.id] = row end
assert(ranked[2], "the steady one is ranked")
assert(not ranked[1], "a loss in gold on average isn't ranked")
assert(not ranked[3] and LB.results.total == 2, "too few prices: not tested, not counted")

-- 2. neon C13: the market is switched while the test runs
local calls = 0
function LB:Series(id)
  calls = calls + 1
  if calls == 1 then shown = neutral; fi.market = "neutral" end
  return series[id]
end
LB.results = nil
LB:Run({ basket = "All", strategy = "weekly", buyDow = 1, sellDow = 2 })
finish()
assert(not LB.running and not LB.results and done == 1, "switching market drops the test")
shown, fi.market = home, "home"

-- 3. neon-perf-open 5: coverage from packed histories, without unpacking them
local cov = { items = {} }
local packedRealm = { items = {} }
local function add(id, times)
  local h = {}
  for _, t in ipairs(times) do h[#h + 1], h[#h + 2], h[#h + 3], h[#h + 4] = t, 5000, 3, 1 end
  cov.items[id] = { h = h }
  packedRealm.items[id] = { hs = H.Pack(h) }
end
add(10, { NOW - 30 * 86400, NOW - 29 * 86400 + 77, NOW - 3 * 86400 })
add(11, { NOW - 20 * 86400, NOW - 5 * 3600 })
add(12, { NOW - 10 * 86400 })
cov.items[13] = { h = {} }
packedRealm.items[13] = { h = {} }
fi.db.realms.packed = packedRealm
H.WatchPacked()
local d1, f1 = LB:CoverageNow(cov)
local d2, f2 = LB:CoverageNow(packedRealm)
assert(d1 == 31 and f1 == NOW - 30 * 86400, "unpacked: " .. tostring(d1))
assert(d2 == d1 and f2 == f1, "packed reads the same: " .. tostring(d2) .. " " .. tostring(f2))
for id = 10, 12 do assert(rawget(packedRealm.items[id], "h") == nil, "not unpacked") end
print("ok")
