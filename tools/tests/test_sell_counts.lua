-- The Quick sell panel counts what you have of every preset in one pass over the bags:
-- the same numbers as looking for each item on its own (locked slots, a stack being
-- posted, left out).
-- From the repo root: lua5.1 tools/tests/test_sell_counts.lua
local fi = {}
function fi:On() end
function fi.LastBag() return 4 end
math.randomseed(3)
local bags, reads = {}, 0
for bag = 0, 4 do
  bags[bag] = {}
  for slot = 1, 20 do
    if math.random() < 0.7 then
      bags[bag][slot] = { itemID = 2589 + math.random(0, 6), stackCount = math.random(1, 20), isLocked = math.random() < 0.15 }
    end
  end
end
C_Container = {
  GetContainerNumSlots = function(bag) return bags[bag] and 20 or 0 end,
  GetContainerItemInfo = function(bag, slot) reads = reads + 1; return bags[bag][slot] end,
}
assert(loadfile("Sell.lua"))("GoonbergTerminal", fi)
local S = fi.Sell

reads = 0
local counts = S.Counts()
assert(reads == 100, "one pass: " .. reads .. " slots read")
for id = 2580, 2600 do
  local _, total = S.Find(id)
  assert((counts[id] or 0) == total, ("item %d: %s, one by one %d"):format(id, tostring(counts[id]), total))
end
-- a locked stack isn't counted; an empty bag counts nothing
bags[0][1] = { itemID = 99, stackCount = 5, isLocked = true }
assert(S.Counts()[99] == nil and select(2, S.Find(99)) == 0)
for bag = 0, 4 do bags[bag] = {} end
assert(next(S.Counts()) == nil)

-- the panel: one pass for all its rows
local nPresets = 6
local sorted = {}
for i = 1, nPresets do sorted[i] = { id = 2589 + i, name = "Item " .. i, p = { price = 100, qty = 5, dur = 2 } } end
function S:Sorted() return sorted end
reads = 0
local calls = {}
local function stub()
  return setmetatable({}, { __index = function(t, k)
    return function(self, v)
      calls[#calls + 1] = { k, v }
      if k == "IsShown" then return false end
      if k:find("^Create") then return stub() end
      if k:find("^Get") then return 0 end
    end
  end })
end
CreateFrame = stub
AuctionHouseFrame = { IsShown = function() return true end, GetLeft = function() return 500 end, GetEffectiveScale = function() return 1 end }
fi.ahOpen, fi.settings = true, {}
fi.Widgets = { Box = function() local f = stub(); f.rows = {}; return f end, Text = stub, Button = stub, RowHover = function() end }
fi.colors = setmetatable({}, { __index = function() return { 1, 1, 1 } end })
fi.BankValue = { AltMovable = function() end }
fi.Tr, fi.Money, fi.Number = function(s) return s end, tostring, tostring
function fi:ItemIcon() return 1 end
bags[1][3] = { itemID = 2591, stackCount = 7, isLocked = false }
assert(loadfile("UI/SellPresets.lua"))("GoonbergTerminal", fi)
fi.SellPanel:Update()
assert(reads == 100, "the panel read " .. reads .. " slots for " .. nPresets .. " presets")
local haveTexts = {}
for _, c in ipairs(calls) do if c[1] == "SetText" and type(c[2]) == "string" and (c[2]:find("^have ") or c[2] == "none") then haveTexts[#haveTexts + 1] = c[2] end end
assert(#haveTexts == nPresets and haveTexts[2] == "have 7" and haveTexts[1] == "none", table.concat(haveTexts, ","))

print("ok")
