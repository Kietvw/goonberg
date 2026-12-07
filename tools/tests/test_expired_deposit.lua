-- An auction that runs out loses its deposit, like one you cancel: the P&L counts it.
local events = {}
local realm = { bank = { Tester = { items = {} } } }
local now = 1000
local fi = { db = {}, settings = {} }
function fi:Market() return realm end
function fi:Realm() return realm end
function fi:Me() return "Tester" end
function fi:ItemName() return "Copper Ore" end
function fi:ItemLink() return nil end
function fi.LastBag() return 0 end
function fi:Debounce() end
function fi:CutRate() return 0.05 end
function fi:On(event, fn)
  events[event] = events[event] or {}
  table.insert(events[event], fn)
end
function fi:Fire(event, ...)
  for _, fn in ipairs(events[event] or {}) do fn(event, ...) end
end
-- luacheck: push ignore 111 121 122
time = function() return now end
GetTime = function() return now end
C_Container = { GetContainerNumSlots = function() return 1 end, GetContainerItemInfo = function() end }
-- luacheck: pop

assert(loadfile("Ledger.lua"))("GT", fi)
assert(loadfile("Auctions.lua"))("GT", fi)
local L, A = fi.Ledger, fi.Auctions
local d, a = L:Data(), A:Data()

-- a listing with a 6s deposit runs out
d.entries = { { t = 100, k = "buy", i = "Copper Ore", q = 4, g = 4000, f = 0, v = 2 } }
a.lists.home = { { aid = 1, n = "Copper Ore", id = 2770, m = "home", q = 4, buy = 8000, dep = 600, expHi = now } }
A:OnExpired("Copper Ore")
assert(#a.lists.home == 0 and #a.incoming == 1 and a.incoming[1].expired)
local s = L:Summary(0)
assert(s.fees == 600, "the deposit lost to an expired auction wasn't counted")
assert(s.total == -600 and s.holding == 4000)

-- an expiry notice for an auction we have no copy of: nothing to record
local n = #d.entries
A:OnExpired("Linen Cloth")
assert(#d.entries == n)

-- The audit's walk-through. Lots 10 @ 1s and 10 @ 2s. Sell 5 @ 3s (+925 after the cut).
-- Use 3 and keep 2 (not a loss). 4 go up with a 60c deposit and run out; then the
-- other 10 sell @ 3s (+850). Flipping is 1775 less the 60c deposit: 1715.
d.entries = {
  { t = 1, k = "buy", i = "Ore", q = 10, g = 1000, f = 0, v = 2 },
  { t = 2, k = "buy", i = "Ore", q = 10, g = 2000, f = 0, v = 2 },
  { t = 3, k = "sale", i = "Ore", q = 5, g = 1500, f = 75, v = 2 },
  { t = 4, k = "use", i = "Ore", q = 5 },
}
now = 5
a.lists.home = { { aid = 2, n = "Ore", id = 1, m = "home", q = 4, buy = 1200, dep = 60, expHi = now } }
fi:Fire("FI_LEDGER_CHANGED")
A:OnExpired("Ore")
d.entries[#d.entries + 1] = { t = 6, k = "sale", i = "Ore", q = 10, g = 3000, f = 150, v = 2 }
fi:Fire("FI_LEDGER_CHANGED")
s = L:Summary(0)
assert(s.used == 500)
assert(s.net == 1715, ("flipping should be 1715, got %s"):format(s.net))
print("ok")
