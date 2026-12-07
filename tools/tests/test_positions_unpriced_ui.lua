-- Positions: holdings none of which has a price showed "0c" and "+0c" (worth nothing,
-- no gain) where their worth is unknown: now "?". A lost deposit is a step of its
-- position, and its P&L shows with nothing sold yet. A position at a loss isn't the
-- "Best Position".
local realm = { items = {}, bank = {}, wealth = {} }
-- frames that take whatever they're given and keep the last text set on them
local mt = {}
local function frame() return setmetatable({}, mt) end
mt.__index = function(_, k)
  if k == "SetText" then return function(self, s) rawset(self, "_t", s) end end
  if k == "SetMoney" then return function(self, v) rawset(self, "_t", "money:" .. tostring(v)) end end
  return frame()
end
mt.__call = function() return frame() end
local made, update
local W = setmetatable({ SIZE = { cell = 12 } }, { __index = function(_, k)
  if k == "List" then
    return function(_, _, _, m, u) made, update = m, u; return frame() end
  end
  if k == "SortRows" then return function() end end
  return function() return frame() end
end })
local white = { 1, 1, 1 }
local fi = { db = {}, settings = {}, Print = function() end, Widgets = W,
  colors = setmetatable({}, { __index = function() return white end }) }
function fi.Coins(v) return tostring(v) .. "c" end
function fi.Tr(s) return s end
function fi.Percent(v) return tostring(v) .. "%" end
function fi:Market() return realm end
function fi:Realm() return realm end
function fi:Me() return "Banky" end
function fi:ItemName(id) return "Item " .. tostring(id), true end
function fi.LastBag() return 0 end
function fi:Debounce() end
function fi:CutRate() return 0.05 end
function fi:CutText() return "5%" end
function fi:Price() return nil end
function fi:ValuePrice() return nil end
function fi.GetItemInfo() return nil end
function fi:ItemIDFromLink() return nil end
local events = {}
function fi:On(e, fn) events[e] = events[e] or {}; table.insert(events[e], fn) end
function fi:Fire(e, ...) for _, fn in ipairs(events[e] or {}) do fn(e, ...) end end
-- luacheck: push ignore 111 121 122
time = function() return 100000 end
date = os.date
CreateFrame = function() return frame() end
C_Timer = { After = function() end }
GameTooltip = frame()
GameTooltip_Hide = function() end
-- luacheck: pop
assert(loadfile("Ledger.lua"))("GT", fi)
fi.PnLTab = { PERIODS = {}, period = "All", since = function() return 0 end }
assert(loadfile("UI/Positions.lua"))("GT", fi)
local L, V = fi.Ledger, fi.PositionsView
local d = L:Data()

local function render()
  V.cache = nil
  for _, g in ipairs((L:Positions(0))) do V.expanded[g.opened .. "|" .. g.name] = true end
  V:Refresh()
  local r = made(frame())
  local drawn = {}
  for i = 1, #V.rows do
    r = made(frame())
    update(r, i)
    drawn[i] = r
  end
  return V.rows, drawn
end
V:Build(frame())

-- 10 ore bought (no price known), 1g deposit lost listing them
d.entries = { { t = 1, k = "buy", i = "Ore", q = 10, g = 100000, f = 0, v = 2 }, { t = 2, k = "deposit", i = "Ore", q = 10, g = 0, f = 10000, v = 2 } }
fi:Fire("FI_LEDGER_CHANGED")
local rows, drawn = render()
assert(V.stats[4].value._t == "?", "every unit unpriced: worth showed " .. tostring(V.stats[4].value._t))
assert(not V.stats[4].sub._t:find("+0c", 1, true), V.stats[4].sub._t)
local sawDeposit
for i, row in ipairs(rows) do
  if row.kind == "pos" then
    assert(drawn[i].cells.realized._t == "money:-10000", "the deposit's P&L wasn't shown: " .. tostring(drawn[i].cells.realized._t))
  elseif row.kind == "step" and row.st.kind == "deposit" then
    sawDeposit = true
    assert(drawn[i].sAction._t == "Deposit lost")
  elseif row.kind == "hold" then
    assert(drawn[i].cells.held._t == "?", "holding row: " .. tostring(drawn[i].cells.held._t))
  end
end
assert(sawDeposit, "no deposit step")

-- a sale at a loss is no "best position"
d.entries = { { t = 1, k = "buy", i = "Ore", q = 10, g = 100000, f = 0, v = 2 }, { t = 2, k = "sale", i = "Ore", q = 10, g = 50000, f = 2500, v = 2 } }
fi:Fire("FI_LEDGER_CHANGED")
render()
assert(V.stats[5].value._t == "-", "a losing position was the best: " .. tostring(V.stats[5].value._t))
print("ok")
