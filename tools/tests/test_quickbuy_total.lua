-- The quick-buy key's instant confirm (direct mode) took any quote whose top unit price
-- was under the cap: one that came to more than the total it showed you, one with no
-- total, or one for another purchase (another quantity) were confirmed too. And the
-- status line said READY when the key would only refresh.
local events = {}
local now = 100
local money = 10000000
local ID, CAP = 2589, 1000
local rows = {}
local calls = { start = 0, confirm = 0, cancel = 0 }
local function frame()
  return setmetatable({}, { __index = function() return function() end end })
end
local fi = { settings = {}, Print = function() end, ahOpen = true }
function fi.Money(v) return tostring(v) .. "c" end
function fi.Number(v) return tostring(v) end
function fi:ItemLink() return nil end
function fi:Debounce() end
function fi.Tr(s) return s end
function fi:On(event, fn)
  events[event] = events[event] or {}
  table.insert(events[event], fn)
end
function fi:Fire(event, ...)
  for _, fn in ipairs(events[event] or {}) do fn(event, ...) end
end
-- luacheck: push ignore 111 121 122
GetTime = function() return now end
GetMoney = function() return money end
CreateFrame = frame
C_Timer = { After = function() end }
C_AuctionHouse = {
  GetCommoditySearchResultInfo = function(_, i) return rows[i] end,
  StartCommoditiesPurchase = function() calls.start = calls.start + 1 end,
  ConfirmCommoditiesPurchase = function() calls.confirm = calls.confirm + 1 end,
  CancelCommoditiesPurchase = function() calls.cancel = calls.cancel + 1 end,
  IsThrottledMessageSystemReady = function() return true end,
}
-- luacheck: pop
assert(loadfile("QuickBuy.lua"))("GT", fi)
local Q = fi.QuickBuy
function Q:CurrentView() return ID, "commodity" end
function Q:Caps() return { [ID] = CAP } end
function Q:Cheapest() return rows[1] and rows[1].unitPrice, rows[1] and rows[1].quantity end

-- 10 at 800 and 5 at 900 are under the cap: 15 for 12500 in all
rows = { { unitPrice = 800, quantity = 10 }, { unitPrice = 900, quantity = 5 }, { unitPrice = 1200, quantity = 50 } }
local function press()
  Q.freshAt[ID] = now
  return Q:Press()
end
local function quote(unit, total) fi:Fire("COMMODITY_PRICE_UPDATED", unit, total) end

-- 1. the quote comes to more than the 12500 shown (still under cap x 15): not confirmed
assert(press() == "buy_direct" and calls.start == 1)
assert(Q.activeBuy.expectedTotal == 12500)
quote(1000, 13500)
assert(calls.confirm == 0, "a quote above the total shown was confirmed")
assert(Q.activeBuy == nil and calls.cancel == 1)

-- 2. a quote with no total: not confirmed
now = now + 5
press()
quote(900, nil)
assert(calls.confirm == 0, "a quote with no total was confirmed")

-- 3. a quote that can't be for 15 units (a Buy window for 1, say): left alone
now = now + 5
press()
quote(800, 800)
assert(calls.confirm == 0, "another purchase's quote was confirmed")
assert(Q.activeBuy ~= nil, "our purchase was dropped for another's quote")
-- ...and ours runs out: cancelled, and the key waits a moment before starting another
now = now + Q.PENDING_TIMEOUT + 0.1
local cancels = calls.cancel
assert(Q:Press() == "quoting" and Q.activeBuy == nil and calls.cancel == cancels + 1)
local starts = calls.start
Q.freshAt[ID] = now
assert(Q:Press() == "quoting" and calls.start == starts, "started a new purchase while a late quote could still come")
now = now + Q.QUIET + 0.1

-- 4. the right quote: confirmed, once
assert(press() == "buy_direct")
quote(900, 12500)
assert(calls.confirm == 1)
Q.confirming, Q.buying = nil, nil

-- 5. the Ladder buying: the key starts nothing, and a quote then isn't ours to confirm
fi.Ladder = { order = { id = ID, t = now } }
now = now + 5
starts = calls.start
assert(press() == "ladder" and calls.start == starts)
fi.Ladder.order = nil
assert(press() == "buy_direct")
fi.Ladder.order = { id = ID, t = now }
cancels = calls.cancel
quote(900, 12500)
assert(calls.confirm == 1 and Q.activeBuy == nil and calls.cancel == cancels, "the Ladder's quote was confirmed, or its purchase cancelled")
fi.Ladder.order = nil

