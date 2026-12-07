-- Gear flips judged per random suffix get the guards plain flips have: the item needs
-- buyers, a suffix whose price fell lately is worth that, its risk flags come from that
-- suffix's own days, its units are its share of the item's sales, and a pop-up for one
-- suffix doesn't hide a later one for another suffix of the same item.
-- The deal finder with real History, Suffix and Disenchant files and stubbed game parts
local fi, env = dofile("tools/tests/addon.lua")
local realm = { items = {}, scanDays = {} }
fi.settings = { dealAlertGold = 100, rareAlerts = false }
fi.db = { realms = { home = realm } }
fi.market = "home"
function fi:Realm() return realm end
function fi:Item(id) return realm.items[id] end
function fi:ValuePrice() return nil end
function fi:CutRate(m) return ((m or self.market) == "neutral") and 0.15 or 0.05 end
function fi:Debounce(_, _, fn) fn() end
function fi:ItemName(id) return "Item" .. id, false end
fi.Coins = function(c) return tostring(c) end
fi.Ago = function() return "ago" end
fi.GetItemInfo = function() return nil end
fi.GetItemInfoInstant = function(id) return id, nil, nil, nil, nil, 4, 0 end
fi.Pack = { Days = function() return {} end, Walk = function(_, _, _, own) return own end }
fi.Crafting = { SellPrice = function() return nil end }
local toasts = {}
fi.Alerts = { Toast = function(_, id, title, body) toasts[#toasts + 1] = { id = id, title = title, body = body } end }
local NOW = 1800000000
env.time = function() return NOW end
local frames = {}
local makeFrame = env.CreateFrame
env.CreateFrame = function(...) local f = makeFrame(...); frames[#frames + 1] = f; return f end
fi.load("History")
fi.load("Suffix")
fi.load("Disenchant/NoDE")
fi.load("Disenchant")
local before = #frames
fi.load("Deals")
local runner = frames[before + 1]
local H, DL = fi.History, fi.Deals
local DAY = 86400
local today = math.floor(NOW / DAY)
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
-- the whole item: a week of scans every 6 hours, 10 listed, `sold` gone each time
local function item(id, sold)
  for k = 28, 1, -1 do point(id, NOW - k * 6 * 3600, 50000, 10, sold) end
  H.Record(realm, id, NOW, 50000, 10000, 11, 2, { 10000, 1, 50000, 10 })
end
-- one suffix: daily prices { days back, price, ... }, and its listings now
local function suffix(id, sfx, days, book)
  realm.sfx = realm.sfx or {}
  realm.sfx[id] = realm.sfx[id] or {}
  local h, qty = {}, 0
  for i = 1, #days, 2 do h[#h + 1] = today - days[i]; h[#h + 1] = days[i + 1] end
  for i = 2, #book, 2 do qty = qty + book[i] end
  h[#h + 1] = today; h[#h + 1] = book[1]
  realm.sfx[id][sfx] = { n = "Item" .. id .. " #" .. sfx, seen = NOW, mkt = book[1], min = book[1], qty = qty, d = book, h = h }
end

-- 1. neon M4: 20g for ten days, then 5g for the last four; one listed now at 4g
item(7001, 1)
local days = {}
for back = 14, 5, -1 do days[#days + 1] = back; days[#days + 1] = 200000 end
for back = 4, 1, -1 do days[#days + 1] = back; days[#days + 1] = 50000 end
suffix(7001, 1, days, { 40000, 1, 60000, 2 })
-- 2. nothing sold all week, of any suffix: no buyers
item(7002, 0)
suffix(7002, 1, { 5, 20000, 4, 20000, 3, 20000, 2, 20000, 1, 20000 }, { 12000, 1, 21000, 2 })
-- 3. opus #7: the item has a week of prices, this suffix only 3 days
item(7003, 1)
suffix(7003, 1, { 3, 800000, 2, 800000, 1, 800000 }, { 300000, 1, 800000, 1 })
-- 4. two suffixes listed lately: each gets half the item's sales (4 a day, 12 in 3 days)
item(7004, 1)
suffix(7004, 1, { 5, 20000, 4, 20000, 3, 20000, 2, 20000, 1, 20000 }, { 12000, 1, 21000, 2 })
suffix(7004, 2, { 5, 90000, 4, 90000, 3, 90000, 2, 90000, 1, 90000 }, { 90000, 3 })

DL:Find(NOW)
local d = raw(7001)
assert(d and d.suffix == 1 and d.basis == "recent" and d.relist == 50000, "relisted at its last 3 days' 5g, not its 14-day 20g")
assert(d.fair14 == 200000)
assert(raw(7002) == nil, "no buyers of any suffix: no suffix flip")
d = raw(7003)
assert(d and d.suffix == 1, "still a flip")
local thin
for _, r in ipairs(d.risks) do if r.key == "new" then thin = r end end
assert(thin and thin.why:find("only 3 days", 1, true), "thin history is this suffix's 3 days")
assert(d.histDays == 3)
d = raw(7004)
assert(d and d.suffix == 1 and d.shareOf == 2 and d.cap == 6, "half of 12: " .. tostring(d and d.cap))

-- pop-ups: one suffix, then another suffix of the same item, each pops up
for id in pairs(realm.items) do if id ~= 7004 then realm.items[id] = nil end end
realm.sfx[7004][2] = nil
local function afterScan()
  fi:Fire("FI_SCAN_DONE")
  for _ = 1, 10 do if DL.job then runner.OnUpdate(runner) end end
end
afterScan()
assert(#toasts == 1, "the first suffix's deal pops up")
realm.sfx[7004][1] = nil
suffix(7004, 3, { 5, 20000, 4, 20000, 3, 20000, 2, 20000, 1, 20000 }, { 11000, 1, 21000, 2 })
afterScan()
assert(#toasts == 2, "another suffix of the same item is a new deal")
print("ok")
