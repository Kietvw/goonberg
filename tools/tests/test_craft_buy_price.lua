-- Crafting (opus-math-arb #8): what buying a reagent costs walks the listings only of
-- the scan its price is from. A guildmate's newer scan (or a newer import) brings no
-- listings, and the older ones may be long gone.
local now = 1700000000
local realm = { items = {}, lastScan = now - 1800 }
local fi = {
  db = { vendor = {} },
  settings = {},
  TSM = { Price = function() return nil end },
  WorkUntil = function() return math.huge end,
  Print = function() end,
}
function fi:Realm() return realm end
function fi:Market() return realm end
function fi:Item(id) return realm.items[id] end
function fi:CutRate() return 0.05 end
function fi:On() end
function fi:Fire() end
time = function() return now end
debugprofilestop = function() return 0 end
CreateFrame = function() return { Hide = function() end, Show = function() end, SetScript = function() end } end
assert(loadfile("History.lua"))("GT", fi)
assert(loadfile("Crafting.lua"))("GT", fi)
local K = fi.Crafting
local G = 10000
local ID = 990001 -- (no vendor price)

-- your scan 2 hours ago: 100 at 5g, market 5g
realm.items[ID] = { mkt = 5 * G, qty = 100, seen = now - 7200, dt = now - 7200, d = { 5 * G, 100 }, h = {} }
local p, t, how = K:AHPrice(ID, 10)
assert(p == 5 * G and how == "listings", "own scan: " .. tostring(p) .. " " .. tostring(how))

-- a guildmate's scan half an hour ago: market 12g now, 40 listed; your 5g levels are gone
local it = realm.items[ID]
it.mkt, it.qty, it.seen, it.shared = 12 * G, 40, now - 1800, true
p, t, how = K:AHPrice(ID, 10)
assert(p == 12 * G, "a guildmate's newer scan bought at an older scan's levels: " .. tostring(p))
assert(how == "guild" and t == now - 1800, tostring(how))

-- an Auctionator import newer than your scan: the same
realm.items[ID] = { mkt = 9 * G, qty = 100, seen = now - 7200, dt = now - 7200, d = { 5 * G, 100 },
  imported = now - 600, src = "import", h = {} }
p, t, how = K:AHPrice(ID, 10)
assert(p == 9 * G and how == "import", "import: " .. tostring(p))

-- (an import older than your scan leaves your listings in use)
realm.items[ID].imported = now - 9000
p, t, how = K:AHPrice(ID, 10)
assert(p == 5 * G and how == "listings")

print("ok")
