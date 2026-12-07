-- Darkmoon decks and turn-ins, Waylaid Crates and the crate shop use an AH price only
-- while it's under a week old, and (for what you'd buy) only while some are listed.
-- opus-math-arb #5: an Ace of Beasts last listed 40 days ago at 30g, none listed now,
-- used to count at 30g in the Beasts Deck's cost and profit.
local fi, env = dofile("tools/tests/addon.lua")
local now = 1800000000
env.time = function() return now end
fi.load("History")
local items = {}
function fi:Item(id) return items[id] end
function fi:Price(id) local it = items[id]; return it and it.mkt end
function fi:CutRate() return 0.05 end
function fi:ItemName() return nil end
fi.load("Darkmoon")
fi.load("Crates")
fi.load("CrateShop")
local DM, CR = fi.Darkmoon, fi.Crates
local DAY = 86400

local beasts = DM.DECKS[1]
-- (50 listed: enough for any crate's fill, which needs that many listed to be picked)
local function fresh(mkt) return { mkt = mkt, qty = 50, seen = now - 3600 } end
local function deck()
  for _, x in ipairs(DM:Decks()) do if x.id == beasts.id then return x end end
end
for i, c in ipairs(beasts.cards) do items[c] = fresh(i * 10000) end
items[beasts.id] = fresh(500000)
local x = deck()
assert(x.missing == 0 and x.cost == 360000 and x.profit == 475000 - 360000)

-- the worked example: the Ace, none listed for 40 days
local ace = beasts.cards[1]
items[ace] = { mkt = 300000, qty = 0, seen = now - 40 * DAY, goneAt = now - 39 * DAY }
x = deck()
assert(x.missing == 1 and x.profit == nil, "a card none are listed of counted in the deck's cost")
assert(x.cards[1].price == nil and x.cards[1].last == 300000 and x.cards[1].why == "unlisted")
-- listed, but its price is 10 days old: too old to count
items[ace] = { mkt = 10000, qty = 3, seen = now - 10 * DAY }
x = deck()
assert(x.missing == 1 and x.profit == nil and x.cards[1].why == "old")
-- sold out since this morning's scan: nothing to buy
items[ace] = { mkt = 10000, qty = 0, seen = now - 8 * 3600, goneAt = now - 3600 }
assert(deck().cards[1].why == "unlisted")
-- ...but an Auctionator price from after that scan says it was listed today
items[ace].imported = now - 1800
assert(deck().cards[1].price == 10000 and deck().profit)
-- Goonberg Data's latest count says none listed: none to buy
items[ace] = { mkt = 10000, qty = 0, seen = now - 2 * DAY, imported = now - 3600, packT = now - 3600 }
assert(deck().cards[1].why == "unlisted")
items[ace] = fresh(10000)
-- the deck's own price: too old counts as none; none listed now is fine (you'd sell it)
items[beasts.id] = { mkt = 500000, qty = 0, seen = now - 2 * DAY, goneAt = now - DAY }
assert(deck().sell == 500000 and deck().profit)
items[beasts.id] = { mkt = 500000, qty = 4, seen = now - 9 * DAY }
x = deck()
assert(x.sell == nil and x.profit == nil and x.sellWhy == "old" and x.sellLast == 500000)

-- turn-ins
items[11404] = { mkt = 2500, qty = 0, seen = now - 40 * DAY, goneAt = now - 30 * DAY }
local bat
for _, t in ipairs(DM:TurnIns()) do if t.id == 11404 then bat = t end end
assert(bat.cost == nil and bat.perTicket == nil and bat.why == "unlisted" and bat.last == 2500)

-- crates: a fill none are listed of isn't the cheapest fill
local ORE, COPPER, TIN = 248683, 2770, 2771
items[ORE], items[COPPER] = fresh(80), fresh(30)
items[TIN] = { mkt = 25, qty = 0, seen = now - 40 * DAY, goneAt = now - 39 * DAY }
local row
for _, c in ipairs(CR:Rows()) do if c.id == ORE then row = c end end
assert(row.best.id == COPPER and row.fill == 600 and row.bundles[2].why == "unlisted")
-- the crate itself, priced 3 weeks ago
items[ORE] = { mkt = 80, qty = 2, seen = now - 21 * DAY }
for _, c in ipairs(CR:Rows()) do if c.id == ORE then row = c end end
assert(row.price == nil and row.total == nil and row.priceWhy == "old")

-- the crate shop: an old AH price isn't "cheaper on the AH"
items[ORE] = fresh(80)
local item = CR.SHOP[CR.PROFESSIONS[1]][1]
items[item[1]] = { mkt = 1, qty = 1, seen = now - 30 * DAY }
local shop = CR:ShopRows(CR.PROFESSIONS[1])
assert(shop[1].ah == nil and shop[1].how == "favor" and shop[1].ahWhy == "old")
items[item[1]] = fresh(1)
shop = CR:ShopRows(CR.PROFESSIONS[1])
assert(shop[1].ah == 1 and shop[1].how == "ah")

print("ok")
