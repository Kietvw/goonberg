-- Things bought on the AH and mailed to another of your own characters are a transfer,
-- not a loss. A bank alt bought 700g of goods and mailed them to the main: the alt's
-- P&L wrote them off (-700g of Flipping) and the main's sale was all "Farming". Now the
-- units, with what they cost, move from the sender's ledger to the recipient's.
local events = {}
local realm = { items = {}, bank = {}, wealth = {} }
local now = 100000
local me = "Banky Alt"
local ORE_ID, ORE = 2770, "Copper Ore"
local ORE_LINK = "|cffffffff|Hitem:2770::::::::|h[Copper Ore]|h|r"
local GLOVE_ID, PLAIN, OWL = 9001, "Ivycloth Gloves", "Ivycloth Gloves of the Owl"
local GLOVE_LINK = "|cff1eff00|Hitem:9001::::::766:::::|h[" .. OWL .. "]|h|r"
local bag = {}
local fi = { db = {}, settings = {}, Print = function() end, Coins = tostring, Number = tostring }
function fi:Market() return realm end
function fi:Realm() return realm end
function fi:Me() return me end
function fi:ItemName(id)
  if id == ORE_ID then return ORE end
  if id == GLOVE_ID then return PLAIN end
  return "Item " .. tostring(id), true
end
function fi.LastBag() return 0 end
function fi:Debounce() end
function fi:CutRate() return 0.05 end
function fi:Price() return nil end
function fi:ValuePrice() return nil end
function fi.GetItemInfo() return nil end
function fi:ItemIDFromLink() return nil end
function fi:On(event, fn)
  events[event] = events[event] or {}
  table.insert(events[event], fn)
end
function fi:Fire(event, ...)
  for _, fn in ipairs(events[event] or {}) do fn(event, ...) end
end
local hooks, slots = {}, {}
-- luacheck: push ignore 111 121 122
time = function() return now end
GetTime = function() return now end
C_Timer = { After = function(_, fn) fn() end }
C_Container = {
  GetContainerNumSlots = function(b) return b == 0 and 4 or 0 end,
  GetContainerItemInfo = function(b, s) if b == 0 then return bag[s] end end,
}
GetInventoryItemID = function() return nil end
GetInboxNumItems = function() return 0, 0 end
GetInboxHeaderInfo = function() end
GetInboxItem = function() end
SendMail = function() end
hooksecurefunc = function(name, fn) hooks[name] = fn end
-- this client: name, itemID, texture, count, quality
GetSendMailItem = function(i)
  local s = slots[i]
  if s then return s.name, s.id, 134400, s.q, 1 end
end
GetSendMailItemLink = function(i) return slots[i] and slots[i].link end
-- luacheck: pop

assert(loadfile("Ledger.lua"))("GT", fi)
local L = fi.Ledger
assert(hooks.SendMail, "SendMail isn't hooked")

-- your characters: the ones Goonberg keeps anything for
local function reset(chars)
  realm.ledger, realm.bank, realm.wealth, realm.auctions = nil, {}, {}, nil
  for _, who in ipairs(chars) do realm.wealth[who] = { t = 1 } end
  L.sending, L.boughtSet, bag, me = {}, nil, {}, "Banky Alt"
  fi:Fire("FI_LEDGER_CHANGED")
