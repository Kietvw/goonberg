-- The guild leaderboard: totals from a guildmate are checked like every other number
-- they send (whole numbers, inside what the game allows), and one sale that was part
-- bought, part farmed counts as one sale, not two.
local now = 1800000000
local realm = { items = {}, index = {} }
local fi = { db = {}, settings = {} }
local listeners = {}
function fi:Market() return realm end
function fi:Realm() return realm end
function fi:On(event, fn) listeners[event] = listeners[event] or {}; table.insert(listeners[event], fn) end
function fi:Fire(event, ...) for _, fn in ipairs(listeners[event] or {}) do fn(event, ...) end end
function fi:WorkUntil() return 0 end
function fi:CutRate() return 0.05 end
function fi:Me() return "Me" end
fi.Number = tostring
function fi:Print() end
function fi.GetItemInfoInstant() return nil end
function fi.LastBag() return 0 end
function fi:Debounce() end
function fi:Price() return nil end
function fi:ValuePrice() return nil end
function fi.GetItemInfo() return nil end
function fi:ItemIDFromLink() return nil end
-- luacheck: push ignore 111 121 122
time, GetTime, debugprofilestop = function() return now end, function() return now end, function() return 1 end
IsInGuild = function() return true end
date = os.date
C_Timer = { After = function() end, NewTicker = function() end }
CreateFrame = function() return { Hide = function() end, Show = function() end, SetScript = function() end } end
-- luacheck: pop
for _, file in ipairs({ "History.lua", "Suffix.lua", "Resets.lua", "Scanner.lua", "Sync.lua", "Ledger.lua" }) do
  assert(loadfile(file))("GT", fi)
end
local Y, L = fi.Sync, fi.Ledger
local b36 = Y.b36
local function s36(n) return n < 0 and ("-" .. b36(-n)) or b36(n) end
local function msg(total, flip, farm, sales)
  local one = table.concat({ s36(total), s36(flip), s36(farm), s36(sales) }, ",")
  return "1:" .. one .. "|" .. one .. "|" .. one
end

-- a fair message is kept
Y:OnTotals("Bob", msg(50000, 30000, 20000, 4))
assert(Y:Board().Bob and Y:Board().Bob.week.total == 50000 and Y:Board().Bob.week.flip == 30000)
assert(Y:Board().Bob.week.farm == 20000 and Y:Board().Bob.week.sales == 4)
-- losses are fine
Y:OnTotals("Bob", msg(-50000, -60000, 10000, 2))
assert(Y:Board().Bob.week.total == -50000)
-- over 100 million gold: ignored, what was there stays
Y:OnTotals("Bob", msg(2000000000000, 1, 1, 1))
assert(Y:Board().Bob.week.total == -50000, "an absurd total was put on the board")
Y:OnTotals("Eve", msg(1, 1, -2000000000000, 1))
assert(Y:Board().Eve == nil, "an absurd farming number was put on the board")
-- a sale count past what the game allows
Y:OnTotals("Eve", msg(1, 1, 1, 2000000000))
assert(Y:Board().Eve == nil)
-- (a sales count below zero)
Y:OnTotals("Eve", msg(1, 1, 1, -3))
assert(Y:Board().Eve == nil)

-- one sale of 10 silk, 5 of them bought: one sale
L:Data().entries = { { t = now - 60, k = "buy", i = "Silk", q = 5, g = 50000, f = 0, v = 2 },
  { t = now - 30, k = "sale", i = "Silk", q = 10, g = 150000, f = 7500, v = 2 } }
fi:Fire("FI_LEDGER_CHANGED")
local s = L:Summary(0)
assert(s.sales == 1 and s.farmedSales == 1)
assert(Y.SaleCount(s) == 1, "one part-bought, part-farmed sale counted twice")
local mine = Y:MyTotals()
assert(mine.week.sales == 1)
-- one bought sale and one farmed sale: two
L:Data().entries[3] = { t = now - 20, k = "sale", i = "Linen", q = 1, g = 1000, f = 50, v = 2 }
fi:Fire("FI_LEDGER_CHANGED")
assert(Y.SaleCount(L:Summary(0)) == 2)
print("ok")
