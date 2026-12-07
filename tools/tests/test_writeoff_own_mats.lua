-- A craft made from your own materials, then written off (gone): its whole cost at
-- market was counted as gold lost, though you never spent gold on your own materials.
-- Now their market value goes back to Farming, as when such a craft sells: the total is
-- the gold really lost. Flipping and Positions keep the whole cost.
local realm = { items = {}, bank = {}, wealth = {} }
local fi = { db = {}, settings = {}, Print = function() end, Coins = tostring, Number = tostring }
function fi:Market() return realm end
function fi:Realm() return realm end
function fi:Me() return "Banky" end
function fi:ItemName() return "X" end
function fi.LastBag() return 0 end
function fi:Debounce() end
function fi:CutRate() return 0.05 end
function fi:Price() return nil end
function fi:ValuePrice() return nil end
function fi.GetItemInfo() return nil end
function fi:ItemIDFromLink() return nil end
function fi:On() end
function fi:Fire() end
-- luacheck: push ignore 111 121 122
time = function() return 100000 end
GetTime = function() return 100000 end
C_Timer = { After = function(_, fn) fn() end }
-- luacheck: pop
assert(loadfile("Ledger.lua"))("GT", fi)
local L = fi.Ledger
local G = 10000
local d = L:Data()

-- a flask from 10 of your own herbs (4g each at market), then gone: no gold was lost
d.entries = {
  { t = 1, k = "craft", i = "Flask", q = 1, r = { { "Herb", 10, 4 * G } }, v = 2 },
  { t = 2, k = "gone", i = "Flask", q = 1, g = 0, f = 0, v = 3 },
}
local s = L:Summary(0)
assert(s.net == -40 * G and s.written == 40 * G, "Flipping keeps the whole cost")
assert(s.farmed == 40 * G and s.total == 0, "a write-off of a craft from your own mats lost gold you never spent: " .. s.total)

-- 5 herbs bought for 20g and 5 of your own: 20g really lost
d.entries = {
  { t = 0, k = "buy", i = "Herb", q = 5, g = 20 * G, f = 0, v = 2 },
  { t = 1, k = "craft", i = "Flask", q = 1, r = { { "Herb", 10, 4 * G } }, v = 2 },
  { t = 2, k = "gone", i = "Flask", q = 1, g = 0, f = 0, v = 3 },
}
s = L:Summary(0)
assert(s.net == -40 * G and s.total == -20 * G, "mixed: " .. s.total)
local pos = L:Positions(0)
assert(#pos == 1 and pos[1].realized == -40 * G, "Positions keep the whole cost")

-- own materials free: the craft cost only what was bought
fi.settings.ownMats = "free"
s = L:Summary(0)
assert(s.net == -20 * G and s.farmed == 0 and s.total == -20 * G)
fi.settings.ownMats = nil

-- a write-off before the period doesn't credit this period
s = L:Summary(5)
assert(s.farmed == 0 and s.total == 0)
print("ok")
