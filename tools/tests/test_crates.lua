-- The Crates tab: every Waylaid Crate, the cheapest bundle that fills it, the crate and
-- fill together, and the cost of each Merchant's Favor; the tab draws its rows and
-- tooltips without errors, with prices and without.
local fi, env = dofile("tools/tests/addon.lua")
local prices = {}
function fi:Price(id) return prices[id] end
function fi:ItemName() return nil end
fi.load("Crates")
local CR = fi.Crates

-- --- the data: 30 crates, each named and priced in Favor, every fill item named ------
assert(#CR.CRATES == 30, "crates: " .. #CR.CRATES)
local seen = {}
for _, c in ipairs(CR.CRATES) do
  assert(not seen[c.id], "a crate twice: " .. c.id); seen[c.id] = true
  assert(CR.FAVOR[c.tier] and CR.LEVEL[c.tier], c.name)
  assert(c.name:find(c.tier, 1, true) and c.name:find(c.kind, 1, true), "tier/kind don't match the name: " .. c.name)
  assert(#c.fills >= 2, c.name)
  local crafted = c.kind == "Fabrics" or c.kind == "Ingots" or c.kind == "Parts"
  assert((c.crafted or false) == crafted, "crafted goods crates are the green ones: " .. c.name)
  for _, b in ipairs(c.fills) do
    assert(CR.NAMES[b[1]], c.name .. ": no name for item " .. b[1])
    assert(b[2] > 0 and b[2] == math.floor(b[2]))
  end
end
assert(CR.Favor({ tier = "Apprentice" }) == 5 and CR.Favor({ tier = "Artisan" }) == 20)
assert(CR.Favor({ tier = "Apprentice", crafted = true }) == 10 and CR.Favor({ tier = "Artisan", crafted = true }) == 40)

local function row(id) for _, x in ipairs(CR:Rows()) do if x.id == id then return x end end end

-- --- Apprentice Ore: 20 Copper Ore or 20 Tin Ore -------------------------------------
local ORE, COPPER, TIN = 248683, 2770, 2771
local x = row(ORE)
assert(x.favor == 5 and x.level == 10 and x.price == nil and x.best == nil and x.total == nil)
prices[COPPER], prices[TIN] = 30, 25          -- 20 tin (500c) is the cheaper fill
x = row(ORE)
assert(x.best.id == TIN and x.fill == 500, "the cheapest fill: " .. tostring(x.fill))
assert(x.total == nil and x.perFavor == nil, "no total without the crate's price")
prices[ORE] = 80
x = row(ORE)
assert(x.total == 580 and x.perFavor == 116, "total/per favor: " .. tostring(x.total) .. " " .. tostring(x.perFavor))
-- a fill with no price is skipped, not counted as free
prices[TIN] = nil
x = row(ORE)
assert(x.best.id == COPPER and x.fill == 600 and x.bundles[2].cost == nil)

-- --- a crafted crate: double the Favor ------------------------------------------------
local PARTS = 248713 -- Artisan Parts: 40 Favor
prices[PARTS], prices[16000] = 20000, 50000 -- 2 Thorium Tubes
x = row(PARTS)
assert(x.favor == 40 and x.fill == 100000 and x.total == 120000 and x.perFavor == 3000)

-- --- the tab, with stand-in frames ---------------------------------------------------
local function stub()
  return setmetatable({}, { __index = function(_, k)
    if k == "GetHeight" then return function() return 30 end end
    if not k:match("^%u") then return nil end
    return function() return stub() end
  end })
end
env.CreateFrame = function() return stub() end
env.GameTooltip = stub()
env.GameTooltip_Hide = function() end
env.IsModifiedClick = function() return false end
fi.colors = setmetatable({}, { __index = function() return { 1, 1, 1, 1 } end })
local lists = {}
fi.Widgets = setmetatable({
  SIZE = { cell = 13 },
  SortRows = function(rows, key, dir)
    table.sort(rows, function(a, b)
      local va, vb = a[key], b[key]
      if va == nil then return false elseif vb == nil then return true end
      if dir < 0 then return va > vb else return va < vb end
    end)
  end,
  List = function(_, n, _, makeRow, update)
    local l = stub()
    l.makeRow, l.update = makeRow, update
    function l:SetCount(c) self.count = c end
    lists[#lists + 1] = l
    return l
  end,
}, { __index = function() return function() return stub() end end })
function fi:ItemIcon() return 1 end
function fi:ItemQualityColor() return 1, 1, 1 end
function fi:Market() return { lastScan = 0 } end
function fi:MarketName() return "Horde AH" end
fi.Coins = function(c) return tostring(c) .. "c" end
fi.Ago = function() return "now" end
fi.load("UI/Crates")
local T = fi.CratesTab
T:Build(stub())
T:Refresh()
assert(#lists == 1 and lists[1].count == 30)
-- cheapest Favor first, the unpriced ones last
assert(T.rows[1].id == ORE, "the cheapest Favor isn't first")
assert(T.rows[#T.rows].perFavor == nil)
-- every row draws, and its tooltip too (and clicking a crate opens it)
local l = lists[1]
local function drawAll()
  local scripts
  for i = 1, #T.rows do
    scripts = {}
    env.CreateFrame = function() local f = stub(); f.SetScript = function(_, ev, fn) scripts[ev] = fn end; return f end
    local r = l.makeRow(stub())
    env.CreateFrame = function() return stub() end
    l.update(r, i)
    scripts.OnEnter(r)
  end
end
drawAll()

-- open Apprentice Ore by clicking it: a row for each of its two fills, under it
local scripts = {}
env.CreateFrame = function() local f = stub(); f.SetScript = function(_, ev, fn) scripts[ev] = fn end; return f end
local r = l.makeRow(stub())
env.CreateFrame = function() return stub() end
l.update(r, 1)
assert(r.row.id == ORE)
scripts.OnClick(r, "LeftButton")
assert(T.expanded[ORE] and lists[1].count == 32, "opening a crate: " .. lists[1].count)
local copper, tin = T.rows[2], T.rows[3]
assert(copper.bundle and copper.crate.id == ORE and copper.bundle.id == COPPER)
assert(copper.fill == 600 and copper.total == 680 and copper.perFavor == 136)
assert(tin.bundle.id == TIN and tin.fill == nil and tin.total == nil and tin.perFavor == nil, "an unpriced fill has no cost")
assert(not T.rows[4].bundle, "the next crate follows its fills")
drawAll()
-- Expand all opens every crate (every fill under it); again closes them
T.expanded = {}
for _, c in ipairs(CR.CRATES) do T.expanded[c.id] = true end
T:Refresh()
local fills = 0
for _, c in ipairs(CR.CRATES) do fills = fills + #c.fills end
assert(lists[1].count == 30 + fills, "all open: " .. lists[1].count)
drawAll()
l.update(r, 1)
scripts.OnClick(r, "LeftButton")
assert(not T.expanded[T.rows[1].id] or T.rows[1].bundle == nil)
print("ok")
