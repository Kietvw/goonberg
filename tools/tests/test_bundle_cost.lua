-- Crates' and Darkmoon's bundles (neon-math-arb #9): what buying a bundle costs walks the
-- listings of the latest scan for the bundle's quantity (the market price is the cheapest
-- 15%'s average, and a bundle can take far more than that), never under the price times
-- the quantity; it falls back to that when the listings aren't usable; it says when fewer
-- are listed than the bundle takes. An Auctionator-only price that a full scan since
-- didn't see is none listed.
local fi, env = dofile("tools/tests/addon.lua")
local items = {}
local realm = { items = items, lastFull = nil }
function fi:Price(id) local it = items[id]; return it and it.mkt end
function fi:Item(id) return items[id] end
function fi:Realm() return realm end
function fi:ItemName() return nil end
function fi:CutRate() return 0.05 end
fi.History = { StockTime = function(it) return it.seen or 0 end }
fi.load("Darkmoon")
fi.load("Crates")
local CR, DM = fi.Crates, fi.Darkmoon
local now = os.time()

local PARTS, CORE = 248707, 10558 -- Journeyman Parts: 45 Gold Power Cores (or 8/7/4 of others)
local function crate()
  for _, x in ipairs(CR:Rows()) do if x.id == PARTS then return x end end
end
local function bundle(x, id) for _, b in ipairs(x.bundles) do if b.id == id then return b end end end
-- 2 listed at 10s and 50 at 50s, the scan a minute ago: the market price is 10s (it stops at
-- the jump), so 45 "cost" 4g 50s; buying them costs 2 x 10s + 43 x 50s = 21g 70s
local function scanned(id, mkt, d, qty, age)
  local t = now - (age or 60)
  items[id] = { mkt = mkt, seen = t, dt = t, d = d, qty = qty }
end
scanned(PARTS, 30000, { 30000, 3 }, 3)
scanned(CORE, 1000, { 1000, 2, 5000, 50 }, 52)
local x = crate()
local b = bundle(x, CORE)
assert(b.each == 1000 and b.cost == 217000 and not b.short, "the walk: " .. tostring(b.cost))
assert(x.best == b and x.fill == 217000 and x.total == 247000)
assert(CR.BundleCost(CORE, 45, 1000, now - 60) == 217000)

-- fewer listed than the bundle takes: shown, flagged, never the crate's fill
scanned(CORE, 1000, { 1000, 2, 5000, 28 }, 30)
x = crate()
b = bundle(x, CORE)
assert(b.short == true and b.cost == 2000 + 43 * 5000, "past what's listed: at the dearest level")
assert(x.best == nil and x.fill == nil and x.total == nil, "a fill there aren't enough of")
-- another fill there are enough of is picked instead
scanned(4371, 800, { 800, 20 }, 20) -- Bronze Tube, 8 of them
x = crate()
assert(x.best and x.best.id == 4371 and x.fill == 6400 and bundle(x, CORE).short)

-- the listings aren't usable: today's number (the price times the quantity)
items[4371] = nil
scanned(CORE, 1000, { 1000, 2, 5000, 50 }, 52, 7 * 3600) -- the scan 7 hours ago
assert(bundle(crate(), CORE).cost == 45000, "listings over 6 hours old")
scanned(CORE, 1000, { 1000, 2, 5000, 50 }, 52)
items[CORE].imported, items[CORE].dt = now - 30, now - 3600 -- a newer price than the levels
items[CORE].seen = now - 3600
assert(bundle(crate(), CORE).cost == 45000, "levels from another scan than the price")
items[CORE] = { mkt = 1000, seen = now - 60, qty = 52 }       -- no levels kept
assert(bundle(crate(), CORE).cost == 45000)
-- ...still short when the count says so
items[CORE] = { mkt = 1000, seen = now - 60, qty = 10 }
assert(bundle(crate(), CORE).short == true)
-- a deep market whose cheapest 45 average under the market price: never under it
scanned(CORE, 1000, { 900, 100, 1000, 500 }, 600)
assert(bundle(crate(), CORE).cost == 45000)

-- Auctionator's price only (no count), and a full scan of yours since didn't see it
items[CORE] = { mkt = 1000, imported = now - 3 * 86400, src = "import" }
b = bundle(crate(), CORE)
assert(b.cost == 45000 and not b.short, "no scan since: Auctionator's price stands")
realm.lastFull = now - 300
b = bundle(crate(), CORE)
assert(b.cost == nil and b.why == "unlisted" and b.last == 1000, "a full scan since didn't see it")
realm.lastFull = now - 4 * 86400
assert(bundle(crate(), CORE).cost == 45000, "the full scan was before the import")

-- --- Darkmoon: the same for a turn-in (36 Green Fireworks for 8 tickets) ---------------
local FIREWORK = 9313
local function turnin(id) for _, t in ipairs(DM:TurnIns()) do if t.id == id then return t end end end
scanned(FIREWORK, 100, { 100, 10, 400, 100 }, 110)
local t = turnin(FIREWORK)
assert(t.cost == 10 * 100 + 26 * 400 and t.perTicket == t.cost / 8 and not t.short, "turn-in walk: " .. tostring(t.cost))
scanned(FIREWORK, 100, { 100, 10, 400, 20 }, 30)
t = turnin(FIREWORK)
assert(t.short == true and t.cost == 1000 + 26 * 400)
scanned(FIREWORK, 100, { 100, 10, 400, 100 }, 110, 7 * 3600)
assert(turnin(FIREWORK).cost == 3600, "stale listings: today's number")
-- an Auctionator-only card a full scan since didn't see: none listed (no profit for its deck)
realm.lastFull = now - 300
local beasts = DM.DECKS[1]
for _, c in ipairs(beasts.cards) do items[c] = { mkt = 10000, seen = now - 60, qty = 3 } end
items[beasts.id] = { mkt = 200000, seen = now - 60, qty = 1 }
items[beasts.cards[1]] = { mkt = 10000, imported = now - 86400 }
local deck
for _, d in ipairs(DM:Decks()) do if d.id == beasts.id then deck = d end end
assert(deck.missing == 1 and deck.cards[1].why == "unlisted" and deck.profit == nil)

print("ok")
