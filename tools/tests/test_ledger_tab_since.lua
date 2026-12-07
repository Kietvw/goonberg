-- The Ledger tab's "Last 7 days" and "Last 30 days" started a second later at each
-- redraw, so its cached tables never matched and everything was sorted again. They
-- start on the minute now, like the P&L's.
local now = 1699999980 + 37 -- (37 s past a minute)
local fi = { colors = {}, Widgets = { MoneyColumn = function() return {} end } }
function fi:On() end
-- luacheck: push ignore 111 121 122
time = function() return now end
date = os.date
-- luacheck: pop
assert(loadfile("UI/Ledger.lua"))("GT", fi)
local T = fi.LedgerTab
local a = T.since("7D")
assert(a % 60 == 0, "not on the minute")
assert(a == now - 37 - 7 * 86400)
now = now + 5
assert(T.since("7D") == a, "a new start each second")
assert(T.since("30D") == now - 42 - 30 * 86400)
assert(T.since("All") == 0)
print("ok")
