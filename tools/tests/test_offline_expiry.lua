-- Auctions that ended while you were away more than 3 days were dropped at login, and
-- the P&L then wrote off the stack waiting in your mailbox. Now they count as on their
-- way back by mail until a mailbox is opened.
local events = {}
local realm = { items = {}, bank = { Tester = { t = 1, items = {} } } }
local DAY = 86400
local now = 100 * DAY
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
local box = {} -- what's in the mailbox: { name, count }
-- luacheck: push ignore 111 121 122
time = function() return now end
GetTime = function() return now end
C_Timer = { After = function() end }
C_Container = { GetContainerNumSlots = function() return 1 end, GetContainerItemInfo = function() end }
GetInboxNumItems = function() return #box, #box end
GetInboxHeaderInfo = function(i) if box[i] then return nil, nil, nil, "Auction expired: " .. box[i][1], nil, nil, 29, 1 end end
GetInboxItem = function(i, a) if a == 1 and box[i] then return box[i][1], nil, nil, box[i][2] end end
GetInboxInvoiceInfo = function() end
-- luacheck: pop

assert(loadfile("Ledger.lua"))("GT", fi)
assert(loadfile("Auctions.lua"))("GT", fi)
local L, A = fi.Ledger, fi.Auctions
local d, a = L:Data(), A:Data()

-- Buy 20 Copper Ore for 2g and list them for 24 h. The mailbox was empty then.
d.entries = { { t = now - 10, k = "buy", i = ORE, q = 20, g = 20000, f = 0, v = 2 } }
L:SnapshotMail(true)
a.lists.home = { { aid = 3, n = ORE, id = ID, m = "home", q = 20, buy = 40000, dep = 500, expLo = now + DAY, expHi = now + DAY } }
-- Log off for 5 days. The stack comes back to the mailbox meanwhile.
now = now + 5 * DAY
fi:Fire("PLAYER_LOGIN")
assert(#a.lists.home == 0)
assert(#a.incoming == 1 and a.incoming[1].expired and a.incoming[1].q == 20)
assert(L:Reconcile() == 0, "the stack waiting in the mailbox was written off at login")
assert(L:Summary(0).open[ORE] == 20)

-- a second login, days later, still without opening a mailbox: still on its way
now = now + 4 * DAY
fi:Fire("PLAYER_LOGIN")
assert(#a.incoming == 1)
assert(L:Reconcile() == 0)

-- At the mailbox: the stack is there, and the expected mail goes
box = { { ORE, 20 } }
fi:Fire("MAIL_SHOW")
assert(#a.incoming == 0)
fi:Fire("MAIL_CLOSED")
assert(d.mailbox.items[ORE] == 20)
assert(L:Reconcile() == 0)

-- A sale's money mail expected before you left is kept too: its units are held until
-- the invoice is read
a.incoming = { { id = ID, n = ORE, q = 20, gross = 40000, net = 38000, due = now - 4 * DAY, m = "home" } }
box = {}
L:SnapshotMail(true)
fi:Fire("PLAYER_LOGIN")
assert(#a.incoming == 1)
assert(L:Reconcile() == 0, "units in a sale whose mail wasn't read yet were written off")
-- (after AH mail's 30 days it goes)
now = now + 31 * DAY
fi:Fire("PLAYER_LOGIN")
assert(#a.incoming == 0)
print("ok")
