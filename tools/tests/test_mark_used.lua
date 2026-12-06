-- Marking open positions as used yourself, undoing manual uses, RepairDisenchants
-- leaving manual/worn entries alone, and recording gear equipped while a window is open.
local events, timers = {}, {}
local realm = { items = {} }
local now = 1000
local wornSlots = {}
local itemByID = {
  [1001] = { name = "Nightblade", classID = 2 },
  [1002] = { name = "Lionheart Helm", classID = 4 },
  [1003] = { name = "Elixir of Agility", classID = 0 },
}
local idByName = {
  ["Nightblade"] = 1001,
  ["Lionheart Helm"] = 1002,
  ["Elixir of Agility"] = 1003,
}

local fi = { db = {}, settings = {}, Print = function() end }
function fi:Realm() return realm end
function fi:Market() return realm end
function fi:Me() return "Tester" end
function fi.LastBag() return 0 end
function fi:CutRate() return 0.05 end
function fi:ItemName(id)
  local x = itemByID[id]
  if x then return x.name end
  return "Item " .. tostring(id), true
end
function fi:ItemIDFromLink(link)
  local id = link and link:match("item:(%d+)")
  return id and tonumber(id)
end
function fi:Price() return nil end
function fi:ValuePrice() return nil end
function fi.GetItemInfo(key)
  local id = type(key) == "number" and key or idByName[key]
  local x = id and itemByID[id]
  if x then return x.name, "|Hitem:" .. id .. "|h[" .. x.name .. "]|h" end
end
function fi.GetItemInfoInstant(key)
  local id = type(key) == "number" and key or idByName[key]
  local x = id and itemByID[id]
  if x then return id, nil, nil, nil, nil, x.classID end
end
function fi:Debounce() end
function fi:On(ev, fn)
  events[ev] = events[ev] or {}
  table.insert(events[ev], fn)
end
function fi:Fire(ev, ...)
  for _, fn in ipairs(events[ev] or {}) do fn(ev, ...) end
end

time = function() return now end
C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
C_Container = { GetContainerNumSlots = function() return 0 end, GetContainerItemInfo = function() end }
GetInventoryItemID = function(_, slot) return wornSlots[slot] and wornSlots[slot].id or nil end
GetInventoryItemLink = function(_, slot) return wornSlots[slot] and wornSlots[slot].link or nil end
IsPlayerSpell = function(id) return id == 13262 end
GetInboxNumItems = function() return 0, 0 end
GetInboxInvoiceInfo = function() end
GetInboxHeaderInfo = function() end
GetInboxItem = function() end

local function runTimers()
  local list = timers
  timers = {}
  for _, fn in ipairs(list) do fn() end
end

assert(loadfile("Ledger.lua"))("GT", fi)
local L = fi.Ledger
local d = L:Data()

