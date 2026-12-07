-- Gear with a random suffix ("Bloodwoven Wraps of the Owl") had no price in Positions:
-- the P&L finds prices by name, and only knew the plain item names. Now it also knows
-- each suffix full scans keep, priced by that suffix's own usual price (never above
-- what it's listed at now).
local DAY = 86400
local now = 200 * DAY
local realm = { items = { [1234] = { n = "Bloodwoven Wraps", mkt = 90000 } }, bank = {}, wealth = {} }
local fi = { db = {}, settings = {}, Print = function() end, Coins = tostring, Number = tostring }
function fi:Market() return realm end
function fi:Realm() return realm end
function fi:Me() return "Banky" end
function fi:ItemName() return "X" end
function fi.LastBag() return 0 end
function fi:Debounce() end
function fi:CutRate() return 0.05 end
function fi:Price(id) return realm.items[id] and realm.items[id].mkt end
function fi:ValuePrice(id) return realm.items[id] and realm.items[id].mkt end
function fi.GetItemInfo() return nil end
function fi:ItemIDFromLink() return nil end
local events = {}
function fi:On(e, fn) events[e] = events[e] or {}; table.insert(events[e], fn) end
function fi:Fire(e, ...) for _, fn in ipairs(events[e] or {}) do fn(e, ...) end end
-- luacheck: push ignore 111 121 122
time = function() return now end
GetTime = function() return now end
C_Timer = { After = function(_, fn) fn() end }
-- luacheck: pop
assert(loadfile("Ledger.lua"))("GT", fi)
assert(loadfile("Suffix.lua"))("GT", fi)
local L = fi.Ledger
local today = math.floor(now / DAY)
realm.sfx = { [1234] = {
  [5] = { n = "Bloodwoven Wraps of the Owl", mkt = 7000, seen = now, h = { today - 3, 6000, today - 2, 6000, today - 1, 6000 } },
  [9] = { n = "Bloodwoven Wraps of the Monkey", mkt = 50000, seen = now, h = { today - 3, 60000, today - 2, 60000, today - 1, 60000 } },
} }

local p, id = L:PriceByName("Bloodwoven Wraps of the Owl")
assert(p == 6000 and id == 1234, "a suffix wasn't priced by its own suffix: " .. tostring(p))
-- (never above what it's listed at now)
p = L:PriceByName("Bloodwoven Wraps of the Monkey")
assert(p == 50000)
-- the saved kind (for what's written in the ledger): its market price
assert(L:PriceByName("Bloodwoven Wraps of the Owl", true) == 7000)
-- the plain item keeps its own price
assert(L:PriceByName("Bloodwoven Wraps") == 90000)
-- too few days listed: no price, as before
realm.sfx[1234][5].h = { today - 1, 6000 }
L.sfxIndex = nil
assert(L:PriceByName("Bloodwoven Wraps of the Owl") == nil)
realm.sfx[1234][5].h = { today - 3, 6000, today - 2, 6000, today - 1, 6000 }

-- a position holding one is priced now
local d = L:Data()
d.entries = { { t = 1, k = "buy", i = "Bloodwoven Wraps of the Owl", q = 1, g = 4000, f = 0, v = 2 } }
fi:Fire("FI_LEDGER_CHANGED")
local pos = L:Positions(0)
assert(#pos == 1 and pos[1].unpriced == 0 and pos[1].openValue == 6000 * 0.95, "the position stayed unpriced")
print("ok")
