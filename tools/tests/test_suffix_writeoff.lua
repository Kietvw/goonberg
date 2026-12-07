-- Gear with a random suffix ("Ivycloth Gloves of the Owl") is named so on its AH mail
-- and in its link, but the game's item info calls it "Ivycloth Gloves". The P&L counted
-- what you hold by the latter and wrote the gloves off while they were in your bags.
local events = {}
local realm = { items = {}, bank = {} }
local now = 1000
local ID, PLAIN, OWL = 9001, "Ivycloth Gloves", "Ivycloth Gloves of the Owl"
local LINK = "|cff1eff00|Hitem:" .. ID .. "::::::766:::::|h[" .. OWL .. "]|h|r"
local bag, worn, bankSlot = nil, {}, nil
local fi = { db = {}, settings = {}, Print = function() end, Coins = tostring, Number = tostring }
function fi:Market() return realm end
function fi:Realm() return realm end
function fi:Me() return "Tester" end
function fi:ItemName(id) if id == ID then return PLAIN end return "Item " .. id, true end
function fi:ItemLink() return nil end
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
-- luacheck: push ignore 111 121 122
time = function() return now end
GetTime = function() return now end
C_Timer = { After = function() end }
C_Container = {
  GetContainerNumSlots = function(b) if b == 0 then return 1 end return (b == -1 and bankSlot) and 1 or 0 end,
  GetContainerItemInfo = function(b)
    if b == 0 then return bag end
    return bankSlot
  end,
}
GetInventoryItemID = function(_, slot) return worn[slot] and ID or nil end
GetInventoryItemLink = function(_, slot) return worn[slot] and LINK or nil end
GetInboxNumItems = function() return 0, 0 end
GetInboxHeaderInfo = function() end
GetInboxItem = function() end
-- luacheck: pop

assert(loadfile("Ledger.lua"))("GT", fi)
assert(loadfile("Auctions.lua"))("GT", fi)
local L, A = fi.Ledger, fi.Auctions
local d = L:Data()
d.entries = { { t = 100, k = "buy", i = OWL, q = 1, g = 989, f = 0, v = 2 } }
realm.bank.Tester = { t = 50, items = {} }
L:SnapshotMail(true)

-- in your bags
bag = { itemID = ID, stackCount = 1, hyperlink = LINK }
assert(L:Reconcile() == 0, "gloves in your bags were written off")
assert(L:Summary(0).open[OWL] == 1)

-- sold later: a flip of +1861, nothing farmed
d.entries[#d.entries + 1] = { t = 200, k = "sale", i = OWL, q = 1, g = 3000, f = 150, v = 2 }
fi:Fire("FI_LEDGER_CHANGED")
local s = L:Summary(0)
assert(s.net == 1861 and s.farmed == 0, ("flipping %s, farming %s"):format(s.net, s.farmed))
table.remove(d.entries)
fi:Fire("FI_LEDGER_CHANGED")

-- in the bank: its copy keeps each thing's name from its link
bag = nil
L.bankOpen = true
bankSlot = { itemID = ID, stackCount = 1, hyperlink = LINK }
L:SnapshotBank()
L.bankOpen = false
bankSlot = nil
assert(realm.bank.Tester.names[OWL] == 1 and realm.bank.Tester.items[ID] == 1)
assert(L:Reconcile() == 0, "gloves in your bank were written off")

-- up on the AH (the modern owner list: the auction's own link has the whole name)
realm.bank.Tester = { t = 60, items = {} }
fi.ahOpen = true
-- luacheck: ignore 122
C_AuctionHouse = { GetOwnedAuctions = function()
  return { { auctionID = 7, itemKey = { itemID = ID }, itemLink = LINK, quantity = 1, buyoutAmount = 5000, status = 0, timeLeftSeconds = 7200 } }
end }
A:Read()
local list = A:Data().lists.home
assert(list and list[1] and list[1].n == OWL, "the auction wasn't named as its link names it")
assert(L:Reconcile() == 0, "gloves up on the AH were written off")
-- and the game's sale notice, which names the whole name, finds it
A:OnSold(OWL)
assert(list[1].sold, "the sale notice didn't find the auction")

-- worn: putting them on counts as using them, not a loss
d.entries = { { t = 300, k = "buy", i = OWL, q = 1, g = 989, f = 0, v = 2 } }
A:Data().lists.home = {}
A:Data().incoming = {}
fi:Fire("FI_LEDGER_CHANGED")
bag = { itemID = ID, stackCount = 1, hyperlink = LINK }
L.carried = L:Carried()
bag, worn[10] = nil, true
now = 400
L:CheckUsed()
s = L:Summary(0)
assert(s.usedUnits == 1 and s.written == 0, "equipping the gloves wasn't counted as using them")
print("ok")
