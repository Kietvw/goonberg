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
print("ok")
