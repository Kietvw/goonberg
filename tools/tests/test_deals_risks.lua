-- A deal's risk flags and 7-day change are read from the prices its value came from
-- (with a price pack, its days too); a lone odd price at the scan before doesn't lower a
-- flip; the last day's price is labelled as such; merged data drops cached values.
-- The deal finder with real History, Suffix and Disenchant files and stubbed game parts
local fi, env = dofile("tools/tests/addon.lua")
local realm = { items = {}, scanDays = {} }
fi.settings = {}
fi.db = { realms = { home = realm } }
fi.market = "home"
local views = {}
function fi:Realm() return realm end
function fi:Item(id) return views[id] or realm.items[id] end
function fi:ValuePrice() return nil end
function fi:CutRate(m) return ((m or self.market) == "neutral") and 0.15 or 0.05 end
function fi:Debounce() end
function fi:ItemName(id) return "Item" .. id, false end
fi.Coins = function(c) return tostring(c) end
fi.Ago = function() return "ago" end
fi.GetItemInfo = function() return nil end
fi.GetItemInfoInstant = function(id) return id, nil, nil, nil, nil, 7, 0 end
fi.Pack = { Days = function() return {} end, Walk = function(_, _, _, own) return own end }
fi.Crafting = { SellPrice = function() return nil end }
fi.Alerts = { Toast = function() end }
local NOW = 1800000000
env.time = function() return NOW end
fi.load("History")
fi.load("Suffix")
fi.load("Disenchant/NoDE")
fi.load("Disenchant")
fi.load("Deals")
local H, DL = fi.History, fi.Deals
local DAY = 86400
local function point(id, t, m, q, s)
  local it = realm.items[id]
  if not it then it = { h = {} }; realm.items[id] = it end
  local h = it.h
  h[#h + 1], h[#h + 2], h[#h + 3], h[#h + 4] = t, m, q, s or 0
  if q > 0 then it.mkt, it.seen, it.qty = m, t, q end
  return it
end
local function raw(id)
  for _, d in ipairs(DL.last.raw) do if d.id == id then return d end end
end
local function flagged(d, key)
  for _, r in ipairs(d.risks or {}) do if r.key == key then return true end end
end

-- 1. neon C6 / opus M6: two days of your own scans at 4g; the price pack has it at 10g
-- until 6 days ago. Its value comes from both, and so do its flags.
for k = 8, 1, -1 do point(8001, NOW - k * 6 * 3600, 40000, 30, 2) end
H.Record(realm, 8001, NOW, 40000, 20000, 31, 2, { 20000, 1, 40000, 30 })
local own = realm.items[8001]
local view = { h = {}, mkt = own.mkt, seen = own.seen, qty = own.qty }
for back = 20, 7, -1 do
  local t = NOW - back * DAY
  view.h[#view.h + 1], view.h[#view.h + 2], view.h[#view.h + 3], view.h[#view.h + 4] = t, 100000, 30, -1
end
for back = 6, 3, -1 do
  local t = NOW - back * DAY
  view.h[#view.h + 1], view.h[#view.h + 2], view.h[#view.h + 3], view.h[#view.h + 4] = t, 40000, 30, -1
end
for i = 1, #own.h do view.h[#view.h + 1] = own.h[i] end
views[8001] = view
-- 2. neon nit 4: steady at 1g; the scan an hour ago saw one lone listing at 10s
for k = 24, 1, -1 do point(8002, NOW - k * 6 * 3600, 10000, 50, 5) end
point(8002, NOW - 3600, 1000, 1, 0)
-- (this scan as recorded, without History's check on a price rising: not tested here)
local it = point(8002, NOW, 10000, 51, 0)
it.min, it.d, it.dt = 5000, { 5000, 1, 10000, 50 }, NOW
-- 3. neon nit 2: 1g for days, 60s over the last day (scans 20 and 14 hours ago)
for _, back in ipairs({ 84, 72, 60, 48, 36 }) do point(8003, NOW - back * 3600, 10000, 20, 0) end
point(8003, NOW - 20 * 3600, 6000, 20, 0); point(8003, NOW - 14 * 3600, 6000, 20, 0)
H.Record(realm, 8003, NOW, 6000, 4000, 21, 2, { 4000, 1, 10000, 20 })
-- 4. merged data: priced at 1g, then an import says 60s
for k = 24, 1, -1 do point(8004, NOW - k * 6 * 3600, 10000, 50, 5) end
H.Record(realm, 8004, NOW, 10000, 4000, 51, 2, { 4000, 1, 10000, 50 })

DL:Find(NOW)
local d = raw(8001)
assert(d and d.kind == "Flip", "a flip")
assert(d.c7 and d.c7 < -50, "its 7-day change includes the pack's 10g: " .. tostring(d.c7))
assert(flagged(d, "falling"), "flagged falling")
d = raw(8002)
assert(d and d.kind == "Flip" and d.basis == "fair", "the lone 10s listing doesn't lower it")
d = raw(8003)
assert(d and d.basis == "day" and d.base == 6000, "the last day's price, labelled as such: " .. tostring(d and d.basis))
d = raw(8004)
assert(d and d.relist == 9999)
local h = realm.items[8004].h
for i = 1, #h - 4, 4 do h[i + 1] = 6000 end
fi:Fire("FI_DATA_MERGED", "Auctionator")
DL:Find(NOW)
d = raw(8004)
assert(d and d.base == 6000 and d.relist == 6000, "after merged data the value is worked out again")
print("ok")