-- 6. the status line: READY only when the key would buy
fi.settings.buyMinQty = 20 -- (more than the 15 under the cap)
assert(loadfile("UI/QuickBuy.lua"))("GT", fi)
now = now + 5
Q.last, Q.pending, Q.queued = nil, nil, nil
Q.freshAt[ID] = now
assert(Q:Decide(now) == "refresh")
local text = Q.StatusText()
assert(not text:find("READY", 1, true), text)
fi.settings.buyMinQty = 1
text = Q.StatusText()
assert(text:find("READY", 1, true) and text:find("12500c in all", 1, true), text)

-- 7. A purchase the key started stays its own only while it can still be priced.
-- A quote after PENDING_TIMEOUT (most likely a Buy window you opened yourself) was
-- confirmed 20 s later, and one after the cap was lowered was confirmed at the old cap.
local function fresh()
  now = now + 10
  Q.confirming, Q.buying, Q.activeBuy, Q.quietUntil, Q.last = nil, nil, nil, nil, nil
end
-- a quote after the timeout: dropped, never confirmed, and no cancel sent from it
fresh()
local confirms, cancels7 = calls.confirm, calls.cancel
assert(press() == "buy_direct")
now = now + Q.PENDING_TIMEOUT + 0.1
quote(900, 12500)
assert(calls.confirm == confirms, "a quote after the timeout was confirmed")
assert(Q.activeBuy == nil and calls.cancel == cancels7, "the late quote's purchase was cancelled or kept")
-- ...and it's Q.quote (the popup's own tracking) that has it
assert(Q.quote and Q.quote.unit == 900)
-- 20 s later too
fresh()
assert(press() == "buy_direct")
now = now + 20
quote(900, 12500)
assert(calls.confirm == confirms)
-- the status line and the Ladder no longer count a stale purchase
fresh()
assert(press() == "buy_direct")
assert(Q:Busy(), "a purchase in time isn't busy")
now = now + Q.PENDING_TIMEOUT + 0.1
assert(not Q:Busy(), "a stale purchase still blocks the Ladder")
Q.freshAt[ID] = now
assert(not Q.StatusText():find("quoting", 1, true), Q.StatusText())
Q.activeBuy = nil

-- the cap lowered after the press: the quote is checked against the lower cap
fresh()
assert(press() == "buy_direct")
CAP = 850
quote(900, 12500)
assert(calls.confirm == confirms, "a quote over the lowered cap was confirmed")
CAP = 1000
-- /goon buycap drops the purchase (no cancel), and the key waits a moment
fresh()
fi.ParseMoney = function() return 950 end
function fi:FindItem() return nil end
assert(press() == "buy_direct")
cancels7 = calls.cancel
Q:SetCap("9s50c")
assert(Q.activeBuy == nil and calls.cancel == cancels7 and Q.quietUntil, "buycap kept the purchase or cancelled it")
quote(900, 12500)
assert(calls.confirm == confirms, "a quote after /goon buycap was confirmed")
-- a Buy window open: the quote is the window's, never confirmed as ours
fresh()
assert(press() == "buy_direct")
local dlgShown = true
AuctionHouseFrame = { BuyDialog = { HookScript = function() end, IsShown = function() return dlgShown end } }
quote(900, 12500)
assert(calls.confirm == confirms and Q.activeBuy == nil and Q.quote, "a Buy window's quote was confirmed as ours")
dlgShown = false
-- in time, with the cap as it was: confirmed as before
fresh()
assert(press() == "buy_direct")
now = now + 1
quote(900, 12500)
assert(calls.confirm == confirms + 1, "a quote in time wasn't confirmed")

-- 8. popup mode: the key's popup is only the one it armed, and the AH closing forgets it
fresh()
Q.popupBuy = { id = ID, qty = 10 }
fi:Fire("FI_AH_CLOSED")
assert(Q.popupBuy == nil)
Q.popupBuy = { id = ID, qty = 10 }
Q:SetMode("popup")
assert(Q.popupBuy == nil)
-- a "buy" press doesn't take the popup until the buttons are armed
Q.freshAt[ID] = now
assert(Q:Press() == "buy" and Q.popupBuy == nil)
Q:ArmedPopup()
assert(Q.popupBuy and Q.popupBuy.id == ID and Q.popupBuy.qty == 10)
-- the next press with no Buy window open forgets it
now = now + 1
Q:Press()
assert(Q.popupBuy == nil, "a press with no popup kept the key's popup")
print("ok")
