-- Part of a stack sells while you're away from the AH. The sale notice can't say how
-- many went, so the stack is marked sold as a guess. At the mailbox that guess used to
-- be dropped with its mail, and the rest of the stack, still up, was written off.
local events = {}
local realm = { items = {}, bank = { Tester = { t = 1, items = {} } } }
local now = 1000
local ORE, ID = "Copper Ore", 2770
local fi = { db = {}, settings = {}, Print = function() end, Coins = tostring, Number = tostring }
function fi:Market() return realm end
function fi:Realm() return realm end
function fi:Me() return "Tester" end
function fi:ItemName() return ORE end
function fi:ItemLink() return nil end
function fi.LastBag() return 0 end
function fi:Debounce() end
function fi:CutRate() return 0.05 end
function fi:On(event, fn)
  events[event] = events[event] or {}
  table.insert(events[event], fn)
end
function fi:Fire(event, ...)
  for _, fn in ipairs(events[event] or {}) do fn(event, ...) end
end
-- luacheck: push ignore 111 121 122
time = function() return now end
GetTime = function() return now end
C_Timer = { After = function() end }
C_Container = { GetContainerNumSlots = function() return 1 end, GetContainerItemInfo = function() end }
GetInboxNumItems = function() return 0, 0 end
GetInboxHeaderInfo = function() end
GetInboxItem = function() end
-- luacheck: pop

assert(loadfile("Ledger.lua"))("GT", fi)
assert(loadfile("Auctions.lua"))("GT", fi)
local L, A = fi.Ledger, fi.Auctions
local d, a = L:Data(), A:Data()

-- Buy 200 Copper Ore at 10s (20g). List all 200 at 20s each (40g buyout).
d.entries = { { t = 100, k = "buy", i = ORE, q = 200, g = 200000, f = 0, v = 2 } }
a.lists.home = { { aid = 5, n = ORE, id = ID, m = "home", q = 200, buy = 400000, dep = 3000, expHi = now + 86400 } }
L:SnapshotMail(true)

-- Away from the AH, a buyer takes 20 (4g, 5% cut).
fi.ahOpen = false
A:OnSold(ORE)
assert(a.lists.home[1].sold and a.lists.home[1].guessSold)
assert(#a.incoming == 1 and a.incoming[1].q == 200)

-- At a mailbox, two hours on: the 20-unit invoice is read
now = now + 7200
d.entries[#d.entries + 1] = { t = 1001, k = "sale", i = ORE, q = 20, g = 40000, f = 2000, v = 2 }
fi:Fire("FI_LEDGER_CHANGED")
fi:Fire("MAIL_SHOW")
L:SnapshotMail(true)
assert(L:Reconcile() == 0, "the rest of the stack, still up, was written off")
local s = L:Summary(0)
assert(s.open[ORE] == 180 and s.written == 0)
assert(s.net == 18000, ("flipping should be +1.8g, got %s"):format(s.net))

-- The next read of your list says what's really up: the stack, smaller
fi.ahOpen = true
A:Update("home", { { aid = 5, n = ORE, id = ID, q = 180, buy = 360000, bid = 0, minBid = 0 } }, false)
assert(#a.lists.home == 1 and not a.lists.home[1].sold and a.lists.home[1].q == 180)
assert(L:Reconcile() == 0)

-- A single item sold away from the AH is still done once its mail has come
a.lists.home = { { aid = 6, n = ORE, id = ID, m = "home", q = 1, buy = 2000 } }
fi.ahOpen = false
A:OnSold(ORE)
now = now + 7200
fi:Fire("MAIL_SHOW")
assert(#a.lists.home == 0)
print("ok")
