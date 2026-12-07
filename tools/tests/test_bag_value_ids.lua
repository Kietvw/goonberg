-- What your bags are worth priced every stack on its own: 20 stacks of the same herb
-- looked its price up 20 times. Each item is priced once now; the total is the same.
local realm = { items = {} }
local priced = 0
local prices = { [765] = 12, [2589] = 7, [118] = 0 }
local fi = { db = {}, settings = {}, Print = function() end }
function fi:Market() return realm end
function fi:Realm() return realm end
function fi:Me() return "Tester" end
function fi.LastBag() return 1 end
function fi:Debounce() end
function fi:On() end
function fi:Fire() end
function fi:ValuePrice(id) priced = priced + 1; return prices[id] end
-- luacheck: push ignore 111 121 122
time = function() return 1000 end
C_Timer = { After = function() end }
local bags = {
  [0] = { { itemID = 765, stackCount = 20 }, { itemID = 765, stackCount = 20 }, { itemID = 2589, stackCount = 5 },
    { itemID = 999, stackCount = 1 }, false },
  [1] = { { itemID = 765, stackCount = 3 }, { itemID = 2589, stackCount = 1, isBound = true }, { itemID = 118, stackCount = 2 } },
}
C_Container = {
  GetContainerNumSlots = function(b) return #bags[b] end,
  GetContainerItemInfo = function(b, s) return bags[b][s] or nil end,
}
-- luacheck: pop
assert(loadfile("Ledger.lua"))("GT", fi)
local v = fi.Ledger:BagValue()
assert(v == 43 * 12 + 5 * 7, ("bags worth %s"):format(v))
assert(priced == 4, ("priced %d times for 4 items"):format(priced))
print("ok")
