-- Deals and Resets doing less work for the same results: an item's stats are worked
-- out once per deal, disenchant materials are priced once per search, the background
-- search checks the clock before every item (doing at least one a frame), a guildmate's
-- scan with nobody looking and no pop-up to come starts no search, and Resets rows are
-- kept until something they come from changes.
local fi, env = dofile("tools/tests/addon.lua")
local frames = {}
local makeFrame = env.CreateFrame
env.CreateFrame = function(...) local f = makeFrame(...); frames[#frames + 1] = f; return f end
local realm = { items = {}, scanDays = {} }
fi.settings = {}
fi.db = { realms = { home = realm } }
fi.market = "home"
function fi:Realm() return realm end
function fi:Item(id) return realm.items[id] end
function fi:ValuePrice() return nil end
function fi:CutRate(m) return ((m or self.market) == "neutral") and 0.15 or 0.05 end
local debounced = {}
function fi:Debounce(key) debounced[#debounced + 1] = key end
function fi:Pending() return false end
function fi:ItemName(id) return "Item" .. id, false end
fi.Coins = function(c) return tostring(c) end
fi.Ago = function() return "ago" end
fi.GetItemInfo = function() return nil end
fi.GetItemInfoInstant = function(id) return id, nil, nil, nil, nil, 7, 0 end
fi.Pack = { Days = function() return {} end, Walk = function(_, _, _, own) return own end, Time = function() return nil end }
local matPrice, sellCalls = { [99001] = 5000, [99002] = 3000 }, {}
fi.Crafting = { SellPrice = function(_, id)
  sellCalls[id] = (sellCalls[id] or 0) + 1
  return matPrice[id]
end }
fi.Alerts = { Toast = function() end }
fi.Auctions = { DepositEach = function() return nil end }
local NOW = 1800000000
env.time = function() return NOW end
fi.load("History")
fi.load("Suffix")
fi.load("Disenchant/NoDE")
fi.load("Disenchant")
local before = #frames
fi.load("Deals")
local runner = frames[before + 1]
fi.load("Resets")
local H, DL, DE, RS = fi.History, fi.Deals, fi.Disenchant, fi.Resets
local deResults = { [7101] = { { 99001, 1, 2 } }, [7102] = { { 99001, 0.5, 1 }, { 99002, 0.5, 1 } } }
function DE:Results(id) return deResults[id] end
local function point(id, t, m, q, s)
  local it = realm.items[id]
  if not it then it = { h = {} }; realm.items[id] = it end
  local h = it.h
  h[#h + 1], h[#h + 2], h[#h + 3], h[#h + 4] = t, m, q, s or 0
  if q > 0 then it.mkt, it.seen, it.qty = m, t, q end
  return it
end
-- a flip: steady at 1g, 40s listed now
for k = 24, 1, -1 do point(7001, NOW - k * 6 * 3600, 10000, 50, 5) end
H.Record(realm, 7001, NOW, 10000, 4000, 51, 2, { 4000, 1, 10000, 50 })
-- another, its price falling over the week (a 7-day change to compare)
for k = 28, 1, -1 do point(7002, NOW - k * 6 * 3600, 10000 + k * 200, 50, 5) end
H.Record(realm, 7002, NOW, 10000, 4000, 51, 2, { 4000, 1, 10000, 50 })
-- two items to disenchant, both giving material 99001
for _, id in ipairs({ 7101, 7102 }) do
  realm.items[id] = { h = {}, seen = NOW, mkt = 100, min = 100, qty = 3, d = { 100, 3 }, dt = NOW }
end
-- the materials' own sales
for _, id in ipairs({ 99001, 99002 }) do
  for k = 24, 1, -1 do point(id, NOW - k * 6 * 3600, matPrice[id], 500, 20) end
end

-- 1. stats once per deal, material prices once per search
local statsCalls, realStats = {}, H.Stats
H.Stats = function(it, now) statsCalls[it] = (statsCalls[it] or 0) + 1; return realStats(it, now) end
local found = DL:Find(NOW)
local raw = {}
for _, d in ipairs(DL.last.raw) do raw[d.id] = d end
for _, id in ipairs({ 7001, 7002 }) do
  local it = realm.items[id]
  assert(raw[id] and raw[id].kind == "Flip", "a flip " .. id)
  assert(statsCalls[it] == 1, "stats worked out once: " .. tostring(statsCalls[it]))
  local st = realStats(it, NOW)
  assert(raw[id].soldPerDay == st.soldPerDay and raw[id].c7 == st.c7, "the same sales and 7-day change")
end
assert(raw[7002].c7 and raw[7002].c7 < 0, "its 7-day change is there")
assert(sellCalls[99001] == 1 and sellCalls[99002] == 1, "each material priced once: " .. tostring(sellCalls[99001]))
for _, id in ipairs({ 7101, 7102 }) do
  local de = DE:Value(id, DL.DE_PRICE_AGE)
  assert(raw[id] and raw[id].kind == "Disenchant" and raw[id].ref == de, "the same disenchant value " .. id)
end
assert(raw[7101].ref == 10000 and raw[7102].ref == 4000)
-- (and outside a search nothing is kept: a new price is read)
matPrice[99001] = 6000
assert(DE:Value(7101, DL.DE_PRICE_AGE) == 12000)
matPrice[99001] = 5000

-- 2. the background search: the clock checked before every item, one at least
fi.WorkUntil = function() return 0 end
env.debugprofilestop = function() return 1 end
DL:Run()
runner.OnUpdate(runner)
assert(DL.job and DL.job.i == 1, "one item in a busy frame")
for _ = 1, 10 do if DL.job then runner.OnUpdate(runner) end end
assert(not DL.job, "finished, an item a frame")
local again = {}
for _, d in ipairs(DL.last.raw) do again[d.id] = d end
for id, d in pairs(raw) do
  local e = again[id]
  assert(e and e.kind == d.kind and e.units == d.units and e.profit == d.profit and e.relist == d.relist
    and e.soldPerDay == d.soldPerDay and e.c7 == d.c7, "the same deal " .. id)
end
assert(#DL.last.raw == #found)

-- 3. a guildmate's scan: searched only while the Deals tab is on screen (or with their pop-ups on)
local visible = false
fi.DealsTab = { frame = { IsVisible = function() return visible end } }
debounced = {}
fi:Fire("FI_SCAN_DONE", NOW, "Guildie", "home")
assert(#debounced == 0, "nobody looking: no search")
visible = true
fi:Fire("FI_SCAN_DONE", NOW, "Guildie", "home")
assert(#debounced == 1, "the tab open: searched")
visible = false
fi.settings.guildDealAlerts = true
fi:Fire("FI_SCAN_DONE", NOW, "Guildie", "home")
assert(#debounced == 2, "their pop-ups on: searched")
fi.settings.guildDealAlerts = nil
fi:Fire("FI_SCAN_DONE", NOW, nil, "home")
assert(#debounced == 3, "your own scan: searched")

-- 4. Resets rows kept until something changes
realm.resets = { t = NOW, list = { { 7001, 1, 4000, 9999, 4000, 10000, 51, 10000 } } }
statsCalls = {}
local rows1 = RS:Rows()
local n1 = statsCalls[realm.items[7001]]
local rows2 = RS:Rows()
assert(statsCalls[realm.items[7001]] == n1, "asked again: not worked out again")
assert(rows2 == rows1 and rows1[1].soldPerDay == realStats(realm.items[7001], NOW).soldPerDay)
fi:Fire("FI_AUCTIONS_CHANGED")
local rows3 = RS:Rows()
assert(rows3 ~= rows1 and rows3[1].profit == rows1[1].profit and rows3[1].best == rows1[1].best, "worked out again, the same")
realm.resets = { t = NOW, list = { { 7001, 2, 8000, 9999, 4000, 10000, 51, 10000 } } }
assert(RS:Rows()[1].units == 2, "a new list is read")
print("ok")
