-- The Crates tab: every Waylaid Crate, the cheapest bundle that fills it, the crate and
-- fill together, and the cost of each Merchant's Favor; the tab draws its rows and
-- tooltips without errors, with prices and without.
local fi, env = dofile("tools/tests/addon.lua")
local prices = {}
function fi:Price(id) return prices[id] end
function fi:ItemName() return nil end
fi.load("Crates")
fi.load("CrateShop")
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

-- --- the merchants' goods: every profession listed, every item priced in Favor ---------
local n = 0
for _, p in ipairs(CR.PROFESSIONS) do
  assert(CR.SHOP[p] and #CR.SHOP[p] > 0, "no goods for " .. p)
  for _, it in ipairs(CR.SHOP[p]) do
    n = n + 1
    assert(type(it[1]) == "number" and type(it[2]) == "string" and it[3] > 0, p .. ": " .. tostring(it[2]))
  end
end
assert(n == 334, "merchant goods: " .. n)
-- Favor through the cheapest crate: Apprentice Ore at 116c a Favor (crate 80 + 600 copper)
prices[TIN] = nil
local best = CR:CheapestFavor()
assert(best and best.id == ORE and best.perFavor == 136, "cheapest favor: " .. tostring(best and best.name) .. " " .. tostring(best and best.perFavor))
local fake = { id = ORE, favor = 5, perFavor = 100, name = "Waylaid Crate: Apprentice Ore" }
local ench = CR:ShopRows("Enchanting", fake)
assert(#ench == #CR.SHOP.Enchanting)
local e = ench[1]
assert(e.viaFavor == e.favor * 100 and e.crates == math.ceil(e.favor / 5) and e.cost == e.viaFavor and e.how == "favor")
prices[e.id] = e.viaFavor - 1
e = CR:ShopRows("Enchanting", fake)[1]
assert(e.ah == e.viaFavor - 1 and e.cost == e.ah and e.how == "ah", "cheaper on the AH")
prices[e.id] = nil
-- an item the game hasn't loaded: our own name, not "Item 123"
local itemName = fi.ItemName
function fi:ItemName(id) return "Item " .. id, true end
assert(CR:ShopRows("Enchanting", fake)[1].name == CR.SHOP.Enchanting[1][2], "a placeholder name")
function fi:ItemName() return "Loaded" end
assert(CR:ShopRows("Enchanting", fake)[1].name == "Loaded")
fi.ItemName = itemName
-- no crate priced: no Favor price, no cost
local po, pp = prices[ORE], prices[PARTS]
prices[ORE], prices[PARTS] = nil, nil
e = CR:ShopRows("Enchanting")[1]
prices[ORE], prices[PARTS] = po, pp
assert(e.viaFavor == nil and e.cost == nil)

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
    l.makeRow, l.update, l.rowCount = makeRow, update, n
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
-- each stand-in frame keeps its own scripts
local frames = {}
local function scripted()
  local f = stub()
  f._scripts = {}
  f.SetScript = function(self, ev, fn) self._scripts[ev] = fn end
  f.GetParent = function(self) return self._parent end
  frames[#frames + 1] = f
  return f
end
local found = {}
fi.DealsTab = { FindOnAH = function(_, id) found[#found + 1] = id end }
T:Build(stub())
T:Refresh()
assert(#lists == 2 and lists[1].count == 30)
-- cheapest Favor first, the unpriced ones last
assert(T.rows[1].id == ORE, "the cheapest Favor isn't first")
assert(T.rows[#T.rows].perFavor == nil)
local l = lists[1]
-- a row and its +/- (the frames makeRow made: the row, then the toggle)
local function newRow(list)
  frames = {}
  env.CreateFrame = function(_, _, parent) local f = scripted(); f._parent = parent; return f end
  local r = list.makeRow(stub())
  env.CreateFrame = function() return stub() end
  return r, frames[2]
end
local function drawAll(list, rows)
  for i = 1, #rows do
    local r = newRow(list)
    list.update(r, i)
    r._scripts.OnEnter(r)
  end
end
drawAll(l, T.rows)

-- left-click a crate: find it on the AH (it stays shut); its +/- opens it
local r, toggle = newRow(l)
l.update(r, 1)
assert(r.row.id == ORE and toggle and toggle._parent == r)
r._scripts.OnClick(r, "LeftButton")
assert(found[#found] == ORE and not T.expanded[ORE], "left-click finds the crate")
toggle._scripts.OnClick(toggle)
assert(T.expanded[ORE] and lists[1].count == 32, "opening a crate: " .. lists[1].count)
local copper, tin = T.rows[2], T.rows[3]
assert(copper.bundle and copper.crate.id == ORE and copper.bundle.id == COPPER)
assert(copper.fill == 600 and copper.total == 680 and copper.perFavor == 136)
assert(tin.bundle.id == TIN and tin.fill == nil and tin.total == nil and tin.perFavor == nil, "an unpriced fill has no cost")
assert(not T.rows[4].bundle, "the next crate follows its fills")
drawAll(l, T.rows)
-- left-click a fill: find the fill
local b = newRow(l)
l.update(b, 2)
b._scripts.OnClick(b, "LeftButton")
assert(found[#found] == COPPER)
-- right-click the crate: closes it
r._scripts.OnClick(r, "RightButton")
assert(not T.expanded[ORE] and lists[1].count == 30)
-- Expand all opens every crate (every fill under it)
for _, c in ipairs(CR.CRATES) do T.expanded[c.id] = true end
T:Refresh()
local fills = 0
for _, c in ipairs(CR.CRATES) do fills = fills + #c.fills end
assert(lists[1].count == 30 + fills, "all open: " .. lists[1].count)
drawAll(l, T.rows)
T.expanded = {}

-- --- Show: Enchanting lists the merchant's enchanting goods -----------------------------
T.view = "Enchanting"
T:Refresh()
local sl = lists[2]
for _, p in ipairs(CR.PROFESSIONS) do assert(sl.rowCount >= #CR.SHOP[p], "the list makes too few rows for " .. p) end
assert(sl.count == #CR.SHOP.Enchanting, "enchanting goods: " .. tostring(sl.count))
assert(T.best and T.best.id == ORE)
drawAll(sl, T.shopRows)
for _, x in ipairs(T.shopRows) do
  assert(x.viaFavor == math.floor(x.favor * T.best.perFavor + 0.5) and x.cost)
end
-- sorted by skill, lowest first (the unskilled last)
for i = 2, #T.shopRows do
  local a, c = T.shopRows[i - 1].skill, T.shopRows[i].skill
  assert(c == nil or (a and a <= c), "skill order")
end
local s1 = newRow(sl)
sl.update(s1, 1)
s1._scripts.OnClick(s1, "LeftButton")
assert(found[#found] == T.shopRows[1].id)
-- every profession draws
for _, p in ipairs(CR.PROFESSIONS) do
  T.view = p
  T:Refresh()
  assert(sl.count == #CR.SHOP[p])
  drawAll(sl, T.shopRows)
end
-- no crate priced: still drawn, no costs
for k in pairs(prices) do prices[k] = nil end
T:Refresh()
assert(T.best == nil and T.shopRows[1].cost == nil)
drawAll(sl, T.shopRows)
T.view = "Crates"
T:Refresh()
print("ok")
