-- A Darkmoon deck's sell price is never over what it usually goes for (FI:ValuePrice, as
-- Net Worth and the tooltip use): one deck listed at ten times that showed as profit
-- (neon-math-arb, Modelling 2).
local fi = dofile("tools/tests/addon.lua")
local prices, usual = {}, {}
function fi:Price(id) return prices[id] end
function fi:CutRate() return 0.05 end
function fi:ItemName() return nil end
fi.load("Darkmoon")
local DM = fi.Darkmoon
local beasts = DM.DECKS[1]
for _, c in ipairs(beasts.cards) do prices[c] = 100000 end -- 8 cards at 10g: 80g
local function deck()
  for _, d in ipairs(DM:Decks()) do if d.id == beasts.id then return d end end
end

-- one Beasts Deck listed at 500g, while it usually goes for 150g: profit 475g - 80g = 395g
-- becomes 142.5g - 80g = 62.5g
prices[beasts.id] = 500 * 10000
local x = deck()
assert(x.sell == 5000000 and x.profit == 4750000 - 800000, "without a usual price: as it was")
function fi:ValuePrice(id) return usual[id] or prices[id] end
usual[beasts.id] = 150 * 10000
x = deck()
assert(x.sell == 1500000 and x.sellCapped and x.after == 1425000 and x.profit == 1425000 - 800000,
  "capped: " .. tostring(x.sell))
-- a usual price over the listing doesn't raise it
usual[beasts.id] = 600 * 10000
x = deck()
assert(x.sell == 5000000 and not x.sellCapped)
print("ok")
