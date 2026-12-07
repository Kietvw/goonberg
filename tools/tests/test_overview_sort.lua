-- The Overview's order: exactly by the column's value, then item number, rows with no
-- value last, and never a row lost or shown twice (the old key, value * 1e6 + item
-- number, put 10.0% above 10.1% and could drop a row when three keys met). And a search
-- looks names up a few ms a frame, keeps the list as it was until they're in, then shows
-- the same rows as looking them all up at once; a new letter typed starts over.
-- From the repo root: lua5.1 tools/tests/test_overview_sort.lua
local queue = {}
C_Timer = { After = function(_, fn) queue[#queue + 1] = fn end }
local function nextFrame()
  local q = queue
  queue = {}
  for _, fn in ipairs(q) do fn() end
  return #q > 0
end
GameTooltip_Hide = function() end
time = os.time
local clock = 0
debugprofilestop = function() clock = clock + 1; return clock end

local function stub(kind)
  local f = { kind = kind }
  function f:SetText(t) self.text = t end
  function f:IsVisible() return true end
  function f:HookScript(ev, fn) self[ev] = fn end
  function f:GetText() return self.typed or "" end
  return setmetatable(f, { __index = function(_, k)
    if type(k) ~= "string" then return nil end
    if k:find("^Create") then return function() return stub(k) end end
    if k:find("^Get") then return function() return 0 end end
    return function() end
  end })
end
CreateFrame = function() return stub("Frame") end
GameTooltip = stub("GameTooltip")

local NAMES = { "Copper Ore", "Tin Ore", "Linen Cloth", "Silk Cloth", "Peacebloom", "Iron Ore", "Wool Cloth" }
local looked = 0
local data = { rows = {}, gold = { sold24 = 0 }, listed = 0 }
local boxes = {}
local W = setmetatable({ SIZE = { cell = 12 }, FONT = "font", Size = function(n) return n end }, {
  __index = function(_, k) return function() return stub(k) end end,
})
function W.EditBox(_, _, hint) local e = stub("EditBox"); e.hint = hint; boxes[#boxes + 1] = e; return e end
local fi = {
  settings = {}, Widgets = W, colors = setmetatable({}, { __index = function() return { 1, 1, 1 } end }),
  categories = { "All", "Trade Goods" }, Tr = function(s) return s end,
  Percent = function(v) return v and (v .. "%") or "-" end, Number = tostring, Coins = tostring,
  ChangeColor = function() return { 1, 1, 1 } end, ParseMoney = tonumber,
  Heatmap = { Build = function() end, Show = function() end },
  History = { INDEX_SIZE = 50, OverviewAsync = function() return data end, IndexLevel = function() end, IndexChange = function() end },
}
function fi:On() end
function fi:Debounce(_, _, fn) fn() end
function fi:Realm() return {} end
function fi:WorkUntil(ms) return debugprofilestop() + ms * 10 end
function fi:ItemName(id)
  looked = looked + 1
  return NAMES[id % #NAMES + 1] .. " " .. id, false
end
assert(loadfile("UI/Overview.lua"))("GoonbergTerminal", fi)
local O = fi.OverviewTab

-- --- the sort ---------------------------------------------------------------------------
local function sorted(list, dir)
  local rows = {}
  for i, r in ipairs(list) do rows[i] = { id = r[1], v = r[2] } end
  O.SortRows(rows, function(s) return s.v end, dir)
  local out = {}
  for i, r in ipairs(rows) do out[i] = r.id end
  return table.concat(out, ",")
end
-- 10.1% over 10.0%, however far apart the item numbers are
assert(sorted({ { 100, 10.0 }, { 200000, 10.1 } }, -1) == "200000,100", sorted({ { 100, 10.0 }, { 200000, 10.1 } }, -1))
assert(sorted({ { 100, 10.0 }, { 200000, 10.1 } }, 1) == "100,200000")
-- three values a thousandth apart (one key each, before): none lost, none twice
assert(sorted({ { 1000, 10.000 }, { 2000, 10.001 }, { 3000, 10.002 } }, -1) == "3000,2000,1000",
  sorted({ { 1000, 10.000 }, { 2000, 10.001 }, { 3000, 10.002 } }, -1))
-- equal values in item order either way; no value last, in item order; 0 and -0 alike
assert(sorted({ { 9, 5 }, { 3, nil }, { 7, 5 }, { 1, nil }, { 5, 8 }, { 2, 0 }, { 4, -0.0 } }, -1) == "5,7,9,2,4,1,3")
assert(sorted({ { 9, 5 }, { 3, nil }, { 7, 5 }, { 1, nil }, { 5, 8 }, { 2, 0 }, { 4, -0.0 } }, 1) == "2,4,7,9,5,1,3")
assert(sorted({ { 9, 0 / 0 }, { 3, 1 } }, -1) == "3,9", "not a number sorts last")
-- big prices (a million gold) keep their order too
assert(sorted({ { 5, 1e10 + 1 }, { 4, 1e10 }, { 900000, 1e10 } }, -1) == "5,4,900000")
-- the same item twice with the same value: both kept
assert(sorted({ { 6, 2 }, { 6, 2 }, { 1, 2 } }, -1) == "1,6,6")
assert(sorted({}, -1) == "")

-- against a plain comparison, many rows, whole and fractional values, some missing
math.randomseed(7)
for _, dir in ipairs({ -1, 1 }) do
  local rows, ref = {}, {}
  for i = 1, 6000 do
    local r = math.random()
    local v = r < 0.1 and nil or (r < 0.5 and math.random(0, 40) or (math.random(-5000, 5000) / 100 + math.random() / 1e7))
    rows[i] = { id = math.random(1, 250000), v = v }
    ref[i] = rows[i]
  end
  table.sort(ref, function(a, b)
    if a.v ~= b.v then
      if a.v == nil then return false elseif b.v == nil then return true end
      if dir < 0 then return a.v > b.v else return a.v < b.v end
    end
    return a.id < b.id
  end)
  local seen = {}
  O.SortRows(rows, function(s) return s.v end, dir)
  assert(#rows == 6000)
  for i = 1, #rows do
    assert(not seen[rows[i]], "a row twice"); seen[rows[i]] = true
    assert(rows[i].v == ref[i].v and rows[i].id == ref[i].id, "out of order at " .. i)
  end
end

-- --- the search ------------------------------------------------------------------------
for i = 1, 2000 do
  data.rows[i] = { id = 1000 + i, price = 100 + i, c24 = i % 13, c7 = 1, qty = 10, soldPerDay = 3,
    sold24 = i % 17, sold7 = 21, onAH = true, cat = "Trade Goods", thin = false }
end
O:Build(stub("parent"))
O:Refresh()
assert(#O.rows == 2000 and looked <= 2, "no names looked up until a search (the top mover cards aside)")
looked = 0
local search
for _, e in ipairs(boxes) do if e.hint == "Search" then search = e end end
local function type_(text) search.typed = text; search.OnTextChanged(search) end

type_("ore")
assert(#O.rows == 2000, "the list changed before every name was in")
assert(looked > 0 and looked < 2000, "names looked up in the first frame: " .. looked)
local frames = 1
while nextFrame() do frames = frames + 1 end
assert(frames > 2, "all in one frame")
-- (each name once; the top gainer and loser cards look theirs up on every pass)
assert(looked >= 2000 and looked <= 2000 + 2 * frames, "names looked up: " .. looked)
local want = {}
for _, s in ipairs(data.rows) do if s.name:lower():find("ore", 1, true) then want[#want + 1] = s end end
O.SortRows(want, function(s) return s.sold24 end, -1)
assert(#O.rows == #want and #want > 0, #O.rows .. " rows, want " .. #want)
for i = 1, #want do assert(O.rows[i] == want[i], "row " .. i) end

-- a letter typed while names are still coming in: the old search stops, the new one ends right
for _, s in ipairs(data.rows) do s.name = nil end
looked = 0
type_("c")
type_("cl")
frames = 2
while nextFrame() do frames = frames + 1 end
assert(looked >= 2000 and looked <= 2000 + 2 * frames, "each name looked up once: " .. looked)
for _, s in ipairs(O.rows) do assert(s.name:lower():find("cl", 1, true)) end
assert(#O.rows > 0)

print("ok")
