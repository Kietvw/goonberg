-- The deposit rate learned from your posts is kept (it was forgotten whenever no
-- auctions were up), kept apart per duration (2-hour and 24-hour posts were mixed),
-- and an item whose vendor price hasn't loaded gets nil, "not known yet", not 0.
local events, hooks = {}, {}
local realm = {}
local now = 1000
local vendor = { [1] = 10000, [2] = 2000, [3] = 0 } -- vendor price each (id 4: not loaded)
local fi = { db = {}, settings = {}, market = "home" }
function fi:Market() return realm end
function fi:Me() return "Tester" end
function fi:ItemName(id) return "Item" .. id end
function fi.GetItemInfo(id)
  if not vendor[id] then return nil end
  return "Item" .. id, nil, nil, nil, nil, nil, nil, nil, nil, nil, vendor[id]
end
function fi:Debounce() end
function fi:On(event, fn)
  events[event] = events[event] or {}
  table.insert(events[event], fn)
end
function fi:Fire(event, ...)
  for _, fn in ipairs(events[event] or {}) do fn(event, ...) end
end
local sell = { name = "Item1", id = 1 }
-- luacheck: push ignore 111 121 122
time = function() return now end
GetTime = function() return now end
C_Timer = { After = function() end }
hooksecurefunc = function(target, name, fn) hooks[fn and name or target] = fn or name end
PostAuction = function() end
-- Classic: 1 = 2 hours, 3 = 24 hours; 5% and 30% of the vendor price a unit here
CalculateAuctionDeposit = function(runTime, stackSize) return vendor[sell.id] * stackSize * (runTime == 1 and 0.05 or 0.3) end
GetAuctionSellItemInfo = function() return sell.name, nil, 1, nil, nil, nil, nil, sell.id end
-- luacheck: pop
assert(loadfile("Auctions.lua"))("GT", fi)
local A = fi.Auctions

assert(A:DepositEach(1) == nil, "a rate before any post was seen")
-- ten posts for 2 hours
for _ = 1, 10 do hooks.PostAuction(0, 50000, 1, 5, 1) end
assert(A:DepositEach(2, "home", 1) == 100) -- 5% of 20s
-- one for 24 hours: kept apart
hooks.PostAuction(0, 50000, 3, 5, 1)
assert(A:DepositEach(2, "home", 3) == 600, "24-hour posts mixed with 2-hour ones")
assert(A:DepositEach(2, "home", 1) == 100)
-- with no duration asked: the one you posted last
assert(A:DepositEach(2) == 600)
-- every auction gone (sold, cancelled, ran out): the rate stays
A:Data().lists.home = {}
fi:Fire("FI_AUCTIONS_CHANGED")
assert(A:DepositEach(2, "home", 1) == 100, "the rate was forgotten when no auctions were up")
-- and it's saved with your things
assert(#realm.depositSeen.home == 11)
-- an item whose vendor price hasn't loaded yet: not known, not 0
assert(A:DepositEach(4, "home", 1) == nil)
-- one with no vendor price: no deposit
assert(A:DepositEach(3, "home", 1) == 0)
-- the other auction house knows nothing yet
assert(A:DepositEach(2, "neutral", 1) == nil)
-- an auction up from before posts were kept still teaches a rate
realm.depositSeen = nil
A:Data().lists.home = { { id = 1, n = "Item1", q = 2, buy = 1, dep = 1000, m = "home" } }
fi:Fire("FI_AUCTIONS_CHANGED")
assert(A:DepositEach(2) == 100)
print("ok")
