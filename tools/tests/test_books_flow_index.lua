-- Every gold change (loot, a repair, a quest) threw away the per-player trade index,
-- so the next player tooltip walked every trade of every character again. Gold in or
-- out changes no trade: the index is kept. A new trade still rebuilds it.
local events = {}
local realm = { items = {} }
local fi = { db = {}, settings = {}, Tr = function(s) return s end, Coins = function(c) return tostring(c) .. "c" end,
  Ago = function() return "just now" end }
function fi:Market() return realm end
function fi:Me() return "Tester" end
function fi:ValuePrice() return 100 end
function fi:Print() end
function fi:Debounce() end
function fi:On(event, fn)
  events[event] = events[event] or {}
  table.insert(events[event], fn)
end
function fi:Fire(event, ...)
  for _, fn in ipairs(events[event] or {}) do fn(event, ...) end
end
-- luacheck: push ignore 111 121 122
time = function() return 1700000000 end
date = os.date
C_Timer = { After = function() end }
UnitName = function() return "Tester" end
CreateFrame = function()
  return setmetatable({}, { __index = function() return function() end end })
end
-- luacheck: pop
assert(loadfile("Books.lua"))("GT", fi)
local B = fi.Books
local d = B:Data()
-- trades that count each time they're read
local reads = 0
local function trade(t)
  return setmetatable({}, { __index = function(_, k) if k == "who" then reads = reads + 1 end return t[k] end })
end
d.trades[1] = trade({ t = 1, who = "Alice-Realm", give = 100, take = 0, gave = {}, got = {} })
d.trades[2] = trade({ t = 2, who = "Bob-Realm", give = 0, take = 50, gave = {}, got = {} })

local p = B:Player("Alice-Realm")
assert(p and p.n == 1)
local before = reads
B:Add("loot", 500)
B:Add("repair", -120)
assert(B:Player("Alice-Realm").n == 1)
assert(reads == before, "a gold change made every trade be read again")
-- a new trade: read again, and counted
d.trades[3] = trade({ t = 3, who = "Alice-Realm", give = 10, take = 0, gave = {}, got = {} })
fi:Fire("FI_BOOKS_CHANGED")
assert(B:Player("Alice-Realm").n == 2 and reads > before)
print("ok")
