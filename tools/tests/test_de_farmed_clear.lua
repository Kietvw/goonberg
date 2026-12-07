-- Disenchanting a farmed item (no units from the AH in it) left the disenchant pending:
-- the next bought item to leave your bags within seconds (a potion you drank) was then
-- logged as disenchanted into the farmed item's dust. Now nothing is left pending.
local events = {}
local realm = { items = {} }
local now = 1000
local bag = {}
local fi = { db = {}, settings = {}, Print = function() end }
function fi:Market() return realm end
function fi:Realm() return realm end
function fi:Me() return "Tester" end
function fi:ItemName(id) return ({ [118] = "Minor Healing Potion", [2000] = "Farmed Bracers", [10940] = "Strange Dust" })[id] end
function fi:ItemLink() return nil end
function fi.LastBag() return 0 end
function fi:Debounce() end
function fi:CutRate() return 0.05 end
function fi:Price() return nil end
function fi:ValuePrice() return nil end
function fi.GetItemInfo() return nil end
function fi:ItemIDFromLink() return nil end
function fi.SpellName(id) return id == 13262 and "Disenchant" or nil end
function fi.Readable() return true end
function fi:On(event, fn) events[event] = events[event] or {}; table.insert(events[event], fn) end
function fi:Fire(event, ...) for _, fn in ipairs(events[event] or {}) do fn(event, ...) end end
-- luacheck: push ignore 111 121 122
time = function() return now end
GetTime = function() return now end
C_Timer = { After = function() end }
C_Container = {
  GetContainerNumSlots = function(b) return b == 0 and #bag or 0 end,
  GetContainerItemInfo = function(_, slot) return bag[slot] end,
}
GetInventoryItemID = function() return nil end
GetInventoryItemLink = function() return nil end
-- luacheck: pop
assert(loadfile("Ledger.lua"))("GT", fi)
local L = fi.Ledger
local d = L:Data()
d.entries = { { t = 100, k = "buy", i = "Minor Healing Potion", q = 5, g = 500, f = 0, v = 2 } }
fi:Fire("FI_LEDGER_CHANGED")
bag = { { itemID = 118, stackCount = 5 }, { itemID = 2000, stackCount = 1 } }
L:CheckUsed()
assert(L.carried and L.carried.bag["Minor Healing Potion"] == 5)

-- disenchant the farmed bracers: the cast locks them
bag[2].isLocked = true
fi:Fire("UNIT_SPELLCAST_START", "player", nil, 13262)
fi:Fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, 13262)
assert(#d.entries == 1, "a farmed item's disenchant was logged")
bag = { { itemID = 118, stackCount = 5 }, { itemID = 10940, stackCount = 2 } }
fi:Fire("CHAT_MSG_LOOT", "You receive loot: |cffffffff|Hitem:10940::::::::|h[Strange Dust]|h|rx2.")
-- drink a potion moments later
now = now + 5
bag[1] = { itemID = 118, stackCount = 4 }
L:CheckUsed()
local last = d.entries[#d.entries]
assert(last.k == "use" and last.i == "Minor Healing Potion" and last.q == 1,
  "the potion drunk after disenchanting a farmed item was logged as " .. tostring(last.k))
for _, e in ipairs(d.entries) do assert(e.k ~= "de") end
print("ok")
