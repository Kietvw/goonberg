-- Crafting overview (opus-math-arb #8): prices at a time are looked up once per item
-- in one build, with the same margins and movers as before; a ledger change redoes only
-- what crafted items earned. (Equivalence: every number against the unshared lookups.)
local now = 1700000000
local realm = { items = {}, recipes = {}, lastScan = now - 600 }
local entries = {}
local fi = {
  db = { vendor = {} },
  settings = {},
  TSM = { Price = function() return nil end },
  WorkUntil = function() return math.huge end,
  Print = function() end,
  Ledger = { Data = function() return { entries = entries } end },
}
local handlers = {}
function fi:Realm() return realm end
function fi:Market() return realm end
function fi:Item(id) return realm.items[id] end
function fi:ItemName(id) return "Item " .. id end
function fi:Me() return "Me" end
function fi:CutRate() return 0.05 end
function fi:On(e, fn) handlers[e] = handlers[e] or {}; table.insert(handlers[e], fn) end
function fi:Fire(e, ...) for _, fn in ipairs(handlers[e] or {}) do fn(e, ...) end end
time = function() return now end
debugprofilestop = function() return 0 end
CreateFrame = function() return { Hide = function() end, Show = function() end, SetScript = function() end } end
assert(loadfile("History.lua"))("GT", fi)
assert(loadfile("Crafting.lua"))("GT", fi)
local K, H = fi.Crafting, fi.History

-- 40 reagents and 30 crafted items with 20 days of 6-hourly prices (some gaps)
local seed = 7
local function rnd(n) seed = (seed * 1103515245 + 12345) % 2147483648; return seed % n end
local function item(id)
  local h, p = {}, 1000 + rnd(50000)
  for k = 80, 0, -1 do
    if rnd(10) > 1 then
      p = math.max(100, p + rnd(2001) - 1000)
      h[#h + 1], h[#h + 2], h[#h + 3], h[#h + 4] = now - k * 6 * 3600 - rnd(3600), p, rnd(50), 0
    end
  end
  realm.items[id] = { mkt = p, qty = 10, seen = now - 600, h = h }
end
for id = 1001, 1040 do item(id) end
for id = 2001, 2030 do item(id) end
fi.db.vendor[1003] = 700 -- (a vendor reagent: the lower of the two counts)
local list = {}
for k = 1, 30 do
  local r = {}
  for _ = 1, 1 + rnd(4) do r[#r + 1] = 1001 + rnd(40); r[#r + 1] = 1 + rnd(5) end
  list[3000 + k] = { o = 2000 + k, n = 1 + rnd(2), r = r }
end
list[3031] = { o = 9999, n = 1, r = { 1001, 1 } } -- (never priced: no history)
realm.recipes.Me = { Alchemy = list }

-- count the price look-ups
local calls, priceAt = 0, H.PriceAt
H.PriceAt = function(...) calls = calls + 1; return priceAt(...) end
local o = K:BuildOverview()
local shared = calls

-- the same numbers with every price looked up on its own
local rows = K:Rows("All")
local moves = 0
for _, m in ipairs(o.movers) do
  local then7 = K:ProfitAt(m.row.rec, now - 7 * 86400)
  local nowP = K:ProfitAt(m.row.rec, now)
  assert(then7 == m.before and nowP - then7 == m.delta, "mover " .. m.row.recipeID)
  moves = moves + 1
end
local want = 0
for _, r in ipairs(rows) do
  if r.complete and K:ProfitAt(r.rec, now - 7 * 86400) and K:ProfitAt(r.rec, now) then want = want + 1 end
end
assert(moves == want and moves > 10, "movers: " .. moves .. " of " .. want)
for i, d in ipairs(o.days) do
  local ms = {}
  for _, r in ipairs(rows) do
    local _, m = K:ProfitAt(r.rec, d.t)
    if m then ms[#ms + 1] = m end
  end
  table.sort(ms)
  assert(d.n == #ms, "day " .. i)
  local mid = math.floor((#ms + 1) / 2)
  local med = #ms == 0 and nil or #ms % 2 == 1 and ms[mid] or (ms[mid] + ms[mid + 1]) / 2
  assert(d.margin == med, "day " .. i .. " median")
end
assert(o.days[1].n > 10)
-- 71 items at 16 times (now and day 0 are one): at most 71 * 15 look-ups
assert(shared <= 71 * 15, "look-ups in one build: " .. shared)

-- --- a ledger change: only what crafted items earned is redone ------------------------
entries[1] = { k = "sale", t = now - 3600, i = "Item 2001", g = 50000, f = 2500 }
entries[2] = { k = "sale", t = now - 8 * 86400, i = "Item 2002", g = 50000, f = 2500 }
entries[3] = { k = "sale", t = now - 3600, i = "Item 1001", g = 9000, f = 450 }
K.ovCache = nil
local built = 0
local build = K.BuildOverview
K.BuildOverview = function(self) built = built + 1; return build(self) end
local first = K:Overview()
assert(built == 1 and first.sold7 == 47500, tostring(first.sold7))
entries[4] = { k = "sale", t = now - 60, i = "Item 2003", g = 20000, f = 1000 }
fi:Fire("FI_LEDGER_CHANGED")
local second = K:Overview()
assert(built == 1, "the whole overview rebuilt for a sale")
assert(second.sold7 == 66500, tostring(second.sold7))
-- (the same as a full rebuild)
K.ovCache = nil
assert(K:Overview().sold7 == 66500)
-- a scan still rebuilds it all
fi:Fire("FI_SCAN_DONE")
K:Overview()
assert(built == 3)

print("ok")
