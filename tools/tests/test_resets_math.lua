-- Resets, with the real History: a crash at the last scan is no reset; buying stops
-- before listings that lose money once relisted under what's left; "Unusual price" can
-- fire on a reset row.
local fi, env = dofile("tools/tests/addon.lua")
local realm = { items = {}, scanDays = {} }
fi.settings = {}
fi.db = { realms = { home = realm } }
fi.market = "home"
function fi:Realm() return realm end
function fi:Item(id) return realm.items[id] end
function fi:ValuePrice() return nil end
function fi:CutRate(m) return ((m or self.market) == "neutral") and 0.15 or 0.05 end
function fi:Debounce() end
function fi:ItemName(id) return "Item" .. id, false end
fi.Coins = function(c) return tostring(c) end
fi.Ago = function() return "ago" end
fi.GetItemInfo = function() return nil end
fi.GetItemInfoInstant = function(id) return id, nil, nil, nil, nil, 7, 0 end
fi.Pack = { Days = function() return {} end, Walk = function(_, _, _, own) return own end }
fi.Crafting = { SellPrice = function() return nil end }
fi.Alerts = { Toast = function() end }
fi.Auctions = { DepositEach = function() return nil end }
local NOW = 1800000000
env.time = function() return NOW end
fi.load("History")
fi.load("Suffix")
fi.load("Disenchant/NoDE")
fi.load("Disenchant")
fi.load("Deals")
fi.load("Resets")
local RS = fi.Resets
local DAY = 86400
local function point(id, t, m, q, s)
  local it = realm.items[id]
  if not it then it = { h = {} }; realm.items[id] = it end
  local h = it.h
  h[#h + 1], h[#h + 2], h[#h + 3], h[#h + 4] = t, m, q, s or 0
  if q > 0 then it.mkt, it.seen, it.qty = m, t, q end
  return it
end
local function consider(id, flat, market)
  local job = { realm = realm, now = NOW, market = market or "home", resets = {} }
  RS.Consider(job, id, flat)
  return job.resets[1]
end

-- 1. opus #3: 3 days at 1g; the scan an hour ago saw it at 40s; now 50 at 40s, 10 at 1g
for k = 12, 1, -1 do point(9001, NOW - k * 6 * 3600, 10000, 60, 0) end
point(9001, NOW - 3600, 4000, 60, 0)
assert(consider(9001, { 4000, 50, 10000, 10 }) == nil, "a crash at the last scan is no reset")

-- 2. neon C2, faction AH: usual 100g, so the line is 80g. 10g x2, 79g x10, 80g x1.
-- Relisted under 80g, the 79g ones bring 76g each: buying them loses 3g a unit.
for k = 12, 1, -1 do point(9002, NOW - k * 6 * 3600, 1000000, 20, 0) end
local e = consider(9002, { 100000, 2, 790000, 10, 800000, 1 })
assert(e and e[2] == 2 and e[3] == 200000, "buy only the two at 10g: " .. tostring(e and e[2]))
assert(e[4] == 789999 and e[5] == 100000 and e[6] == 790000, "relisted under the 79g ones left")
-- 3. neon C2, neutral AH (15% cut): 10g x5, 79g x3, 81g x1
assert(consider(9002, { 100000, 5, 790000, 3, 810000, 1 }, "neutral")[2] == 5, "neutral: the 79g ones aren't bought")
-- and a reset that pays all the way is still bought out
e = consider(9002, { 100000, 2, 300000, 3 })
assert(e and e[2] == 5 and e[6] == 0 and e[4] == 1000000, "nothing left: all bought, relisted at its usual price")

-- 4. neon C6: 10g for 45 days, 30g for the last 15: its 14-day price is 3x its 60-day one
for back = 59, 0, -1 do
  local t = NOW - back * DAY - 7200
  point(9004, t, back >= 15 and 100000 or 300000, 20, 1)
end
realm.resets = { t = NOW, list = { { 9004, 3, 300000, 290000, 100000, 0, 3, 290000 } } }
local rows = RS:Rows()
local odd
for _, r in ipairs(rows[1] and rows[1].risks or {}) do if r.key == "odd" then odd = r end end
assert(odd and odd.why:find("14-day price", 1, true), "a reset on a pumped price is flagged Unusual price")
print("ok")
