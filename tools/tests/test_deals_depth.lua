-- A scan keeps only the cheapest 10 prices. When more were listed above them, a flip
-- doesn't assume an empty book there, and "Listed in total" is everything listed.
-- A suffix flip is stamped with when that suffix was seen.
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
-- six days of scans every 6 hours at `price`, 50 listed, `sold` gone each time
local function steady(id, price, sold)
  for k = 24, 1, -1 do point(id, NOW - k * 6 * 3600, price, 50, sold) end
end
local function scan(id, book)
  local qty = 0
  for i = 2, #book, 2 do qty = qty + book[i] end
  H.Record(realm, id, NOW, book[1], book[1], qty, #book / 2, H.Depth(book, 10))
end

-- 1. opus #5: fair 1g; 12 single listings from 50s to 55s50, then 10 at 90s. Only 50s to
-- 54s50 are kept, so the 90s wall is never seen: no relist at the full 1g.
steady(3001, 10000, 5)
local book = {}
for k = 0, 11 do book[#book + 1] = 5000 + 50 * k; book[#book + 1] = 1 end
book[#book + 1] = 9000; book[#book + 1] = 10
scan(3001, book)
-- 2. A real wall among the kept prices, and more listed above them: 9 singles from 50s,
-- 10 at 90s, 50 at 95s (not kept)
steady(3002, 10000, 5)
book = {}
for k = 0, 8 do book[#book + 1] = 5000 + 50 * k; book[#book + 1] = 1 end
book[#book + 1] = 9000; book[#book + 1] = 10
book[#book + 1] = 9500; book[#book + 1] = 50
scan(3002, book)
-- 3. A suffix flip: the item was scanned a minute ago, this suffix 45 minutes ago (neon C22)
steady(3003, 10000, 5)
scan(3003, { 6000, 1, 10000, 5 })
local today = math.floor(NOW / DAY)
realm.sfx = { [3003] = { [7] = {
  n = "Thing of the Owl", seen = NOW - 2700, mkt = 12000, min = 12000, qty = 3, d = { 12000, 1, 21000, 2 },
  h = { today - 4, 20000, today - 3, 20000, today - 2, 20000, today - 1, 20000, today, 12000 },
} } }

DL:Find(NOW)
assert(raw(3001) == nil, "the 90s wall wasn't kept: relisting at 1g would assume nothing is listed above 54s50")
local d = raw(3002)
assert(d and d.kind == "Flip" and d.wall == 9000 and d.relist == 8999, "a kept wall still sets the relist")
assert(d.totalListed == 69, "listed in total counts the 50 above the kept prices: " .. tostring(d.totalListed))
assert(not d.unseenAbove)
d = raw(3003)
assert(d and d.suffix == 7 and d.seen == NOW - 2700, "a suffix deal is as old as that suffix's scan")
assert(d.totalListed == 3, "and lists that suffix's own quantity")
-- every kept price bought, more listed above them: the next listing is taken as just
-- above the dearest kept one, so the relist can't be the full 1g
d = { kind = "Flip", price = 5000, relist = 10000, keep = 0.95, worth = 9500, qtyKnown = true,
  levels = { 5000, 1, 5100, 1 } }
assert(DL:At(d, 0.05) == 2, "a whole book: relisted at its value")
d.cutShort = true
assert(DL:At(d, 0.05) == nil, "a cut-off book: no relist above what wasn't seen")
print("ok")