end
local function buy(name, q, g, deal)
  local d = L:Data()
  d.entries[#d.entries + 1] = { t = now - 500, k = "buy", i = name, q = q, g = g, f = 0, v = 2, deal = deal }
  fi:Fire("FI_LEDGER_CHANGED")
end
-- pressing Send: the hook sees the slots as they are, then the game empties them
local function send(to, items)
  slots = items
  SendMail(to, "goods", "")
  hooks.SendMail(to, "goods", "")
  slots = {}
end
local function ore(q) return { name = ORE, id = ORE_ID, q = q, link = ORE_LINK } end
local function count(who, kind)
  local n = 0
  for _, e in ipairs(L:Data(who).entries) do if e.k == kind then n = n + 1 end end
  return n
end

-- 1. The bank alt buys 20 Copper Ore for 2g and mails all of it to Main
reset({ "Banky Alt", "Main" })
buy(ORE, 20, 20000)
send("Main", { ore(20) })
-- (nothing written off while the game hasn't answered)
realm.bank[me] = { t = now, items = {} }
L:SnapshotMail(true)
local added, why = L:Reconcile()
assert(added == nil and why, "reconciled while a send was waiting")
assert(count(nil, "sent") == 0, "booked before the mail went")
fi:Fire("MAIL_SEND_SUCCESS")
local s = L:Summary(0)
assert(s.written == 0 and s.spent == 0 and s.net == 0, ("alt: written %s spent %s net %s"):format(s.written, s.spent, s.net))
assert(s.holding == 0 and s.holdingUnits == 0, "the alt still holds what it mailed")
assert(s.sent == 20000 and s.sentUnits == 20 and s.sends == 1, "the alt's sent total")
assert(s.used == 0 and s.income == 0 and s.fees == 0)
-- the mailbox closes: nothing to write off
now = now + 10
L:SnapshotMail(true)
assert(L:Reconcile() == 0, "the alt wrote off what it mailed to Main")
assert(L:Summary(0).written == 0)
-- Main holds the 20, at what the alt paid
local m = L:Summary(0, "Main")
assert(m.open[ORE] == 20 and m.holding == 20000, ("Main holds %s for %s"):format(tostring(m.open[ORE]), m.holding))
assert(m.spent == 0 and m.buys == 0 and m.net == 0, "a transfer moved gold on Main")
-- Main sells the 20 for 4g (5% cut): a flip against 2g, not farming
me = "Main"
local d = L:Data()
d.entries[#d.entries + 1] = { t = now + 100, k = "sale", i = ORE, q = 20, g = 40000, f = 2000, v = 2 }
fi:Fire("FI_LEDGER_CHANGED")
m = L:Summary(0)
assert(m.net == 40000 - 2000 - 20000 and m.farmed == 0, ("Main: flipping %s farming %s"):format(m.net, m.farmed))
assert(m.roi and math.abs(m.roi - 90) < 1e-9, "Main's ROI")
-- Positions: the alt's closed by the mail, Main's from it
local pos = L:Positions(0, "Banky Alt")
assert(#pos == 1 and pos[1].status == "closed" and pos[1].sentCost == 20000 and pos[1].realized == 0)
pos = L:Positions(0, "Main")
assert(#pos == 1 and pos[1].cost == 20000 and pos[1].from == "Banky Alt" and pos[1].realized == 18000 and pos[1].status == "closed")

-- 2. Partly: 5 of 20 go; 15 stay open on the alt, 5 on Main at 50s
reset({ "Banky Alt", "Main" })
buy(ORE, 20, 20000)
send("Main", { ore(5) })
fi:Fire("MAIL_SEND_SUCCESS")
assert(L:Summary(0).open[ORE] == 15 and L:Summary(0).holding == 15000)
m = L:Summary(0, "Main")
assert(m.open[ORE] == 5 and m.holding == 5000, "Main's 5")
-- Main's open units are watched there (used yourself, vendor) like bought ones
me = "Main"
assert(L:Bought()[ORE] and L:OpenCounts()[ORE] == 5)

-- 3. 30 mailed with 20 bought (10 farmed): 20 move
reset({ "Banky Alt", "Main" })
buy(ORE, 20, 20000)
send("Main", { ore(30) })
fi:Fire("MAIL_SEND_SUCCESS")
assert(L:Data().entries[2].q == 20 and L:Summary(0).open[ORE] == nil)
assert(L:Summary(0, "Main").open[ORE] == 20 and L:Data("Main").entries[1].q == 20)

-- 4. Not yours, or a first name two of yours share: nothing recorded
reset({ "Banky Alt", "Yoit Bert", "Yoit Smith" })
buy(ORE, 20, 20000)
send("Stranger", { ore(20) })
fi:Fire("MAIL_SEND_SUCCESS")
send("Yoit", { ore(20) })
fi:Fire("MAIL_SEND_SUCCESS")
assert(count(nil, "sent") == 0 and L:Summary(0).open[ORE] == 20, "recorded a mail to someone else")
assert(L:OwnRecipient("Yoit") == nil and L:OwnRecipient("Yoit Bert") == "Yoit Bert")
-- never yourself
assert(L:OwnRecipient("Banky Alt") == nil and L:OwnRecipient("Banky") == nil)

-- 5. The name as typed: first name when only one of yours has it, the whole name,
-- a "-Realm" on the end, any case, spaces around
reset({ "Banky Alt", "Main Guy", "Yoit Bert", "Yoit Smith" })
assert(L:OwnRecipient("Main") == "Main Guy")
assert(L:OwnRecipient("Main Guy") == "Main Guy")
assert(L:OwnRecipient("main guy-Some Realm ") == "Main Guy")
assert(L:OwnRecipient("  MAIN-SomeRealm") == "Main Guy")
assert(L:OwnRecipient("Yoit smith") == "Yoit Smith")
assert(L:OwnRecipient("Mai") == nil and L:OwnRecipient("") == nil and L:OwnRecipient(nil) == nil)
-- characters known only by their bank, auctions or ledger count too
realm.bank["Banky Alt"] = { t = 1, items = {} }
realm.auctions = { ["Posty Mc"] = { lists = {} } }
assert(L:OwnRecipient("posty") == "Posty Mc")
buy(ORE, 20, 20000)
send("main", { ore(20) })
fi:Fire("MAIL_SEND_SUCCESS")
assert(L:Summary(0, "Main Guy").open[ORE] == 20, "a first-name mail didn't arrive")

-- 6. A failed send records nothing; two sends then two answers: each its own, in order
reset({ "Banky Alt", "Main", "Other" })
buy(ORE, 20, 20000)
send("Main", { ore(5) })
fi:Fire("MAIL_FAILED")
assert(count(nil, "sent") == 0 and #L.sending == 0, "a failed mail was booked")
send("Main", { ore(3) })
send("Other", { ore(4) })
fi:Fire("MAIL_SEND_SUCCESS")
fi:Fire("MAIL_SEND_SUCCESS")
d = L:Data()
assert(d.entries[2].k == "sent" and d.entries[2].to == "Main" and d.entries[2].q == 3)
assert(d.entries[3].k == "sent" and d.entries[3].to == "Other" and d.entries[3].q == 4)
assert(L:Summary(0, "Main").open[ORE] == 3 and L:Summary(0, "Other").open[ORE] == 4)
assert(L:Summary(0).open[ORE] == 13)
-- a send without attachments (or to someone else) still takes its own answer
send("Stranger", { ore(1) })
send("Main", { ore(2) })
fi:Fire("MAIL_SEND_SUCCESS")
fi:Fire("MAIL_SEND_SUCCESS")
assert(L:Summary(0, "Main").open[ORE] == 5 and L:Summary(0).open[ORE] == 11)

-- 7. The recipient doesn't write off what's on its way
reset({ "Banky Alt", "Main" })
buy(ORE, 20, 20000)
local sentAt = now
send("Main", { ore(20) })
fi:Fire("MAIL_SEND_SUCCESS")
me = "Main"
realm.bank.Main = { t = now, items = {} }
d = L:Data()
-- the mailbox copy is from before the send: on its way
d.mailbox = { t = sentAt - 10, items = {}, complete = true, returns = {} }
assert(L:Reconcile() == 0, "Main wrote off what was on its way")
-- read since, less than an hour after: maybe not there yet (another account)
d.mailbox = { t = sentAt + 600, items = {}, complete = true, returns = {} }
now = sentAt + 700
assert(L:Reconcile() == 0, "Main wrote off mail that can take an hour")
-- collected and in the bags
bag[1] = { itemID = ORE_ID, stackCount = 20, hyperlink = ORE_LINK }
d.mailbox = { t = sentAt + 4000, items = {}, complete = true, returns = {} }
now = sentAt + 4100
assert(L:Reconcile() == 0, "Main wrote off ore in its bags")
-- read an hour after the send, and the ore is nowhere: written off
bag[1] = nil
assert(L:Reconcile() == 1 and L:Summary(0).written == 20000, "ore that's nowhere wasn't written off")

-- the sender's bags: mailing them isn't "used yourself"
reset({ "Banky Alt", "Main" })
buy(ORE, 20, 20000)
bag[1] = { itemID = ORE_ID, stackCount = 20, hyperlink = ORE_LINK }
L.carried = L:Carried()
fi:Fire("MAIL_SHOW")
bag[1] = nil
send("Main", { ore(20) })
fi:Fire("MAIL_SEND_SUCCESS")
fi:Fire("MAIL_CLOSED")
L:CheckUsed()
s = L:Summary(0)
assert(s.uses == 0 and s.written == 0 and s.sentUnits == 20, "mailed ore counted as used")

-- 8. Gear with a random suffix keeps its whole name; a Deals-tab buy keeps its mark
reset({ "Banky Alt", "Main" })
buy(OWL, 1, 989, true)
send("Main", { { name = PLAIN, id = GLOVE_ID, q = 1, link = GLOVE_LINK } })
fi:Fire("MAIL_SEND_SUCCESS")
local got = L:Data("Main").entries[1]
assert(got.k == "got" and got.i == OWL and got.q == 1 and got.c == 989 and got.from == "Banky Alt", tostring(got.i))
me = "Main"
d = L:Data()
d.entries[#d.entries + 1] = { t = now + 100, k = "sale", i = OWL, q = 1, g = 3000, f = 150, v = 2 }
fi:Fire("FI_LEDGER_CHANGED")
s = L:Summary(0)
assert(s.net == 1861 and s.farmed == 0 and s.dealSales == 1 and s.dealNet == 1861, "the gloves' flip on Main")

-- 9. Units from two purchases go at what each cost, oldest first
reset({ "Banky Alt", "Main" })
buy(ORE, 10, 1000)
buy(ORE, 10, 3000)
send("Main", { ore(15) })
fi:Fire("MAIL_SEND_SUCCESS")
m = L:Summary(0, "Main")
assert(m.holding == 1000 + 5 * 300 and L:Summary(0).holding == 5 * 300, "FIFO cost of the units mailed")

-- old saves: an older ledger has no "sent" or "got" and loads as before
reset({ "Banky Alt" })
local old = L:Data()
old.entries = { { t = 1, k = "buy", i = ORE, q = 4, g = 400, f = 0 }, { t = 2, k = "gone", i = ORE, q = 4, g = 0, f = 0, v = 3 } }
fi:Fire("FI_LEDGER_CHANGED")
s = L:Summary(0)
assert(s.written == 400 and s.sent == 0)
print("ok")
