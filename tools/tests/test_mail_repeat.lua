-- A second identical AH mail, sent within three minutes of one already collected, is
-- booked (it used to be taken for the first one and never counted). The same mail read
-- again, a moment later or days later, is still counted once.
local fi, env = dofile("tools/tests/addon.lua")
local realm = {}
local now = 20000 * 86400
local inbox = {} -- each mail: { kind, sent }
env.UnitName = function() return "Tester" end
env.time = function() return now end
env.GetInboxNumItems = function() return #inbox end
env.GetInboxHeaderInfo = function(i)
  -- AH mail lasts 30 days: daysLeft falls as the mail ages
  return nil, nil, nil, "Auction successful: Copper Ore (20)", nil, nil, 30 - (now - inbox[i][2]) / 86400
end
env.GetInboxInvoiceInfo = function(i)
  local kind = inbox[i][1]
  return kind, "Copper Ore", "Someone", 20000, nil, 0, kind == "seller" and 1000 or 0, nil, nil, nil, 20
end
fi.Realm = function() return realm end
fi.load("Ledger")
local L = fi.Ledger

local function count(kind)
  local n = 0
  for _, e in ipairs(L:Data().entries) do if e.k == kind then n = n + 1 end end
  return n
end

-- Buyer A takes 20 Ore for 2g at 12:00:00. The mail is read, then collected.
local A = now
inbox = { { "seller", A } }
L:ReadInbox()
assert(count("sale") == 1)
now = now + 30
L:ReadInbox() -- read again a moment later: the same mail
assert(count("sale") == 1, "the same mail was counted twice")
inbox = {}
L:ReadInbox()
-- Buyer B takes another 20 for 2g at 12:01:30.
local B = A + 90
now = B + 5
inbox = { { "seller", B } }
L:ReadInbox()
assert(count("sale") == 2, "a second identical sale within three minutes was never booked")
assert(L:Summary(0).farmGross == 40000)
-- read again three days later: still two
now = now + 3 * 86400
L:ReadInbox()
assert(count("sale") == 2)

-- Both mails in the box together, read twice: two, not four
local d = L:Data()
d.entries, d.seen = {}, {}
now = 30000 * 86400
inbox = { { "buyer", now - 60 }, { "buyer", now - 10 } }
L:ReadInbox()
L:ReadInbox()
assert(count("buy") == 2)
-- one collected, then a third identical purchase 100 s after the second
inbox = { { "buyer", now - 10 } }
L:ReadInbox()
assert(count("buy") == 2, "a collected mail made the other look new")
now = now + 100
inbox = { { "buyer", now - 10 }, { "buyer", now - 110 } }
L:ReadInbox()
assert(count("buy") == 3, "the third identical purchase was never booked")
assert(L:Summary(0).holdingUnits == 60)

-- A record saved before each mail kept its own time matches by count, as before
d.entries = { { t = now - 50, k = "buy", i = "Copper Ore", q = 20, g = 20000, f = 0, v = 2 } }
d.seen = { ["buyer|Copper Ore|20000|0|20"] = { { t = now - 50, n = 1 } } }
inbox = { { "buyer", now - 50 } }
L:ReadInbox()
assert(count("buy") == 1, "an older record's mail was counted again")
print("ok")
