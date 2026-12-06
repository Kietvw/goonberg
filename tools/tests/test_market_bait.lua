-- The market price leaves out bait: a few units posted far under an item's usual price
-- (to be sniped, or to drag the price down) below the market at its usual price. A wall
-- over a few cheap listings still doesn't move the price, and a real drop still shows.
local fi = dofile("tools/tests/addon.lua")
fi.load("History")
local H = fi.History
local asked = 0
local function usualAt(p) return function() asked = asked + 1; return p end end
local function qty(pairs) local n = 0 for i = 2, #pairs, 2 do n = n + pairs[i] end return n end
local function mp(pairs, usual) return H.MarketPrice(pairs, qty(pairs), usual) end

-- Thick Leather: 200 posted at 2s30 under 9,000 at 6s17 and up; usually ~6s
local book = { 230, 200, 617, 3000, 650, 3000, 700, 3000 }
assert(mp(book) == 230, "without its usual price, unchanged: " .. mp(book))
local p = mp(book, usualAt(600))
assert(p >= 617 and p <= 650, "the bait set the price: " .. p)

-- a wall over a few cheap listings, the cheap ones being the usual price: unchanged
local wall = { 10000, 100, 500000, 10000 }
assert(mp(wall, usualAt(10000)) == 10000, "a wall moved the price")
-- ...and with no usual price known (a new item), the wall rule holds too
assert(mp(wall, usualAt(nil)) == 10000)

-- the cheap ones near the usual price aren't bait (less than 1.5x under it)
assert(mp({ 450, 200, 700, 9000 }, usualAt(600)) == 450, "a fair cheap listing was left out")
-- what's over the jump isn't the market either (a wall, way over the usual price): keep the cheap
assert(mp({ 230, 200, 5000, 9000 }, usualAt(600)) == 230)

-- a real drop: most of it now at the low price, no jump before the 15%: it shows
local drop = { 230, 5000, 617, 3000 }
assert(mp(drop, usualAt(600)) == 230, "a real drop was hidden")

-- bait under bait: both layers left out
p = mp({ 100, 50, 230, 100, 617, 9000 }, usualAt(600))
assert(p == 617, "two layers of bait: " .. p)

-- the usual price is only worked out when a jump comes before the 15%
asked = 0
mp({ 600, 5000, 610, 5000 }, usualAt(600))
mp(drop, usualAt(600))
assert(asked == 0, "the usual price was asked for without a jump")
mp(book, usualAt(600))
assert(asked == 1)
print("ok")
