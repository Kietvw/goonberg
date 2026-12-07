-- Trades and gold mail with a linked partner.
-- 1. A trade was matched to your partner by first name alone (UnitName), so a trade with
--    a namesake ("Bob Jones" while linked to "Bob Smith") went to Settling Up and its
--    sale wasn't recorded. Now the full name (with the surname) is compared.
-- 2. Two identical gold mails from your partner taken within ~86 s: the second was taken
--    for the first (same mail clicked twice) and dropped. Now a mail is told by when it
--    runs out, to a couple of seconds.
-- 3. Gold set on a mail that was never sent no longer carries over to the next one.
local events, hooks = {}, {}
local realm = { items = {} }
local now, clock = 1000000, 500
local fi = { db = {}, settings = {}, Print = function() end, Coins = tostring, Number = tostring }
function fi:Market() return realm end
function fi:Realm() return realm end
function fi:Me() return "Al Main" end
function fi:ItemName() return "X" end
function fi.LastBag() return 0 end
function fi:Debounce() end
function fi:CutRate() return 0.05 end
function fi:ValuePrice() return 100 end
function fi.GetItemInfo() return nil end
function fi:ItemIDFromLink() return nil end
function fi:On(e, fn) events[e] = events[e] or {}; table.insert(events[e], fn) end
function fi:Fire(e, ...) for _, fn in ipairs(events[e] or {}) do fn(e, ...) end end
fi.Sync = { b36 = function(n) return tostring(n) end, n36 = function(s) return tonumber(s) end }
-- luacheck: push ignore 111 121 122
time = function() return now end
GetTime = function() return clock end
C_Timer = { After = function() end }
hooksecurefunc = function(name, fn) hooks[name] = fn end
TakeInboxMoney = function() end
SetSendMailMoney = function() end
SendMail = function() end
local trader = { "Bob", "Jones" }
UnitName = function(u) if u == "NPC" then return trader[1] end return "Al" end
UnitNameUnmodified = function(u) if u == "NPC" then return trader[1], trader[2] end return "Al", "Main" end
local giveMoney, takeMoney = 0, 0
GetPlayerTradeMoney = function() return giveMoney end
GetTargetTradeMoney = function() return takeMoney end
ERR_TRADE_COMPLETE = "Trade complete."
GetTradePlayerItemInfo = function(i) if i == 1 then return "Ore", nil, 2 end end
local box = {}
GetInboxNumItems = function() return #box, #box end
GetInboxHeaderInfo = function(i) local m = box[i]; if m then return nil, nil, m.from, m.subj, m.money, 0, m.days end end
-- luacheck: pop
assert(loadfile("Ledger.lua"))("GT", fi)
assert(loadfile("Partner.lua"))("GT", fi)
-- (Books' full-name helper, as the game's files load it)
fi.Books = {}
function fi.Books.UnitFullName(unit)
  local name, surname = UnitNameUnmodified(unit)
  if surname and surname ~= "" then name = name .. " " .. surname end
  return name
end
local P, L = fi.Partner, fi.Ledger
P:Data().link = { name = "Bob Smith", state = "linked", paid = {} }

-- 1. Bob Jones pays 5g: not your partner, so no Settling Up payment
fi:Fire("TRADE_SHOW")
takeMoney = 50000
fi:Fire("TRADE_MONEY_CHANGED")
fi:Fire("UI_INFO_MESSAGE", nil, ERR_TRADE_COMPLETE)
assert(#P:Link().paid == 0, "a trade with a namesake of your partner was noted for Settling Up")
-- and the Ledger records the sale to him (it took him for your partner and left it out)
local sale = L:Data().entries[#L:Data().entries]
assert(sale and sale.k == "sale" and sale.via == "trade" and sale.to == "Bob Jones", "a trade sale to a namesake of your partner wasn't recorded")
GetTradePlayerItemInfo = nil -- luacheck: ignore 111
-- the real partner still counts
trader = { "Bob", "Smith" }
fi:Fire("TRADE_SHOW")
fi:Fire("TRADE_MONEY_CHANGED")
fi:Fire("UI_INFO_MESSAGE", nil, ERR_TRADE_COMPLETE)
assert(#P:Link().paid == 1 and P:Link().paid[1].g == 50000)
-- without the helper (or a surname), the plain name as before
fi.Books = nil
trader = { "Bob" }
fi:Fire("TRADE_SHOW")
fi:Fire("TRADE_MONEY_CHANGED")
fi:Fire("UI_INFO_MESSAGE", nil, ERR_TRADE_COMPLETE)
assert(#P:Link().paid == 2)

-- 2. two identical 1g mails from Bob, sent 20 s apart, taken one after the other
local paid = #P:Link().paid
local DAY = 86400
box = {
  { from = "Bob Smith", subj = "gold", money = 10000, days = 29.5 },
  { from = "Bob Smith", subj = "gold", money = 10000, days = 29.5 - 20 / DAY },
}
fi:Fire("MAIL_INBOX_UPDATE")
hooks.TakeInboxMoney(1)
-- the same mail clicked twice, a moment later (its days left have moved on a little)
now, clock = now + 1, clock + 1
box[1].days, box[2].days = box[1].days - 1 / DAY, box[2].days - 1 / DAY
hooks.TakeInboxMoney(1)
assert(#P:Link().paid == paid + 1, "the same mail clicked twice counted twice")
now, clock = now + 1, clock + 1
box[1].days, box[2].days = box[1].days - 1 / DAY, box[2].days - 1 / DAY
hooks.TakeInboxMoney(2)
assert(#P:Link().paid == paid + 2, "a second identical mail sent 20 s later was dropped")

-- 3. gold set on a mail you closed without sending
GetSendMailMoney = function() return 0 end -- luacheck: ignore 111
GetSendMailCOD = function() return 0 end -- luacheck: ignore 111
hooks.SetSendMailMoney(70000)
fi:Fire("MAIL_CLOSED")
hooks.SendMail("Bob")
fi:Fire("MAIL_SEND_SUCCESS")
assert(#P:Link().paid == paid + 2, "gold set on an unsent mail counted for the next one")
print("ok")
