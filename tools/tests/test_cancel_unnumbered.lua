-- On a client with only the modern AH, an auction you just posted (no number yet: your
-- list hadn't been read) and cancelled at once wasn't recognised: its deposit wasn't
-- counted and the stack coming back by mail wasn't expected. Now it's found by item,
-- size and price, as on clients with both lists.
local events, hooks = {}, {}
local realm = { bank = { Tester = { items = {} } } }
local now = 100
local fi = { db = {}, settings = {} }
function fi:Market() return realm end
function fi:Me() return "Tester" end
function fi:Realm() return realm end
function fi:ItemName() return "Copper Ore" end
function fi.LastBag() return 0 end
function fi:Debounce() end
function fi:CutRate() return 0.05 end
function fi:On(event, fn) events[event] = events[event] or {}; table.insert(events[event], fn) end
function fi:Fire(event, ...) for _, fn in ipairs(events[event] or {}) do fn(event, ...) end end
-- luacheck: push ignore 111 121 122
time = function() return now end
GetTime = function() return now end
C_Timer = { After = function() end }
C_Container = { GetContainerNumSlots = function() return 1 end, GetContainerItemInfo = function() end }
local owned = {}
C_AuctionHouse = {
  CancelAuction = function() end,
  GetOwnedAuctions = function() return owned end,
}
hooksecurefunc = function(target, name, fn) hooks[name] = fn end
-- (no GetAuctionItemInfo: the modern AH only)
-- luacheck: pop
assert(loadfile("Ledger.lua"))("GT", fi)
assert(loadfile("Auctions.lua"))("GT", fi)
local L, A = fi.Ledger, fi.Auctions
local a = A:Data()
assert(hooks.CancelAuction, "no cancel hook on a modern-only client")

-- 20 ore posted at 50c each (a commodity: the list says the price each), 1g deposit
A:AddPosted(2770, 20, 1000, 0, 10000, 1, nil, 1)
assert(#a.lists.home == 1 and not a.lists.home[1].aid)
owned = { { auctionID = 77, status = 0, quantity = 20, buyoutAmount = 50, itemKey = { itemID = 2770 } } }
hooks.CancelAuction(77)
fi:Fire("AUCTION_CANCELED", 77)
assert(#a.lists.home == 0, "the cancelled auction stayed listed")
assert(#a.incoming == 1 and a.incoming[1].canceled and a.incoming[1].q == 20, "its stack wasn't expected back by mail")
local deposits = 0
for _, e in ipairs(L:Data().entries) do if e.k == "deposit" then deposits = deposits + e.f end end
assert(deposits == 10000, "its deposit wasn't counted")
print("ok")
