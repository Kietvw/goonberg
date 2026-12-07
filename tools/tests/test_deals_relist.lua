-- Flips and rare finds relist under every cheaper listing they don't buy: the listings
-- between what you'd buy and the first "wall", the ones a sales cap leaves, and the ones
-- a stricter Min margin leaves. Worked examples from the deals audits.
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
local function near(a, b) return a ~= nil and math.abs(a - b) < 0.01 end
-- six days of scans every 6 hours at `price`, 50 listed, `sold` gone each time
local function steady(id, price, sold)
  for k = 24, 1, -1 do point(id, NOW - k * 6 * 3600, price, 50, sold) end
end
local function scan(id, book)
  local qty = 0
  for i = 2, #book, 2 do qty = qty + book[i] end
  H.Record(realm, id, NOW, book[1], book[1], qty, #book / 2, H.Depth(book, 10))
end

-- 1. A listing between what you'd buy and the first wall (opus #4): 88s is left and
-- undercuts a 91s99c relist. fair 1g; book 50s, 88s, 92s x5, 1g20 x40.
steady(1001, 10000, 5)
scan(1001, { 5000, 1, 8800, 1, 9200, 5, 12000, 40 })
-- 2. Neutral AH, nothing bought at 68g x20 (neon C1): relisting under them loses money.
steady(1002, 1000000, 5)
scan(1002, { 600000, 1, 680000, 20, 820000, 1 })
-- 3. The sales cap leaves 50 at 73s (neon C1, scaled): ~0.3 sold a day, so 1 is counted.
for k = 24, 1, -1 do point(1003, NOW - k * 6 * 3600, 10000, 50, (k == 5 or k == 13) and 1 or 0) end
scan(1003, { 7000, 1, 7300, 50, 10000, 1 })
-- 4. A stricter margin leaves the 70g one: fair 100g, book 50g, 70g, 95g (wall).
steady(1004, 1000000, 5)
scan(1004, { 500000, 1, 700000, 1, 950000, 1 })
-- 5. Rare find (opus t16): usual 100g, typical low 95g, book 50g, 92g, 1g20. The 92g
-- listing is left, so it relists at 91g99s99c, not 100g.
for d = 0, 29 do realm.scanDays[math.floor((NOW - d * DAY) / DAY)] = true end
local prices = { 1000000, 1000000, 950000, 1000000, 1000000, 1000000, 1000000, 1000000 }
for k, p in ipairs(prices) do
  local t = NOW - (30 - 3 * k) * DAY
  point(1005, t, p, 1, 0); point(1005, t + 3600, p, 1, 0)
end
scan(1005, { 500000, 1, 920000, 1, 1200000, 1 })

fi.market = "home"
DL:Find(NOW)
local d = raw(1001)
assert(d and d.kind == "Flip", "the flip is still found")
assert(d.relist == 8799 and d.wall == 8800, "relist under the 88s left behind: " .. tostring(d.relist))
assert(near(d.profit, 8799 * 0.95 - 5000) and d.units == 1, "profit from the final relist: " .. tostring(d.profit))
assert(raw(1003) == nil, "capped at 1, the 50 left at 73s make it a loss: no deal")
d = raw(1004)
assert(d and d.relist == 949999 and d.units == 2, "at 5% both are bought under the 95g wall")
local u, p, listed, re = DL:At(d, 0.30)
assert(u == 1 and re and re[1] == 699999 and re[2] == 700000, "at 30% the 70g one is left: relist under it")
assert(near(p, 699999 * 0.95 - 500000) and listed == 1)
assert(DL:At(d, 0.50) == nil, "at 50% it's no deal at all")
local f = DL:Filter({ d }, 0.30)[1]
assert(f.relist == 699999 and near(f.worth, 699999 * 0.95) and near(f.perItem, 699999 * 0.95 - 500000), "the row shows the margin's relist")
assert(near(f.margin, (699999 * 0.95 - 500000) / 500000 * 100))
d = raw(1005)
assert(d and d.kind == "Rare" and d.relist == 919999 and d.wall == 920000, "rare relists under 92g: " .. tostring(d and d.relist))
assert(near(d.profit, 919999 * 0.95 - 500000))

fi.market = "neutral"
DL:Find(NOW)
assert(raw(1002) == nil, "neutral AH: 20 left at 68g make it a loss, no deal")
print("ok")
