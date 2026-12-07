-- Price pack points (and daily imports) can't see sales: the time between them isn't
-- watched time, and their quantity can't make a sale look like a dip that came back.
-- With Goonberg Data, an item's sales a day are those of your own scans
-- (opus-math-deals #6, neon-math-deals C3).
local fi, env = dofile("tools/tests/addon.lua")
local DAY, SLOT, HR = 86400, 21600, 3600
local home = { items = {} }
function fi:Realm() return home end
function fi:Market() return home end
fi.settings = {}
local now = 20000 * DAY + 20 * HR
env.time = function() return now end
fi.load("History")
fi.load("Pack")
local H = fi.History
assert(H.DAILY == -1)

local DIGITS = "0123456789abcdefghijklmnopqrstuvwxyz"
local function b36(n)
  local s = ""
  repeat local r = n % 36; s = DIGITS:sub(r + 1, r + 1) .. s; n = math.floor(n / 36) until n == 0
  return s
end
-- a 6-hour pack over the last 8 days at the item's price (1000c, 100 listed)
local base = math.floor((now - 8 * DAY) / SLOT)
local function pack(ids)
  local items = {}
  for _, id in ipairs(ids) do
    local parts = { "rs,2s" }
    for k = 1, 32 do parts[#parts + 1] = b36(k) .. ",rs,2s" end
    items[id] = table.concat(parts, ";")
  end
  return { v = 2, slot = SLOT, t = now - 1800, base = base, items = items, market = "home" }
end

-- t15_packwatch: own scans twice a day, an hour apart, 10 sold between each pair, 8 days
local id = 77
for d = 7, 0, -1 do
  local t = now - d * DAY - 2 * HR
  H.Record(home, id, t, 1000, 1000, 100, 1)
  H.Record(home, id, t + HR, 1000, 1000, 90, 1)
end
local own = home.items[id]
local s1 = H.Stats(own, now)
assert(s1.sold7 == 70 and s1.watched == 7 * HR and math.abs(s1.soldPerDay - 240) < 1e-9)

assert(fi.Pack:Use("home", pack({ id, 78 }), "home", now))
local v = fi:Item(id)
assert(v ~= own and #v.h > #own.h, "the pack filled the view's history")
local s2 = H.Stats(v, now)
assert(s2.sold7 == s1.sold7, "a pack point zeroed a sale: " .. s2.sold7)
assert(s2.watched == s1.watched, "pack points counted as watched: " .. s2.watched / HR .. " h")
assert(s2.soldPerDay == s1.soldPerDay)
-- the overview's walk gives the same
local w = fi.Pack:Walk(home, id, own, now - 16 * DAY)
assert(H.Stats(w, now).soldPerDay == s1.soldPerDay)

-- an item only the pack has: sales aren't known, not 0 a day
local only = H.Stats(fi:Item(78), now)
assert(only.watched == 0 and only.soldPerDay == nil and only.sold7 == 0)
assert(H.VolumeTrend(fi:Item(78), now) == nil)

-- a pack point between a scan and the next can't fake a rebound: 100 -> 90, the pack's
-- snapshot an hour later says 100, the next scan 90
local h = { now - 3 * HR, 1000, 100, 0, now - 2 * HR, 1000, 90, 10, now - HR, 1000, 100, -1, now, 1000, 90, 0 }
assert(H.SoldAt(h, 5) == 10)
-- and the watch goes on across it: 3 hours watched, not 1
assert(H.Stats({ h = h, mkt = 1000, qty = 90, seen = now }, now).watched == 3 * HR)
print("ok")
