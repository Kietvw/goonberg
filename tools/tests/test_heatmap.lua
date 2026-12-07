-- The Overview's heat map: a move's "before" never includes the scan just made (the 15
-- minute map showed stale items as +0.0% and real moves at half), and picking the tiles
-- without valuing every row gives the same tiles, sizes and order as valuing them all.
-- From the repo root: lua5.1 tools/tests/test_heatmap.lua
local noop = function() end
time = os.time
local function stub()
  return setmetatable({}, { __index = function() return function() return stub() end end })
end
CreateFrame = stub
GameTooltip = stub()

local items, prices, values = {}, {}, {}
local valued = 0
local fi = {
  OverviewTab = { TF = {} }, Widgets = { Text = stub }, colors = {},
  History = { Spike = function() return false end },
}
function fi:On() end
function fi:Item(id) return items[id] end
function fi:Price(id) return prices[id] end
function fi:ValuePrice(id)
  valued = valued + 1
  local now = prices[id]
  if not now or now <= 0 then return nil end
  return values[id] or now
end
function fi:Realm() return {} end
assert(loadfile("UI/Heatmap.lua"))("GoonbergTerminal", fi)
local HM = fi.Heatmap

-- --- HM.Move: the 15-minute frame -------------------------------------------------------
local NOW = 1700000000
local G = 10000
-- (a history: time, lowest price, listed, sold; one scan after another)
local function hist(...)
  local h = {}
  for _, p in ipairs({ ... }) do
    h[#h + 1], h[#h + 2], h[#h + 3], h[#h + 4] = p[1], p[2], p[3], 0
  end
  return h
end
-- the scan before this one was 3 hours ago: nothing to measure 15 minutes from
items[1] = { h = hist({ NOW - 3 * 3600, 10 * G, 20 }, { NOW, 10 * G, 20 }) }
assert(HM.Move(1, 900, NOW) == nil, "no scan 15 minutes back, yet a move: " .. tostring(HM.Move(1, 900, NOW)))
-- 10g fifteen minutes ago, 12g now: +20%
items[2] = { h = hist({ NOW - 900, 10 * G, 20 }, { NOW, 12 * G, 20 }) }
local chg = HM.Move(2, 900, NOW)
assert(chg and math.abs(chg - 20) < 1e-9, "10g -> 12g in 15 minutes: " .. tostring(chg))
-- the scan a minute ago is "now" too: the median of both against 10g
items[3] = { h = hist({ NOW - 900, 10 * G, 20 }, { NOW - 60, 12 * G, 20 }, { NOW, 13 * G, 20 }) }
chg = HM.Move(3, 900, NOW)
assert(chg and math.abs(chg - 25) < 1e-9, "a scan a minute ago: " .. tostring(chg))
-- the longer frames never reached that far and are unchanged
items[5] = { h = hist({ NOW - 3600, 10 * G, 20 }, { NOW - 600, 11 * G, 20 }, { NOW, 12 * G, 20 }) }
chg = HM.Move(5, 3600, NOW)
assert(chg and math.abs(chg - 20) < 1e-9, "the hour: " .. tostring(chg))
items[4] = { h = hist({ NOW - 86400, 10 * G, 20 }, { NOW, 15 * G, 20 }) }
chg = HM.Move(4, 86400, NOW)
assert(chg and math.abs(chg - 50) < 1e-9, "24 hours: " .. tostring(chg))

-- --- picking the tiles: the same as valuing every row ---------------------------------
-- (the heat map as it was: every row valued, then the biggest kept)
local function oldLayout(rows, key, w, h, scale, win, now)
  local picked = {}
  for _, s in ipairs(rows) do
    local each = s.sold7 and s.sold7 > 0 and (fi:ValuePrice(s.id) or s.price)
    if each and each > 0 then
      picked[#picked + 1] = { row = s, value = s.sold7 * each, raw = s[key] }
    end
  end
  table.sort(picked, function(a, b) return a.value > b.value end)
  for i = #picked, HM.MAX_TILES + 1, -1 do picked[i] = nil end
  for _, t in ipairs(picked) do
    if t.row.onAH and win then t.chg = HM.Move(t.row.id, win, now or time()) end
  end
  local byCat, groups, total = {}, {}, 0
  for _, t in ipairs(picked) do
    local cat = t.row.cat or "Other"
    local g = byCat[cat]
    if not g then g = { cat = cat, value = 0, items = {} }; byCat[cat] = g; groups[#groups + 1] = g end
    g.value = g.value + t.value
    g.items[#g.items + 1] = t
    total = total + t.value
  end
  if total <= 0 then return { groups = {}, tiles = {} } end
  table.sort(groups, function(a, b) return a.value > b.value end)
  for _, g in ipairs(groups) do g.area = g.value / total * w * h end
  HM.Squarify(groups, 0, 0, w, h)
  local tiles = {}
  for _, g in ipairs(groups) do
    local head = (g.h >= 40 and g.w >= 50) and HM.HEADER or 0
    g.head = head
    local gw, gh = g.w, g.h - head
    if gw > 2 and gh > 2 then
      for _, t in ipairs(g.items) do t.area = t.value / g.value * gw * gh end
      HM.Squarify(g.items, g.x, g.y + head, gw, gh)
      for _, t in ipairs(g.items) do
        if t.w >= 2 and t.h >= 2 then t.color = HM.Color(t.chg, scale); tiles[#tiles + 1] = t end
      end
    end
  end
  return { groups = groups, tiles = tiles, total = total, shown = #picked }
end

local function same(a, b, what)
  assert(#a.tiles == #b.tiles, what .. ": tiles " .. #a.tiles .. " vs " .. #b.tiles)
  assert(#a.groups == #b.groups and a.shown == b.shown and a.total == b.total, what .. ": groups/shown/total")
  for i, t in ipairs(a.tiles) do
    local u = b.tiles[i]
    assert(t.row == u.row and t.value == u.value and t.chg == u.chg and t.raw == u.raw, what .. ": tile " .. i)
    assert(t.x == u.x and t.y == u.y and t.w == u.w and t.h == u.h, what .. ": tile " .. i .. " placed elsewhere")
    for k = 1, 3 do assert(t.color[k] == u.color[k], what .. ": tile " .. i .. " colour") end
  end
  for i, g in ipairs(a.groups) do
    local o = b.groups[i]
    assert(g.cat == o.cat and g.value == o.value and g.x == o.x and g.y == o.y and g.w == o.w and g.h == o.h and g.head == o.head,
      what .. ": group " .. i)
  end
end

local CATS = { "Trade Goods", "Consumable", "Gem", "Recipe", "Armor", "Weapon", "Other" }
local function market(seed, n)
  math.randomseed(seed)
  local rows = {}
  for k in pairs(prices) do prices[k] = nil end
  for k in pairs(values) do values[k] = nil end
  for i = 1, n do
    local id = 1000 + i * 7
    local price = math.random(1, 2000000) + math.random()
    local s = { id = id, price = price, sold7 = math.random(0, 3) == 0 and 0 or math.random(1, 500),
      cat = CATS[math.random(#CATS)], onAH = math.random() < 0.8, c24 = math.random(-50, 50) }
    local r = math.random()
    if r < 0.1 then
      prices[id] = nil                          -- no price now: the row's own price
    else
      prices[id] = price * (0.8 + 0.4 * math.random())
      if r < 0.6 then values[id] = prices[id] * (0.2 + 0.8 * math.random()) end -- usual under now
    end
    items[id] = { h = hist({ NOW - 86400 - 60, price * 0.9, 20 }, { NOW - 7200, price, 20 }, { NOW, price * 1.1, 20 }) }
    rows[i] = s
  end
  return rows
end

for seed = 1, 6 do
  local rows = market(seed, 3000)
  for _, size in ipairs({ { 900, 420 }, { 1300, 700 }, { 120, 80 } }) do
    valued = 0
    local old = oldLayout(rows, "c24", size[1], size[2], 10, 86400, NOW)
    local allValued = valued
    valued = 0
    local new = HM.Layout(rows, "c24", size[1], size[2], 10, 86400, NOW)
    same(new, old, ("seed %d, %dx%d"):format(seed, size[1], size[2]))
    assert(valued < allValued / 2, ("valued %d rows of %d"):format(valued, allValued))
    -- picked once, laid out again at another size: the same as picking again
    local pick = HM.Pick(rows, "c24", 86400, NOW)
    HM.Arrange(pick, 300, 300, 10)
    same(HM.Arrange(pick, size[1], size[2], 10), old, "laid out again")
  end
end
-- fewer rows than tiles, and none at all
local few = market(99, 40)
same(HM.Layout(few, "c24", 800, 400, 10, 3600, NOW), oldLayout(few, "c24", 800, 400, 10, 3600, NOW), "few rows")
local none = HM.Layout({}, "c24", 800, 400, 10, 3600, NOW)
assert(#none.tiles == 0 and #none.groups == 0)

print("ok")
