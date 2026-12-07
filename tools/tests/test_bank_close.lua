-- Something put in the bank less than half a second before closing it was never in the
-- bank's saved copy (that copy is taken half a second after a change, and only while
-- the bank is open), so the check 3 seconds later wrote it off.
local events = {}
local realm = { items = {}, bank = {} }
local now = 1000
local ORE = "Thorium Ore"
local LINK = "|cffffffff|Hitem:10620::::::::|h[" .. ORE .. "]|h|r"
local bag, bankSlot, bankReadable = nil, nil, true
local fi = { db = {}, settings = {}, Print = function() end, Coins = tostring, Number = tostring }
function fi:Market() return realm end
function fi:Realm() return realm end
function fi:Me() return "Tester" end
function fi:ItemName(id) if id == 10620 then return ORE end return "Item " .. id, true end
function fi:ItemLink() return nil end
function fi.LastBag() return 0 end
function fi:Debounce() end -- (never comes round: you closed it first)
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
-- luacheck: push ignore 111 121 122
time = function() return now end
GetTime = function() return now end
C_Timer = { After = function(_, fn) fn() end }
C_Container = {
  GetContainerNumSlots = function(b)
    if b == 0 then return 1 end
    return (b == -1 and bankReadable) and 1 or 0
  end,
  GetContainerItemInfo = function(b)
    if b == 0 then return bag end
    return bankSlot
  end,
}
GetInventoryItemID = function() return nil end
GetInventoryItemLink = function() return nil end
GetInboxNumItems = function() return 0, 0 end
GetInboxHeaderInfo = function() end
GetInboxItem = function() end
-- luacheck: pop

assert(loadfile("Ledger.lua"))("GT", fi)
local L = fi.Ledger
local d = L:Data()
d.entries = { { t = 100, k = "buy", i = ORE, q = 20, g = 2000, f = 0, v = 2 } }
L:SnapshotMail(true)
local ore = { itemID = 10620, stackCount = 20, hyperlink = LINK }

local function visit(depositIt, readableAtClose)
  fi:Fire("BANKFRAME_OPENED")
  if depositIt then
    bag, bankSlot = nil, ore
    fi:Fire("PLAYERBANKSLOTS_CHANGED")
    fi:Fire("BAG_UPDATE_DELAYED")
  end
  bankReadable = readableAtClose
  fi:Fire("BANKFRAME_CLOSED")
  bankReadable = true
  now = now + 3
end

-- the ore in your bags, then put in the bank just before closing it
bag = ore
visit(true, true)
-- (no copy is taken as it closes, even if the slots still read: a closed bank can say
-- how many slots it has while each reads empty. The old copy is marked out of date.)
assert(realm.bank.Tester.names[ORE] == nil and realm.bank.Tester.changed, "a copy was taken as the bank closed")
do
  local added, why = L:Reconcile()
  assert(added == nil and why == "your bank changed as it closed: open it once more", tostring(why))
end
assert(L:Summary(0).written == 0, "ore put in the bank as it closed was written off")
visit(false, true)
assert(realm.bank.Tester.names[ORE] == 20 and not realm.bank.Tester.changed)
assert(L:Reconcile() == 0)
assert(L:Summary(0).written == 0)

-- the same, but the bank's slots can no longer be read when it closes: the copy (from
-- before the deposit) is kept, marked out of date, and nothing is written off by it
bankSlot, bag = nil, ore
visit(false, true)
assert(realm.bank.Tester.names[ORE] == nil)
visit(true, false)
assert(realm.bank.Tester.names[ORE] == nil, "an empty copy was saved over the last good one")
local added, why = L:Reconcile()
assert(added == nil and why == "your bank changed as it closed: open it once more", tostring(why))
assert(L:Summary(0).written == 0, "ore put in the bank as it closed was written off")

-- open it once more: the copy is right, and the check runs again
visit(false, true)
assert(realm.bank.Tester.names[ORE] == 20 and not realm.bank.Tester.changed)
assert(L:Reconcile() == 0)

-- and a real loss is still written off
bankSlot = { itemID = 10620, stackCount = 5, hyperlink = LINK }
visit(false, true)
assert(L:Reconcile() == 1)
assert(L:Summary(0).written == 1500, ("written off %s"):format(L:Summary(0).written))
print("ok")
