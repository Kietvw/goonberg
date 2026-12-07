-- The "used it yourself" check, held off in combat, tried again every 2 seconds all
-- fight long (reading your bags each time it ran after). Now it waits for the fight
-- to end and runs once. With nothing bought it has nothing to look for.
local events = {}
local realm = { items = {} }
local now = 1000
local inCombat = false
local bag = nil
local debounced = {}
local reads = 0
local fi = { db = {}, settings = {}, Print = function() end }
function fi:Market() return realm end
function fi:Realm() return realm end
function fi:Me() return "Tester" end
function fi:ItemName(id) return "Item " .. id end
function fi:ItemLink() return nil end
function fi.LastBag() return 0 end
function fi:Debounce(key, _, fn) debounced[#debounced + 1] = { key = key, fn = fn } end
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
InCombatLockdown = function() return inCombat end
C_Container = {
  GetContainerNumSlots = function(b) return b == 0 and 1 or 0 end,
  GetContainerItemInfo = function() reads = reads + 1; return bag end,
}
GetInventoryItemID = function() return nil end
GetInventoryItemLink = function() return nil end
-- luacheck: pop
assert(loadfile("Ledger.lua"))("GT", fi)
local L = fi.Ledger
local d = L:Data()
local LINK = "|cffffffff|Hitem:118::::::::|h[Minor Healing Potion]|h|r"

-- nothing bought: no copy of your bags is kept (it would be stale when you buy)
L.carried = { bag = {}, worn = {}, ids = {} }
L:CheckUsed()
assert(L.carried == nil and reads == 0)

d.entries = { { t = 100, k = "buy", i = "Minor Healing Potion", q = 5, g = 500, f = 0, v = 2 } }
fi:Fire("FI_LEDGER_CHANGED")
bag = { itemID = 118, stackCount = 5, hyperlink = LINK }
L:CheckUsed()
assert(L.carried and L.carried.bag["Minor Healing Potion"] == 5)

-- drink two in a fight
inCombat = true
bag = { itemID = 118, stackCount = 3, hyperlink = LINK }
debounced, reads = {}, 0
L:CheckUsed()
assert(#debounced == 0, "the check was set to run again in the fight")
assert(reads == 0)
L:CheckUsed() -- (another bag change in the fight)
assert(#debounced == 0)
-- the fight ends: one check
inCombat = false
fi:Fire("PLAYER_REGEN_ENABLED")
assert(#debounced == 1 and debounced[1].key == "ledgerUse")
debounced[1].fn()
assert(L:Summary(0).usedUnits == 2, "the potions drunk in the fight weren't counted as used")
-- (and once only)
debounced = {}
fi:Fire("PLAYER_REGEN_ENABLED")
assert(#debounced == 0)
print("ok")
