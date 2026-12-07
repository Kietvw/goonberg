-- Prices that get saved in the ledger (your own materials in a craft, the dust from a
-- disenchant, how a trade's gold is shared among its items) were read from the market
-- picked on screen. With the Neutral AH on screen they were neutral prices (or none).
-- Now they're always your faction's AH, like the rest of the ledger.
local now = 1700000000
local G = 10000
local home = { items = {}, lastScan = now - 1800 }
local neutral = { items = {}, lastScan = now - 1800 }
local fi = {
  db = { vendor = {} },
  settings = {},
  TSM = { Price = function() return nil end },
  WorkUntil = function() return math.huge end,
  Print = function() end,
  Coins = tostring, Number = tostring,
}
function fi:Realm() return neutral end -- (the Neutral AH on screen)
function fi:Market(which) return which == "home" and home or neutral end
function fi:Me() return "Banky" end
function fi:Item(id) return neutral.items[id] end
function fi:CutRate() return 0.05 end
function fi:Price(id, realm) local it = (realm or neutral).items[id]; return it and it.mkt end
function fi:ValuePrice(id, realm) local it = (realm or neutral).items[id]; return it and it.mkt end
function fi.GetItemInfo() return nil end
function fi:ItemIDFromLink() return nil end
function fi.LastBag() return 0 end
function fi:Debounce() end
function fi:On() end
function fi:Fire() end
-- luacheck: push ignore 111 121 122
time = function() return now end
GetTime = function() return now end
C_Timer = { After = function() end }
debugprofilestop = function() return 0 end
CreateFrame = function() return { Hide = function() end, Show = function() end, SetScript = function() end } end
-- luacheck: pop
assert(loadfile("History.lua"))("GT", fi)
assert(loadfile("Crafting.lua"))("GT", fi)
assert(loadfile("Ledger.lua"))("GT", fi)
local K, L = fi.Crafting, fi.Ledger

local HERB, DUST = 2447, 10940
home.items[HERB] = { n = "Peacebloom", mkt = 4 * G, qty = 100, seen = now - 600, h = {} }
neutral.items[HERB] = { n = "Peacebloom", mkt = 9 * G, qty = 5, seen = now - 600, h = {} }
home.items[DUST] = { n = "Strange Dust", mkt = 2 * G, seen = now - 600 }
neutral.items[DUST] = { n = "Strange Dust", mkt = 7 * G, seen = now - 600 }

-- your own materials' price, as saved with a craft
assert(K:AHPrice(HERB, 1, true) == 4 * G, "a saved material price came from the market on screen")
-- (what's shown keeps following the screen)
assert(K:AHPrice(HERB, 1) == 9 * G)
-- the dust from a disenchant
assert(L:PriceByName("Strange Dust", true) == 2 * G, "a saved dust price came from the market on screen")
assert(L:PriceByName("Strange Dust") == 7 * G)

-- a trade's gold shared by your faction's prices: 2 Peacebloom and 1 Strange Dust for 10g
local sold = L:RecordTrade({ who = "Bob", give = { { name = "Peacebloom", q = 2, id = HERB }, { name = "Strange Dust", q = 1, id = DUST } },
  get = {}, goldIn = 10 * G, goldOut = 0 }, now)
assert(sold and #sold == 2)
-- home: 8g and 2g of worth, so 8g and 2g (neutral would have split it 18:7)
assert(sold[1].g == 8 * G and sold[2].g == 2 * G, "trade split: " .. sold[1].g .. " / " .. sold[2].g)
print("ok")
