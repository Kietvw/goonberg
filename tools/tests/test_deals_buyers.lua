-- A flip needs buyers. A scan that missed listings (the next scan saw them all back) is
-- no sale, and a seller posting and cancelling all week (everything gone at once, then
-- back) is no buyer either: neither opens the gate for a bait listing.
-- The deal finder with real History, Suffix and Disenchant files and stubbed game parts
local fi, env = dofile("tools/tests/addon.lua")
local realm = { items = {}, scanDays = {} }
fi.settings = {}
fi.db = { realms = { home = realm } }
fi.market = "home"
function fi:Realm() return realm end
function fi:Item(id) return realm.items[id] end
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

-- 1. neon C17: 10 listed all week, nothing sold; one scan saw only 2 (recorded as 8 sold)
-- and the scan 15 minutes later saw all 10 again. Now 1 at 40s under them.
for k = 28, 1, -1 do
  local t = NOW - k * 6 * 3600
  point(4001, t, 10000, 10, 0)
  if k == 10 then point(4001, t + 600, 10000, 2, 8); point(4001, t + 900, 10000, 10, 0) end
end
H.Record(realm, 4001, NOW, 10000, 4000, 11, 2, { 4000, 1, 10000, 10 })
-- 2. opus #2: one seller posts 20 at 1g, a scan sees them, the next (2 hours later) sees
-- none (recorded as 20 sold), again for a week. Then an alt posts 2 at 40s. (Points as
-- the scans record them; History's compaction is another matter.)
local t, listed = NOW - 7 * 86400, false
while t < NOW - 3600 do
  if not listed then point(4002, t, 10000, 20, 0) else point(4002, t, 0, 0, 20) end
  listed = not listed
  t = t + 2 * 3600
end
H.Record(realm, 4002, NOW, 10000, 4000, 22, 2, { 4000, 2, 10000, 20 })
-- 3. Real sales while it stayed listed: still a flip
for k = 28, 1, -1 do point(4003, NOW - k * 6 * 3600, 10000, 10, k % 4 == 0 and 2 or 0) end
H.Record(realm, 4003, NOW, 10000, 4000, 11, 2, { 4000, 1, 10000, 10 })

DL:Find(NOW)
assert(raw(4001) == nil, "a missed-listings dip is no buyer")
assert(raw(4002) == nil, "posting and cancelling all week is no buyer")
local d = raw(4003)
assert(d and d.kind == "Flip", "sales while it stayed listed still let the flip through")
print("ok")
