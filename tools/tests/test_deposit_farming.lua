-- Lost listing deposits, and what Positions count as sales.
-- 1. A deposit lost listing something farmed (nothing bought of it held) came off
--    Flipping, where no position had it: Summary and Positions disagreed. It's Farming's.
-- 2. A deposit in the same second as the sale that closed its position came after the
--    sale (the position was closed): Positions said 14000 where the Summary said 4000.
-- 3. Positions show a lost deposit as a step, and the position's P&L with it.
-- 4. Write-offs aren't counted as sales.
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
local events = {}
function fi:On(e, fn) events[e] = events[e] or {}; table.insert(events[e], fn) end
function fi:Fire(e, ...) for _, fn in ipairs(events[e] or {}) do fn(e, ...) end end
-- luacheck: push ignore 111 121 122
time = function() return 100000 end
GetTime = function() return 100000 end
C_Timer = { After = function(_, fn) fn() end }
-- luacheck: pop
assert(loadfile("Ledger.lua"))("GT", fi)
local L = fi.Ledger
local G = 10000
local d = L:Data()
local function realized(since)
  local n = 0
  for _, g in ipairs(L:Positions(since)) do n = n + g.realizedIn end
  return n
end

-- 1. farmed copper listed, its 1g deposit lost
d.entries = { { t = 1, k = "deposit", i = "Copper", q = 20, g = 0, f = G, v = 2 } }
fi:Fire("FI_LEDGER_CHANGED")
local s = L:Summary(0)
assert(s.net == 0 and s.farmed == -G and s.total == -G, "a farmed item's lost deposit went to Flipping: " .. s.net)
assert(realized(0) == s.net, "Summary and Positions disagree")
-- then it sells: Farming is the sale less the deposit
d.entries[2] = { t = 2, k = "sale", i = "Copper", q = 20, g = 5 * G, f = 2500, v = 2 }
fi:Fire("FI_LEDGER_CHANGED")
s = L:Summary(0)
assert(s.net == 0 and s.farmed == 5 * G - 2500 - G)

-- a bought one still goes to Flipping and its position
d.entries = { { t = 0, k = "buy", i = "Ore", q = 10, g = 10 * G, f = 0, v = 2 }, { t = 1, k = "deposit", i = "Ore", q = 10, g = 0, f = G, v = 2 },
  { t = 2, k = "sale", i = "Ore", q = 10, g = 12 * G, f = 6000, v = 2 } }
fi:Fire("FI_LEDGER_CHANGED")
s = L:Summary(0)
local pos = L:Positions(0)
assert(s.net == 4000 and s.farmed == 0)
assert(#pos == 1 and pos[1].realized == 4000 and pos[1].deposits == G)
-- 3. its steps: bought, deposit lost, sold
local kinds = {}
for _, st in ipairs(pos[1].steps) do kinds[#kinds + 1] = st.kind end
assert(table.concat(kinds, ",") == "buy,deposit,sale", table.concat(kinds, ","))
assert(pos[1].steps[2].cost == G)

-- 2. the same, deposit and sale in the same second (the deposit written after the sale)
d.entries = { { t = 0, k = "buy", i = "Ore", q = 10, g = 10 * G, f = 0, v = 2 }, { t = 5, k = "sale", i = "Ore", q = 10, g = 12 * G, f = 6000, v = 2 },
  { t = 5, k = "deposit", i = "Ore", q = 10, g = 0, f = G, v = 2 } }
fi:Fire("FI_LEDGER_CHANGED")
s = L:Summary(0)
pos = L:Positions(0)
assert(s.net == 4000 and pos[1].realized == 4000 and pos[1].deposits == G, "same-second deposit: " .. pos[1].realized)
assert(realized(0) == s.net)

-- a deposit lost on a position with nothing sold yet (all still held) shows its P&L
d.entries = { { t = 0, k = "buy", i = "Ore", q = 10, g = 10 * G, f = 0, v = 2 }, { t = 1, k = "deposit", i = "Ore", q = 10, g = 0, f = G, v = 2 } }
fi:Fire("FI_LEDGER_CHANGED")
pos = L:Positions(0)
assert(pos[1].realized == -G and pos[1].deposits == G and pos[1].soldCost == 0 and pos[1].proceeds == 0)

-- 4. two write-offs and no sales: no sales
d.entries = { { t = 0, k = "buy", i = "A", q = 1, g = 10 * G, f = 0, v = 2 }, { t = 1, k = "gone", i = "A", q = 1, g = 0, f = 0, v = 3 },
  { t = 0, k = "buy", i = "B", q = 1, g = 10 * G, f = 0, v = 2 }, { t = 2, k = "gone", i = "B", q = 1, g = 0, f = 0, v = 3 } }
fi:Fire("FI_LEDGER_CHANGED")
local n = 0
for _, g in ipairs(L:Positions(0)) do n = n + g.salesIn end
assert(n == 0, "write-offs counted as sales: " .. n)
assert(realized(0) == -20 * G)
print("ok")
