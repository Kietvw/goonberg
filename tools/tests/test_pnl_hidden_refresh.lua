-- The P&L tab redrew on every ledger change while it was the picked tab, even with
-- Goonberg's window closed (the tab stays "shown" inside a hidden window).
local events = {}
local fi = { colors = {}, Widgets = { MoneyColumn = function() return {} end } }
function fi:On(event, fn)
  events[event] = events[event] or {}
  table.insert(events[event], fn)
end
function fi:Fire(event, ...)
  for _, fn in ipairs(events[event] or {}) do fn(event, ...) end
end
assert(loadfile("UI/PnL.lua"))("GT", fi)
local P = fi.PnLTab
local refreshes = 0
function P:Refresh() refreshes = refreshes + 1 end
local windowOpen = false
P.frame = { IsShown = function() return true end, IsVisible = function() return windowOpen end }
fi:Fire("FI_LEDGER_CHANGED")
assert(refreshes == 0, "redrawn with the window closed")
windowOpen = true
fi:Fire("FI_LEDGER_CHANGED")
assert(refreshes == 1)
print("ok")
