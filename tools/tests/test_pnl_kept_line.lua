-- The P&L card's Flipping panel listed "Used yourself X · written off Y · holding Z
-- unsold" on one line that doesn't wrap, so a long one lost the written-off amount off
-- its end. Written off now comes first and is never left off; what doesn't fit is left
-- off from the end, and the panel's tooltip lists all three.
local fi = { colors = {}, Widgets = { MoneyColumn = function() return {} end } }
function fi.Coins(v) return tostring(v) .. "c" end
function fi:On() end
assert(loadfile("UI/PnL.lua"))("GT", fi)
local P = fi.PnLTab
local s = { uses = 3, used = 123456789, written = 7000000, holdingUnits = 9, holding = 98765432 }

local function plain(t) return (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
-- room for everything
local text, all = P.KeptLine(s, function() return true end)
assert(plain(text) == "Written off 7000000c  ·  used yourself 123456789c  ·  holding 98765432c unsold", plain(text))
-- room for 40 characters: the end is left off, written off stays
text = P.KeptLine(s, function(t) return #plain(t) <= 40 end)
assert(plain(text) == "Written off 7000000c  ·  used yourself 123456789c" or plain(text) == "Written off 7000000c", plain(text))
assert(plain(text):find("Written off 7000000c", 1, true) == 1)
-- room for almost nothing: written off is still there
text = P.KeptLine(s, function() return false end)
assert(plain(text) == "Written off 7000000c", plain(text))
-- the tooltip has all three
assert(#all == 3 and all[1][1] == "Written off" and all[2][1] == "Used yourself" and all[3][1] == "Holding unsold")
assert(all[1][2] == "7000000c" and all[2][2] == "123456789c" and all[3][2] == "98765432c")
-- nothing written off: the others, capitalised as the line's start
text = P.KeptLine({ uses = 1, used = 5, written = 0, holdingUnits = 0, holding = 0 })
assert(plain(text) == "Used yourself 5c", plain(text))
-- none of it: no line
assert(P.KeptLine({ uses = 0, used = 0, written = 0, holdingUnits = 0, holding = 0 }) == nil)
print("ok")
