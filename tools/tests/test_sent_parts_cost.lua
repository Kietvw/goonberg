-- Bought units mailed to another of your characters join its ledger in parts. Lots at
-- different costs were merged into one part at their average cost, so the recipient's
-- per-sale profit and what it still holds were off (the total once all sold was right).
-- Now a part is a run of lots at the same cost each (and the same own-materials share).
local realm = { items = {}, bank = {}, wealth = {} }
local now = 100000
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
time = function() return now end
GetTime = function() return now end
C_Timer = { After = function(_, fn) fn() end }
-- luacheck: pop
assert(loadfile("Ledger.lua"))("GT", fi)
local L = fi.Ledger
local G = 10000

-- 10 @ 1g and 10 @ 3g, mailed to Main; Main sells 5 @ 1g50 (7g12s50 after the cut)
realm.ledger = {}
local d = L:Data()
d.entries = {
  { t = 1, k = "buy", i = "Ore", q = 10, g = 10 * G, f = 0, v = 2 },
  { t = 2, k = "buy", i = "Ore", q = 10, g = 30 * G, f = 0, v = 2 },
}
realm.ledger.Main = { entries = {}, seen = {} }
now = 10
assert(L:RecordSent({ to = "Main", items = { { name = "Ore", q = 20 } } }, now) == 1)
local got = realm.ledger.Main.entries[1]
assert(got.k == "got" and got.q == 20 and got.c == 40 * G)
assert(#got.p == 2, "lots at different costs were merged into one part")
assert(got.p[1].n == 10 and got.p[1].c == 10 * G and got.p[2].n == 10 and got.p[2].c == 30 * G)
-- (saved parts keep only what they always had)
for _, p in ipairs(got.p) do assert(p.u == nil and p.ou == nil) end
realm.ledger.Main.entries[2] = { t = 20, k = "sale", i = "Ore", q = 5, g = 75000, f = 3750, v = 2 }
local s = L:Summary(0, "Main")
assert(s.spent == 5 * G and s.net == 21250 and s.holding == 35 * G, "FIFO per lot: " .. s.spent)

-- lots at the same cost still make one part
realm.ledger = {}
d = L:Data()
d.entries = {
  { t = 1, k = "buy", i = "Ore", q = 10, g = 10 * G, f = 0, v = 2 },
  { t = 2, k = "buy", i = "Ore", q = 10, g = 10 * G, f = 0, v = 2 },
}
realm.ledger.Main = { entries = {}, seen = {} }
L:RecordSent({ to = "Main", items = { { name = "Ore", q = 20 } } }, now)
got = realm.ledger.Main.entries[1]
assert(#got.p == 1 and got.p[1].n == 20 and got.p[1].c == 20 * G)

-- a saved "got" with one averaged part (from before) reads as it always did
realm.ledger.Main = { entries = { { t = 10, k = "got", i = "Ore", q = 20, c = 40 * G, p = { { n = 20, c = 40 * G } }, from = "Banky", g = 0, f = 0, v = 3 },
  { t = 20, k = "sale", i = "Ore", q = 5, g = 75000, f = 3750, v = 2 } }, seen = {} }
s = L:Summary(0, "Main")
assert(s.spent == 10 * G)
print("ok")
