-- Positions' realized P&L left out lost listing deposits, so it read higher than the
-- Summary's Flipping number it says it matches.
local events = {}
local realm = { items = {} }
local fi = { db = {}, settings = {}, Print = function() end }
function fi:Market() return realm end
function fi:Realm() return realm end
function fi:Me() return "Tester" end
function fi:CutRate() return 0.05 end
function fi:ItemIDFromLink() return nil end
function fi.GetItemInfo() return nil end
function fi:Price() return nil end
function fi:ValuePrice() return nil end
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
assert(loadfile("Ledger.lua"))("GT", fi)
local L = fi.Ledger
local d = L:Data()

-- The audit's walk-through, with a 60c deposit lost cancelling 4 of them
d.entries = {
  { t = 1, k = "buy", i = "Ore", q = 10, g = 1000, f = 0, v = 2 },
  { t = 2, k = "buy", i = "Ore", q = 10, g = 2000, f = 0, v = 2 },
  { t = 3, k = "sale", i = "Ore", q = 5, g = 1500, f = 75, v = 2 },
  { t = 4, k = "use", i = "Ore", q = 5 },
  { t = 5, k = "deposit", i = "Ore", q = 4, g = 0, f = 60, v = 2 },
  { t = 6, k = "sale", i = "Ore", q = 10, g = 3000, f = 150, v = 2 },
}
fi:Fire("FI_LEDGER_CHANGED")
local function sumRealized(since)
  local n = 0
  for _, g in ipairs(L:Positions(since)) do n = n + g.realizedIn end
  return n
end
assert(L:Summary(0).net == 1715)
assert(sumRealized(0) == 1715, ("Positions' realized is %s, the Summary's Flipping 1715"):format(sumRealized(0)))
-- (two positions: the 1s lot, sold and used; the 2s lot, listed, cancelled and sold)
local ps = L:Positions(0)
assert(#ps == 2 and ps[1].deposits == 0 and ps[2].deposits == 60)
assert(ps[1].realized == 925 and ps[2].realized == 790)
-- a period starting after the deposit leaves it out on both
assert(L:Summary(5.5).net == sumRealized(5.5))
-- a deposit on something with nothing bought held (farmed) has no position
d.entries[#d.entries + 1] = { t = 7, k = "deposit", i = "Linen Cloth", q = 1, g = 0, f = 10, v = 2 }
fi:Fire("FI_LEDGER_CHANGED")
assert(#L:Positions(0) == 2)
print("ok")
