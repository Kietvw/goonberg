-- A history changed in place is no longer remembered as its saved string (so the string
-- can go: neon-perf-scan #4). What's saved at logout is the same as before: the very
-- string for a history only read, the history as it is now for one changed.
local fi, env = dofile("tools/tests/addon.lua")
local DAY, HR = 86400, 3600
local now = 20000 * DAY + 15 * HR
env.time = function() return now end
local realm = { items = {} }
fi.db = { realms = { home = realm }, repairedImports = true }
function fi:Market() return realm end
fi.load("History")
local H = fi.History

local base = { now - 3 * HR, 100, 10, 0, now - 2 * HR, 110, 9, 1 }
local saved = H.Pack(base)
local function item() return { hs = saved, mkt = 110, qty = 9, seen = now - 2 * HR } end
realm.items[1] = item()                                    -- only read
realm.items[2] = item()                                    -- a scan added
realm.items[3] = item()                                    -- a guildmate's scan added
realm.items[4] = { hs = H.Pack({ now - 3 * HR, 100, 10, 0, now - HR, 120, 50, -1 }), mkt = 110, qty = 10, seen = now - 3 * HR }
H.WatchPacked()

assert(#realm.items[1].h == 8)
H.Record(realm, 2, now, 105, 105, 8, 1)
assert(H.RecordShared(realm, 3, now, 105, 105, 8, 1))
H.Record(realm, 4, now, 105, 105, 8, 1)                    -- today's daily point goes
local want = {}
for id = 2, 4 do want[id] = H.Pack(realm.items[id].h) end
assert(#realm.items[4].h == 8 and realm.items[4].h[5] == now)

H.PackAll()
assert(rawget(realm.items[1], "hs") == saved and rawget(realm.items[1], "h") == nil)
for id = 2, 4 do
  local it = realm.items[id]
  assert(rawget(it, "h") == nil and rawget(it, "hs") == want[id], "item " .. id .. " saved wrong")
end
assert(H.Unpack(rawget(realm.items[2], "hs"))[9] == now)
print("ok")
