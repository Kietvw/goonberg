-- Rare finds: a vendor that pays more wins; they follow the Min margin; their pop-up says
-- what they make (not how far under the usual price they are) and comes once; an item
-- listed on most days needs buyers first; none sold in a week is flagged.
-- The deal finder with real History, Suffix and Disenchant files and stubbed game parts
local fi, env = dofile("tools/tests/addon.lua")
local realm = { items = {}, scanDays = {} }
fi.settings = { dealAlertGold = 100 }
fi.db = { realms = { home = realm } }
fi.market = "home"
function fi:Realm() return realm end
function fi:Item(id) return realm.items[id] end
function fi:ValuePrice() return nil end
function fi:CutRate(m) return ((m or self.market) == "neutral") and 0.15 or 0.05 end
function fi:Debounce(_, _, fn) fn() end
function fi:ItemName(id) return "Item" .. id, false end
fi.Coins = function(c) return tostring(c) end
fi.Ago = function() return "ago" end
local vendor = {}
fi.GetItemInfo = function(id)
  if not vendor[id] then return nil end
  return "Item" .. id, nil, 1, 10, 0, nil, nil, nil, nil, nil, vendor[id]
end
fi.GetItemInfoInstant = function(id) return id, nil, nil, nil, nil, 7, 0 end
fi.Pack = { Days = function() return {} end, Walk = function(_, _, _, own) return own end }
fi.Crafting = { SellPrice = function() return nil end }
local toasts = {}
fi.Alerts = { Toast = function(_, id, title, body) toasts[#toasts + 1] = { id = id, title = title, body = body } end }
local NOW = 1800000000
env.time = function() return NOW end
local frames = {}
local makeFrame = env.CreateFrame
env.CreateFrame = function(...) local f = makeFrame(...); frames[#frames + 1] = f; return f end
fi.load("History")
fi.load("Suffix")
fi.load("Disenchant/NoDE")
fi.load("Disenchant")
local before = #frames
fi.load("Deals")
local runner = frames[before + 1]
local H, DL = fi.History, fi.Deals
local DAY = 86400
local function point(id, t, m, q, s)
  local it = realm.items[id]
  if not it then it = { h = {} }; realm.items[id] = it end
  local h = it.h
  h[#h + 1], h[#h + 2], h[#h + 3], h[#h + 4] = t, m, q, s or 0
  if q > 0 then it.mkt, it.seen, it.qty = m, t, q end
  return it
end
local function raw(id)
  for _, d in ipairs(DL.last.raw) do if d.id == id then return d end end
end
local function scan(id, book)
  local qty = 0
  for i = 2, #book, 2 do qty = qty + book[i] end
  H.Record(realm, id, NOW, book[1], book[1], qty, #book / 2, H.Depth(book, 10))
end
-- an item seen on a few days out of 30 at these prices (one listed, two scans a day)
local function seldom(id, prices, from)
  for k, p in ipairs(prices) do
    local t = NOW - (from - 3 * k) * DAY
    point(id, t, p, 1, 0); point(id, t + 3600, p, 1, 0)
  end
end
for d = 0, 29 do realm.scanDays[math.floor((NOW - d * DAY) / DAY)] = true end

-- 1. opus #8: a vendor pays 20g, the AH usually has it at 6g, one listed at 4g
vendor[5001] = 200000
seldom(5001, { 60000, 60000, 60000, 60000, 60000, 60000, 60000, 60000 }, 30)
scan(5001, { 40000, 1 })
-- 2. opus #9: usual 100g, typical low 60g; 54g and 60g listed: a 5.6% margin
seldom(5002, { 1000000, 1000000, 600000, 1000000, 1000000, 1000000, 1000000, 1000000, 1000000 }, 30)
scan(5002, { 540000, 1, 600000, 1 })
-- 3. neon C7: 2 listed at 50g on every scan for a week (4 scans a day), none ever sold;
-- then 1 at 20g under them
for k = 7 * 6, 1, -1 do point(5003, NOW - k * 4 * 3600, 500000, 2, 0) end
scan(5003, { 200000, 1, 500000, 2 })
-- 4. seen on 4 days of the last week (two scans 2 hours apart each day), none sold
for _, back in ipairs({ 6.5, 5.5, 4.5, 3.5 }) do
  local t = NOW - back * DAY
  point(5004, t, 1000000, 1, 0); point(5004, t + 7200, 1000000, 1, 0)
end
scan(5004, { 500000, 1 })

DL:Find(NOW)
local d = raw(5001)
assert(d and d.kind == "Vendor" and d.profit == 160000, "the vendor's 20g beats the rare find's relist")
d = raw(5002)
assert(d and d.kind == "Rare" and d.relist == 599999, "the rare find relists under the 60g one")
assert(#DL:Filter({ d }, 0.05) == 1 and #DL:Filter({ d }, 0.50) == 0, "a 5.6% rare find isn't listed at Min margin 50%")
assert(raw(5003) == nil, "listed on every day with no buyers: not a rare find")
d = raw(5004)
assert(d and d.kind == "Rare", "a seldom-listed find")
local slow
for _, r in ipairs(d.risks) do if r.key == "slow" then slow = r end end
assert(slow and slow.why:find("none seen selling", 1, true), "none sold in a week is flagged on a rare find")

-- pop-ups: after a scan, one for the best new rare find, saying what it makes
local function afterScan()
  fi:Fire("FI_SCAN_DONE")
  for _ = 1, 10 do if DL.job then runner.OnUpdate(runner) end end
end
afterScan()
assert(#toasts == 1 and toasts[1].title:find("Rare find", 1, true), "one rare find pop-up")
assert(toasts[1].body:find("margin", 1, true) and not toasts[1].body:find("under", 1, true),
  "it says the margin, not how far under the usual price: " .. toasts[1].body)
afterScan()
for _, t in ipairs(toasts) do
  assert(t.title:find("Rare find", 1, true) or not t.body:find("Item500[24]"), "the rare find doesn't pop up again as a deal")
end
assert(#toasts == 2 and not toasts[2].body:find("Item500[24]"), "the second pop-up is the other deals only")
print("ok")
