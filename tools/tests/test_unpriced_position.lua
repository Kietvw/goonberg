-- An open position with no market price showed its whole cost as an unrealized loss.
-- Now units without a price are left out of both sides, and counted apart.
local events = {}
local realm = { items = {} }
local fi = { db = { gold = {} }, settings = {}, Print = function() end }
function fi:Market() return realm end
function fi:Realm() return realm end
function fi:Me() return "Tester" end
function fi:CutRate() return 0.05 end
function fi:ItemName() return "?" end
function fi:ItemIDFromLink() return nil end
function fi.GetItemInfo() return nil end
function fi:Price(id) return id == 2770 and 120 or nil end
function fi:ValuePrice(id) return id == 2770 and 120 or nil end
function fi.LastBag() return 0 end
function fi:Debounce() end
function fi:On(event, fn)
  events[event] = events[event] or {}
  table.insert(events[event], fn)
end
function fi:Fire(event, ...)
  for _, fn in ipairs(events[event] or {}) do fn(event, ...) end
end
-- luacheck: push ignore 111 121 122
time = function() return 1000 end
C_Timer = { After = function() end }
-- luacheck: pop
realm.items[2770] = { n = "Copper Ore" }

assert(loadfile("Ledger.lua"))("GT", fi)
assert(loadfile("Portfolio.lua"))("GT", fi)
local L, P = fi.Ledger, fi.Portfolio
local d = L:Data()
-- 10 Black Lotus at 10g each, never scanned; 10 Copper Ore at 1s, priced 1s20
d.entries = {
  { t = 1, k = "buy", i = "Black Lotus", q = 10, g = 1000000, f = 0, v = 2 },
  { t = 2, k = "buy", i = "Copper Ore", q = 10, g = 1000, f = 0, v = 2 },
}
fi:Fire("FI_LEDGER_CHANGED")
local byName = {}
for _, g in ipairs(L:Positions(0)) do byName[g.name] = g end
local lotus, ore = byName["Black Lotus"], byName["Copper Ore"]
assert(lotus.unrealized == 0, ("an unpriced position shows %s"):format(lotus.unrealized))
assert(lotus.unpriced == 10 and lotus.unpricedCost == 1000000 and lotus.openCost == 1000000)
assert(math.abs(ore.unrealized - 140) < 1e-6 and ore.openCostPriced == 1000)

local g = P:Gains({ "Tester" }, {}, "home")
assert(math.abs(g.gain - 140) < 1e-6, ("Unrealized gains read %s, not about +1s40"):format(g.gain))
assert(g.cost == 1000 and g.unpricedCost == 1000000 and g.unpriced == 10)
-- the biggest gain sorts first; the unpriced one has none to show
assert(g.positions[1].name == "Copper Ore")
print("ok")
