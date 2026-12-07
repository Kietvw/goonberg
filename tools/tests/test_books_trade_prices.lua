-- Income > Trades: the tooltip said items were counted at their price when you traded,
-- but showed today's. Each trade now keeps its items' prices (new trades only).
local events = {}
local realm = { items = {} }
local price = { [2770] = 120, [2771] = 300 }
local fi = { db = {}, settings = {}, Tr = function(s) return s end, Coins = function(c) return tostring(c) .. "c" end,
  Ago = function() return "just now" end, Print = function() end }
function fi:Market() return realm end
function fi:Me() return "Tester" end
function fi:ValuePrice(id) return price[id] end
function fi:On(event, fn) events[event] = events[event] or {}; table.insert(events[event], fn) end
function fi:Fire(event, ...) for _, fn in ipairs(events[event] or {}) do fn(event, ...) end end
-- luacheck: push ignore 111 121 122
time = function() return 1700000000 end
date = os.date
UIParent = {}
CreateFrame = function()
  local f = {}
  return setmetatable(f, { __index = function() return function() return f end end })
end
-- luacheck: pop
assert(loadfile("Books.lua"))("GT", fi)
local B = fi.Books
-- 5 Copper Ore and 1 unknown item for 1g
B:RecordTrade({ who = "Bob Smith", give = 0, take = 10000, gave = { 2770, 5, 999, 1 }, got = {} })
local list = B:Data().trades
local t = list[#list]
assert(t.gaveP and t.gaveP[1] == 120 and t.gaveP[2] == 0, "a trade's item prices weren't kept")
assert(t.gotP and #t.gotP == 0)
assert(t.gaveV == 600)
print("ok")
