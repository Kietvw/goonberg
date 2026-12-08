-- Income > Trades: the tooltip said items were counted at their price when you traded,
-- but showed today's. Each trade now keeps its items' prices (new trades only).
local events = {}
local realm = { items = {} }
local price = { [2770] = 120, [2771] = 300 }
local fi = { db = {}, settings = {}, Tr = function(s) return s end, Coins = function(c) return tostring(c) .. "c" end,
  Ago = function() return "just now" end, Print = function() end }
function fi:Market() return realm end
function fi:Me() return "Tester" end
function fi:ValuePrice(id) return price[id] end
function fi:On(event, fn) events[event] = events[event] or {}; table.insert(events[event], fn) end
function fi:Fire(event, ...) for _, fn in ipairs(events[event] or {}) do fn(event, ...) end end
-- luacheck: push ignore 111 121 122
time = function() return 1700000000 end
date = os.date
UIParent = {}
CreateFrame = function()
  local f = {}
  return setmetatable(f, { __index = function() return function() return f end end })
end
-- luacheck: pop
assert(loadfile("Books.lua"))("GT", fi)
local B = fi.Books
-- 5 Copper Ore and 1 unknown item for 1g
B:RecordTrade({ who = "Bob Smith", give = 0, take = 10000, gave = { 2770, 5, 999, 1 }, got = {} })
local list = B:Data().trades
local t = list[#list]
assert(t.gaveP and t.gaveP[1] == 120 and t.gaveP[2] == 0, "a trade's item prices weren't kept")
assert(t.gotP and #t.gotP == 0)
assert(t.gaveV == 600)

-- Gold landing a moment after the AH, a trainer or a vendor closed was "Other": the
-- mark set on closing was never read. It counts for that window now.
local clock = 100
GetTime = function() return clock end -- luacheck: ignore 111
for _, x in ipairs({ { "AUCTION_HOUSE_CLOSED", "ah" }, { "TRAINER_CLOSED", "training" }, { "MERCHANT_CLOSED", "vendor" } }) do
  fi:Fire(x[1])
  assert(B:Source(500) == x[2], x[1] .. ": " .. B:Source(500))
  clock = clock + 5
  assert(B:Source(500) == "other")
end

-- A completed trade window is passed on (GoonbergLooter counts it): FI_TRADE_COMPLETE
-- with what each side gave, once the game says the trade is complete, never for a
-- cancelled one.
local done = {}
fi:On("FI_TRADE_COMPLETE", function(_, t) done[#done + 1] = t end)
-- luacheck: push ignore 111 113
ERR_TRADE_COMPLETE = "Trade complete."
UnitName = function() return "Bob" end
local give, take = 0, 0
GetPlayerTradeMoney = function() return give end
GetTargetTradeMoney = function() return take end
fi.ItemIDFromLink = function(_, link) return link and tonumber(link:match("item:(%d+)")) end
GetTradePlayerItemInfo = function(i) if i == 1 then return "Copper Ore", nil, 5 end end
GetTradePlayerItemLink = function(i) if i == 1 then return "|Hitem:2770|h[Copper Ore]|h" end end
GetTradeTargetItemInfo = function() end
GetTradeTargetItemLink = function() end
-- luacheck: pop
fi:Fire("TRADE_SHOW")
take = 12000
fi:Fire("TRADE_MONEY_CHANGED")
fi:Fire("TRADE_PLAYER_ITEM_CHANGED")
fi:Fire("UI_INFO_MESSAGE", nil, "Some other message")
assert(#done == 0, "passed on before the trade completed")
fi:Fire("UI_INFO_MESSAGE", nil, ERR_TRADE_COMPLETE)
assert(#done == 1 and done[1].take == 12000 and done[1].give == 0, "the completed trade wasn't passed on")
assert(done[1].gave[1] == 2770 and done[1].gave[2] == 5 and #done[1].got == 0)
fi:Fire("TRADE_SHOW") -- cancelled: no complete message
fi:Fire("TRADE_CLOSED")
fi:Fire("UI_INFO_MESSAGE", nil, "Some other message")
assert(#done == 1)
print("ok")
