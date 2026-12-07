-- L:OpenCounts() gives the same open units as Summary(0).open, without working out
-- the whole summary (it runs as you cast a disenchant and as your bags change). And a
-- scan no longer throws the summary away: it reads only the ledger's rows. Positions,
-- which read today's prices, are still worked out again.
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
time = function() return 100000 end
C_Timer = { After = function() end }
-- luacheck: pop
assert(loadfile("Ledger.lua"))("GT", fi)
local L = fi.Ledger
local d = L:Data()

-- random ledgers: buys, crafts, disenchants, uses, sales, vendor sales, write-offs,
-- deposits, some out of time order
local names = { "Ore", "Bar", "Dust", "Shard", "Cloth" }
math.randomseed(7)
local function pick() return names[math.random(#names)] end
for round = 1, 200 do
  local entries = {}
  for i = 1, math.random(1, 40) do
    local t = i * 10 + (math.random() < 0.1 and -15 or 0)
    local r = math.random(8)
    local q = math.random(1, 12)
    local e
    if r <= 2 then e = { t = t, k = "buy", i = pick(), q = q, g = q * 100 }
    elseif r == 3 then e = { t = t, k = "craft", i = pick(), q = math.random(1, 3), r = { { pick(), q, 50 }, { pick(), 2, 20, true } } }
    elseif r == 4 then
      local outs = {}
      if math.random() < 0.8 then outs = { { "Dust", math.random(0, 4), 30 }, { "Shard", 1, 0 } } end
      e = { t = t, k = "de", i = pick(), q = 1, out = outs }
    elseif r == 5 then e = { t = t, k = "use", i = pick(), q = q }
    elseif r == 6 then e = { t = t, k = math.random() < 0.5 and "sale" or "vendor", i = pick(), q = q, g = q * 150, f = q * 5 }
    elseif r == 7 then e = { t = t, k = "gone", i = pick(), q = q, g = 0, f = 0 }
    else e = { t = t, k = "deposit", i = pick(), q = q, g = 0, f = 10 } end
    entries[#entries + 1] = e
  end
  if round % 3 == 0 then entries[#entries + 1] = { t = 5, k = "buy", q = 1, g = 1 } end -- (no item)
  d.entries = entries
  fi:Fire("FI_LEDGER_CHANGED")
  local counts = L:OpenCounts()
  local want = {}
  for name, n in pairs(L:SummaryNow(0).open) do if n > 0 then want[name] = n end end
  for name, n in pairs(want) do
    assert(counts[name] == n, ("round %d: %s open %s, the summary says %s"):format(round, name, tostring(counts[name]), n))
  end
  for name, n in pairs(counts) do assert(want[name] == n, ("round %d: %s"):format(round, name)) end
  -- a fresh table each time: counting it down changes nothing
  for name in pairs(counts) do counts[name] = 0 end
  for name, n in pairs(L:OpenCounts()) do assert(want[name] == n) end
  -- and when the summary was just worked out, its numbers
  L:Summary(0)
  for name, n in pairs(L:OpenCounts()) do assert(want[name] == n) end
end

-- a scan, a merge, the market on screen: the summary is kept; Positions aren't
d.entries = { { t = 1, k = "buy", i = "Ore", q = 10, g = 1000 } }
fi:Fire("FI_LEDGER_CHANGED")
local made = 0
local now = L.SummaryNow
L.SummaryNow = function(...) made = made + 1; return now(...) end
local s = L:Summary(0)
local p = L:Positions(0)
assert(made == 1)
for _, ev in ipairs({ "FI_SCAN_DONE", "FI_DATA_MERGED", "FI_MARKET_CHANGED", "FI_PARTNER_CHANGED" }) do
  fi:Fire(ev)
  assert(L:Summary(0) == s, ev .. " threw the summary away")
  local p2 = L:Positions(0)
  assert(p2 ~= p, ev .. " kept Positions at the old prices")
  p = p2
end
assert(made == 1, ("the summary was worked out %d times"):format(made))
-- a new trade: both again
d.entries[#d.entries + 1] = { t = 2, k = "sale", i = "Ore", q = 2, g = 400, f = 20 }
fi:Fire("FI_LEDGER_CHANGED")
assert(L:Summary(0) ~= s and made == 2)
assert(L:OpenCounts().Ore == 8)
print("ok")
