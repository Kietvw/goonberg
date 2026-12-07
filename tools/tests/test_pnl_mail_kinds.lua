-- The P&L tab shows things mailed between your characters as what they are: "Sent" and
-- "Got" in the trade list (not a purchase, no gold), and "sent to your characters" on the
-- Flipping panel's line, after holding: the first part left off when the line is full
-- (written off stays first and is never left off).
local fi = { colors = {}, Widgets = { MoneyColumn = function() return {} end } }
function fi.Coins(v) return tostring(v) .. "c" end
function fi:On() end
assert(loadfile("UI/PnL.lua"))("GT", fi)
local P = fi.PnLTab

local function plain(t) return (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local s = { uses = 1, used = 300, written = 7000, holdingUnits = 9, holding = 900, sends = 2, sent = 20000 }
local text, all = P.KeptLine(s, function() return true end)
assert(plain(text) == "Written off 7000c  ·  used yourself 300c  ·  holding 900c unsold  ·  sent to your characters 20000c", plain(text))
assert(#all == 4 and all[4][1] == "Sent to your characters" and all[4][2] == "20000c")
-- a line one part too long: "sent" goes first
local full = #plain(text)
text = P.KeptLine(s, function(t) return #plain(t) < full end)
assert(plain(text) == "Written off 7000c  ·  used yourself 300c  ·  holding 900c unsold", plain(text))
text = P.KeptLine(s, function() return false end)
assert(plain(text) == "Written off 7000c", plain(text))
-- only sent: capitalised
text = P.KeptLine({ uses = 0, used = 0, written = 0, holdingUnits = 0, holding = 0, sends = 1, sent = 5 })
assert(plain(text) == "Sent to your characters 5c", plain(text))
-- an older summary (no sent fields): as before
assert(P.KeptLine({ uses = 0, used = 0, written = 0, holdingUnits = 0, holding = 0 }) == nil)

-- the kinds in the trade list
P.summary = { flipOf = {}, craftOf = {}, goneCostOf = {} }
assert(P:Kind({ k = "sent", i = "Copper Ore", q = 20, g = 0, f = 0, to = "Main" }) == "sent")
assert(P:Kind({ k = "got", i = "Copper Ore", q = 20, g = 0, f = 0, c = 2000, from = "Alt" }) == "got")
assert(P:Kind({ k = "buy", i = "Copper Ore", q = 20, g = 2000, f = 0 }) == "buy")
print("ok")