-- 1. Mark part of a stack, then the rest by link text; check open, used and realized totals
d.entries[#d.entries + 1] = { t = 100, k = "buy", i = "Elixir of Agility", q = 5, g = 50000, f = 0, v = 2 }
fi:Fire("FI_LEDGER_CHANGED")

now = 200
local ok, matched, qty = L:MarkUsed("  elixir of agility ", 2)
assert(ok == true and matched == "Elixir of Agility" and qty == 2, "marked 2 by case-insensitive trimmed name")

local s = L:Summary(0)
assert(s.open["Elixir of Agility"] == 3, "3 units remain open")
assert(s.used == 20000 and s.usedUnits == 2, "20000c marked as used")
assert(s.net == 0 and s.spent == 0 and s.written == 0, "used units are not a loss")

now = 210
local link = "|cff1eff00|Hitem:1003::::::::60:::::::|h[Elixir of Agility]|h|r"
ok, matched, qty = L:MarkUsed(link)
assert(ok == true and matched == "Elixir of Agility" and qty == 3, "marked remaining 3 by item link")

s = L:Summary(0)
assert((s.open["Elixir of Agility"] or 0) == 0, "no open units remain")
assert(s.holding == 0 and s.holdingUnits == 0, "nothing still held")
assert(s.used == 50000 and s.usedUnits == 5, "all 50000c recorded as used")
assert(s.net == 0 and s.spent == 0 and s.written == 0, "nothing counted as a loss")

local pos = L:Positions(0)
assert(#pos == 1 and pos[1].status == "closed" and pos[1].usedCost == 50000 and pos[1].proceeds == 0 and pos[1].soldCost == 0 and pos[1].realized == 0,
  "position closed only by use with zero realized loss")

local okNone, whyNone = L:MarkUsed("Elixir of Agility")
assert(okNone == false and whyNone == "No open position for Elixir of Agility.", "refuses when no open units remain")

-- 2. Undo reopens it; undo refuses non-manual entries
local manualEntry = d.entries[#d.entries]
assert(manualEntry.k == "use" and manualEntry.manual == true, "last entry is manual use")
assert(L:UndoUsed(manualEntry) == true, "undo removes manual use entry")
assert(L:UndoUsed(manualEntry) == false, "undo returns false if already removed")

s = L:Summary(0)
assert(s.open["Elixir of Agility"] == 3, "undo reopens the 3 units")
assert(s.used == 20000 and s.usedUnits == 2, "used total drops back to 20000c")

-- Clamping qty larger than open units
ok, matched, qty = L:MarkUsed(link, 10)
assert(ok == true and matched == "Elixir of Agility" and qty == 3, "qty clamped to remaining open units")

local autoUse = { t = 250, k = "use", i = "Elixir of Agility", q = 1 }
local wornUse = { t = 255, k = "use", i = "Elixir of Agility", q = 1, worn = true }
d.entries[#d.entries + 1] = autoUse
d.entries[#d.entries + 1] = wornUse
assert(L:UndoUsed(autoUse) == false, "undo refuses non-manual use entry")
assert(L:UndoUsed(wornUse) == false, "undo refuses worn use entry")
assert(L:UndoUsed(d.entries[1]) == false, "undo refuses buy entry")

-- 3. RepairDisenchants leaves manual and worn entries on armor alone
d.entries = {}
d.deRepaired = nil
d.entries[#d.entries + 1] = { t = 300, k = "buy", i = "Lionheart Helm", q = 3, g = 300000, f = 0, v = 2 }
fi:Fire("FI_LEDGER_CHANGED")
now = 305
assert(L:MarkUsed("Lionheart Helm", 1) == true)
local manualHelm = d.entries[#d.entries]
local legacyHelm = { t = 310, k = "use", i = "Lionheart Helm", q = 1 }
local wornHelm = { t = 315, k = "use", i = "Lionheart Helm", q = 1, worn = true }
d.entries[#d.entries + 1] = legacyHelm
d.entries[#d.entries + 1] = wornHelm

local fixed = L:RepairDisenchants()
assert(fixed == 1, "RepairDisenchants converts only the legacy auto-use entry")
assert(manualHelm.k == "use" and manualHelm.manual == true, "manual entry on armor left alone")
assert(wornHelm.k == "use" and wornHelm.worn == true, "worn entry on armor left alone")
assert(legacyHelm.k == "gone" and legacyHelm.wasUse == true, "legacy auto-use on armor converted to gone")

-- 4. Equipping a bought item while the mailbox is open is recorded on close
d.entries = {}
wornSlots = {}
timers = {}
d.entries[#d.entries + 1] = { t = 400, k = "buy", i = "Nightblade", q = 1, g = 100000, f = 0, v = 2 }
fi:Fire("FI_LEDGER_CHANGED")

now = 410
fi:Fire("MAIL_SHOW")
wornSlots[16] = { id = 1001, link = "|Hitem:1001|h[Nightblade]|h" }
now = 420
fi:Fire("MAIL_CLOSED")
runTimers()

assert(#d.entries == 2, "equip during mailbox recorded on close")
assert(d.entries[2].k == "use" and d.entries[2].i == "Nightblade" and d.entries[2].q == 1 and d.entries[2].worn == true,
  "recorded as worn use entry")
s = L:Summary(0)
assert((s.open["Nightblade"] or 0) == 0 and s.used == 100000 and s.net == 0 and s.written == 0,
  "equipped item leaves open positions with no loss")

-- 5. Already wearing one copy and buying a second to flip records nothing
d.entries = {}
wornSlots = { [1] = { id = 1002, link = "|Hitem:1002|h[Lionheart Helm]|h" } }
timers = {}
d.entries[#d.entries + 1] = { t = 500, k = "buy", i = "Lionheart Helm", q = 1, g = 200000, f = 0, v = 2 }
fi:Fire("FI_LEDGER_CHANGED")

now = 510
fi:Fire("MAIL_SHOW")
now = 520
fi:Fire("MAIL_CLOSED")
runTimers()

assert(#d.entries == 1, "already wearing one copy records nothing")
assert(L:Summary(0).open["Lionheart Helm"] == 1, "second copy stays an open position")
