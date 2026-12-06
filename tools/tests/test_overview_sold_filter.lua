-- The Overview's "Volume" filter (est. sales a day): items that sell less than the pick a day (or whose
-- sales aren't measured yet) leave the list and the top gainer/loser, the pick is kept
-- between sessions, and the filter row still leaves the search box room at the
-- narrowest window.
-- From the repo root: lua5.1 tools/tests/test_overview_sold_filter.lua
C_Timer = { After = function(_, fn) fn() end }
GameTooltip_Hide = function() end
time = os.time

-- A frame that takes any call. What a test reads is kept: text, width, where it's
-- anchored. Create* hands back another, Get* a number.
local function stub(kind)
  local f = { kind = kind }
  function f:SetText(t) self.text = t end
  function f:SetWidth(w) self.width = w end
  function f:GetWidth() return rawget(self, "width") or 0 end
  function f:GetStringWidth() return 7.2 * #tostring(rawget(self, "text") or "") end
  function f:SetPoint(point, rel, relPoint, x) self.at = { point = point, rel = rel, relPoint = relPoint, x = x } end
  function f:Select(v) self.selected = v end
  return setmetatable(f, { __index = function(_, k)
    if type(k) ~= "string" then return nil end
    if k:find("^Create") then return function() return stub(k) end end
    if k:find("^Get") then return function() return 0 end end
    return function() end
  end })
end
CreateFrame = function() return stub("Frame") end
GameTooltip = stub("GameTooltip")

-- 1 sells well and is up a little, 2 is up 4,000% and nobody buys it, 3 is up with
-- sales not measured yet, 4 sells slowly, 5 sells best and is down.
local function row(id, change, qty, perDay)
  return { id = id, price = 100 * id, c24 = change, c7 = change, qty = qty, soldPerDay = perDay,
    sold24 = perDay or 0, sold7 = (perDay or 0) * 7, onAH = true, cat = "Trade Goods", thin = false }
end
local data = { rows = { row(1, 10, 50, 30), row(2, 4000, 6, 0), row(3, 500, 8, nil), row(4, -20, 10, 2), row(5, -40, 100, 60) },
  gold = { sold24 = 0 }, listed = 174 }

local function open(settings)
  local dropdowns, boxes = {}, {}
  local W = setmetatable({ SIZE = { cell = 12 }, FONT = "font", Size = function(n) return n end }, {
    __index = function(_, k) return function() return stub(k) end end,
  })
  function W.Dropdown(_, entries, onPick, width)
    local d = stub("Dropdown")
    d.entries, d.onPick, d.width = entries, onPick, width
    dropdowns[#dropdowns + 1] = d
    return d
  end
  W.CheckDropdown = function(_, _, _, _, width) local d = stub("CheckDropdown"); d.width = width; return d end
  function W.EditBox(_, width, hint)
    local e = stub("EditBox")
    e.width, e.hint = width, hint
    boxes[#boxes + 1] = e
    return e
  end
  local fi = {
    settings = settings or {}, Widgets = W, colors = setmetatable({}, { __index = function() return { 1, 1, 1 } end }),
    categories = { "All", "Trade Goods" }, Tr = function(s) return s end,
    Percent = function(v) return v and (v .. "%") or "-" end, Number = tostring, Coins = tostring,
    ChangeColor = function() return { 1, 1, 1 } end, ParseMoney = tonumber,
    Heatmap = { Build = function() end, Show = function() end },
    History = { INDEX_SIZE = 50, OverviewAsync = function() return data end, IndexLevel = function() end, IndexChange = function() end },
  }
  function fi:On() end
  function fi:Debounce(_, _, fn) fn() end
  function fi:Realm() return {} end
  function fi:ItemName(id) return "Item " .. id, false end
  assert(loadfile("UI/Overview.lua"))("GoonbergTerminal", fi)
  local O = fi.OverviewTab
  local tab = O:Build(stub("parent"))
  O.sort, O.dir = "chgA", -1 -- biggest move first: how the noise gets to the top
  O:Refresh()
  local sold
  for _, d in ipairs(dropdowns) do if d.entries[1] == "Any" and d.entries[2] == "1+" then sold = d end end
  assert(sold, "no Volume dropdown on the Overview")
  return O, sold, fi, boxes, tab
end

local function ids(O)
  local t = {}
  for i, r in ipairs(O.rows) do t[i] = r.id end
  return table.concat(t, ",")
end

-- nothing picked: everything, and the 4,000% item nobody buys tops the list and the card
local O, sold, fi = open()
assert(sold.selected == "Any")
assert(ids(O) == "2,3,1,4,5", ids(O))
assert(O.cards[4].value.text == "Item 2", "top gainer: " .. tostring(O.cards[4].value.text))

-- 1+ a day: the one with no sales and the one not measured yet go, from the cards too
sold.onPick("1+")
assert(ids(O) == "1,4,5", ids(O))
assert(O.cards[4].value.text == "Item 1" and O.cards[5].value.text == "Item 5",
  tostring(O.cards[4].value.text) .. " / " .. tostring(O.cards[5].value.text))
assert(fi.settings.ovMinSold == "1+", "the pick isn't kept")
sold.onPick("5+")
assert(ids(O) == "1,5", ids(O))
sold.onPick("50+")
assert(ids(O) == "5", ids(O))
-- with the other filters: gainers only, of those that sell
sold.onPick("1+")
O.move = "Gainers"; O:Refresh()
assert(ids(O) == "1", ids(O))
O.move = "All"
-- back to Any: everything again, and nothing kept
sold.onPick("Any")
assert(ids(O) == "2,3,1,4,5" and fi.settings.ovMinSold == nil, ids(O))

-- the pick from last session is there when the window opens
local O2, sold2 = open({ ovMinSold = "20+" })
assert(O2.minSold == "20+" and sold2.selected == "20+" and ids(O2) == "1,5", ids(O2))
-- one this version doesn't offer: no filter
local O3, sold3 = open({ ovMinSold = "7+" })
assert(O3.minSold == "Any" and sold3.selected == "Any" and ids(O3) == "2,3,1,4,5")

-- The filter row at the narrowest window (890 for the tab): from the search box's right
-- edge, each control is anchored to the one on its right, down to the window's edge.
local _, _, _, boxes = open()
local search
for _, e in ipairs(boxes) do if e.hint == "Search" then search = e end end
assert(search, "no search box")
local used, at = 0, search.at -- (the last SetPoint: its right edge)
assert(at.point == "RIGHT")
while at and at.rel and at.relPoint == "LEFT" do
  local c = at.rel
  used = used + math.abs(at.x) + (rawget(c, "width") or c:GetStringWidth())
  at = rawget(c, "at")
  if at and at.point == "TOPRIGHT" then used = used + math.abs(at.rel); break end -- (the edge: SetPoint("TOPRIGHT", x, y))
end
local room = math.floor(890 - 16 - used)
assert(room >= 70, ("the search box gets %d at the narrowest window"):format(room))

print("ok")
