-- Net Worth's gains breakdown: a craft from your own materials taken as free (it cost
-- nothing) isn't a position, but its units were still taken as covered by the P&L, so
-- they were counted nowhere: not in the positions, not as farmed. Now they're farmed.
local events = {}
local realm = { items = {}, ledger = {} }
local fi = { db = { gold = {} }, settings = { ownMats = "free" }, Print = function() end }
function fi:Market() return realm end
function fi:Realm() return realm end
function fi:Me() return "Tester" end
function fi:CutRate() return 0.05 end
function fi:ItemName(id) return ({ [1] = "Flask", [2] = "Copper Ore" })[id] end
function fi:ItemIDFromLink() return nil end
function fi.GetItemInfo() return nil end
function fi:Price(id) return ({ [1] = 10000, [2] = 120 })[id] end
function fi:ValuePrice(id) return ({ [1] = 10000, [2] = 120 })[id] end
function fi.LastBag() return 0 end
function fi:Debounce() end
function fi:On(event, fn) events[event] = events[event] or {}; table.insert(events[event], fn) end
function fi:Fire(event, ...) for _, fn in ipairs(events[event] or {}) do fn(event, ...) end end
-- luacheck: push ignore 111 121 122
time = function() return 1000 end
C_Timer = { After = function() end }
-- luacheck: pop
realm.items[1] = { n = "Flask" }
realm.items[2] = { n = "Copper Ore" }
assert(loadfile("Ledger.lua"))("GT", fi)
assert(loadfile("Portfolio.lua"))("GT", fi)
local L, P = fi.Ledger, fi.Portfolio
local d = L:Data()
-- a flask from your own herbs (free), and 10 ore bought for 1s
d.entries = {
  { t = 1, k = "craft", i = "Flask", q = 1, r = { { "Herb", 10, 400 } }, v = 2 },
  { t = 2, k = "buy", i = "Copper Ore", q = 10, g = 1000, f = 0, v = 2 },
}
fi:Fire("FI_LEDGER_CHANGED")
local held = { [1] = { bags = 1, bank = 0, ah = 0, mail = 0 }, [2] = { bags = 10, bank = 0, ah = 0, mail = 0 } }
local g = P:Gains({ "Tester" }, held, "home")
assert(#g.positions == 1 and g.positions[1].name == "Copper Ore")
assert(g.farmedUnits == 1 and math.abs(g.farmed - 9500) < 1e-6, "the free craft was counted nowhere: " .. g.farmed)
-- the ore stays covered by its position
assert(math.abs(g.gain - 140) < 1e-6)
print("ok")
