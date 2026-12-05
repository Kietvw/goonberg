local events, hooks = {}, {}
local realm = { bank = { Tester = { items = {} } } }
local now, inbox, total = 100, {}, 0
local item, id, gold = "Copper Ore", 2770, 10000
local fi = { db = {}, settings = {} }
function fi:Market() return realm end
function fi:Me() return "Tester" end
function fi:Realm() return realm end
function fi:ItemName() return item end
function fi.LastBag() return 0 end
function fi:Debounce() end
function fi:On(event, fn) events[event] = events[event] or {}; table.insert(events[event], fn) end
function fi:Fire(event, ...) for _, fn in ipairs(events[event] or {}) do fn(event, ...) end end
UnitName = function() return "Tester" end
time = function() return now end
C_Container = { GetContainerNumSlots = function() return 1 end, GetContainerItemInfo = function() end }
-- inbox: list of subjects; the overfull mailbox shows 50 of 120
GetInboxNumItems = function() return #inbox, total end
GetInboxInvoiceInfo = function() end
GetInboxHeaderInfo = function(i) return nil, nil, nil, inbox[i] end
GetInboxItem = function(i, slot)
  if slot == 1 and inbox[i] and inbox[i]:find("^Cancelled") then return item, id, nil, 4 end
  if slot == 1 and inbox[i] then return "Junk", 1, nil, 1 end
end
AUCTION_REMOVED_MAIL_SUBJECT = "Cancelled auction of %s"
C_AuctionHouse = { CancelAuction = function() end }
hooksecurefunc = function(target, name, fn) hooks[target] = fn or name end
assert(loadfile("Ledger.lua"))("GT", fi)
assert(loadfile("Auctions.lua"))("GT", fi)
local ledger, auctions = fi.Ledger, fi.Auctions
local d, a = ledger:Data(), auctions:Data()
local function listing(aid) return { aid = aid, n = item, id = id, m = "home", q = 4, buy = 100 * gold, dep = gold } end
local function filler() local t = {} for i = 1, 49 do t[i] = "Letter " .. i end return t end

-- cancel #1
a.lists.home = { listing(12) }
fi:Fire("AUCTION_CANCELED", 12)
inbox = filler(); table.insert(inbox, 1, "Cancelled auction of " .. item); total = 120
fi:Fire("MAIL_SHOW")
fi:Fire("MAIL_INBOX_UPDATE")
assert(#a.incoming == 0, "the first return was seen")
-- collected; the mailbox still shows only part of its mail
inbox = filler(); total = 120
fi:Fire("MAIL_INBOX_UPDATE")

-- an identical stack is cancelled later, and the mailbox opened again
now = 5000
a.lists.home = { listing(13, gold) }
fi:Fire("AUCTION_CANCELED", 13)
assert(#a.incoming == 1)
inbox = filler(); table.insert(inbox, 1, "Cancelled auction of " .. item); total = 120
fi:Fire("MAIL_SHOW")
fi:Fire("MAIL_INBOX_UPDATE")
assert(#a.incoming == 0, "the second identical return is seen on the next visit, not hidden by the first")

-- a return no mail ever matches, in a mailbox that never loads whole: let go after days
a.lists.home = { listing(14, gold) }
fi:Fire("AUCTION_CANCELED", 14)
inbox = filler(); total = 120
fi:Fire("MAIL_SHOW")
fi:Fire("MAIL_INBOX_UPDATE")
assert(#a.incoming == 1, "still awaited the same day")
now = now + 4 * 86400
fi:Fire("MAIL_SHOW")
fi:Fire("MAIL_INBOX_UPDATE")
assert(#a.incoming == 0, "not held for a month")
