-- A guildmate's prices are checked before they're saved: a scan line's lowest price too
-- (a 1-copper lowest on an item worth a gold made a 949,900% flip), and each point of a
-- login catch-up or a newcomer's history against our own points of the same days.
local fi, env = dofile("tools/tests/addon.lua")
local t = 1700000000
env.time = function() return t end
env.GetTime = function() return 100 end
env.UnitName = function() return "Me" end
env.IsInGuild = function() return true end
env.C_Timer = { After = function() end, NewTicker = function() end }
fi.settings, fi.db = {}, {}
local realm = { items = {}, index = {} }
function fi:Market() return realm end
fi.load("History")
fi.load("Sync")
local H, Y = fi.History, fi.Sync
local b36 = Y.b36

local function guild(text) fi:Fire("CHAT_MSG_ADDON", "GoonbergSync", text, "GUILD", "Mate-Realm") end
local function whisper(text) fi:Fire("CHAT_MSG_ADDON", "GoonbergSync", text, "WHISPER", "Mate-Realm") end

-- what we hold, from our own scan an hour ago
local seen = t - 3600
H.Record(realm, 100, seen, 10000, 9500, 20, 4)
H.Record(realm, 104, seen, 100000, 95000, 20, 4)

local lines = {
  { 100, 10000, 1, 20 },      -- 1 copper lowest, market as we have it
  { 101, 10000, 1, 20 },      -- the same on an item we know nothing of
  { 102, 10000, 40000, 20 },  -- lowest 4x the market
  { 103, 10000, 9000, 20 },   -- fine
  { 104, 40000, 5000, 20 },   -- market within 3x of ours, lowest a 20th of ours
  { 105, 10000, 12000, 20 },  -- lowest a little over the market: a rise not confirmed yet
}
local tt = b36(t)
guild("S1:" .. tt .. ":" .. b36(#lines))
local parts = {}
for _, l in ipairs(lines) do parts[#parts + 1] = table.concat({ b36(l[1]), b36(l[2]), b36(l[3]), b36(l[4]), b36(3) }, ",") end
guild("B" .. tt .. ":" .. table.concat(parts, ";"))
guild("E" .. tt)
Y:FlushCommits()

assert(realm.items[100].min == 9500 and realm.items[100].seen == seen, "a 1-copper lowest got in")
assert(not realm.items[101], "a 1-copper lowest got in on a new item")
assert(not realm.items[102], "a lowest price 4x the market got in")
assert(realm.items[103].min == 9000 and realm.items[103].seen == t, "a good line was dropped")
assert(realm.items[104].min == 95000, "a lowest a 20th of our price got in")
assert(realm.items[105].min == 12000, "a lowest just over the market is a real one")
assert(Y.odd == 4)
assert(realm.lastScan == t and realm.lastShared.items == 2)

-- Catch-up: points far off our own of the same days are dropped, the rest merged
for k = 1, 3 do H.Record(realm, 200, t - 7200 - k * 600, 10000, 9900, 20, 3) end
Y.wantCatchup, Y.catchSince, Y.odd = true, t - 86400, 0
local function pts(list)
  local out = {}
  for _, p in ipairs(list) do out[#out + 1] = b36(p[1]) .. "," .. b36(p[2]) .. "," .. b36(p[3]) end
  return table.concat(out, ";")
end
whisper("K" .. b36(200) .. ":" .. pts({
  { t - 5000, 10000, 20 }, { t - 4000, 1000000, 20 }, { t - 3000, 10500, 2000 }, { t - 2000, 9800, 22 } }))
whisper("K" .. b36(201) .. ":" .. pts({ { t - 5000, 777, 5 }, { t - 2000, 800, 6 } }))
whisper("G2")
local h = realm.items[200].h
local found = {}
for i = 1, #h, 4 do
  assert(h[i + 1] ~= 1000000 and h[i + 2] ~= 2000, "an odd catch-up point got in")
  found[h[i]] = h[i + 1]
end
assert(found[t - 5000] == 10000 and found[t - 2000] == 9800, "good catch-up points were dropped")
assert(realm.items[200].mkt == 9800, "the newest good point is the price")
assert(#realm.items[201].h == 8 and realm.items[201].mkt == 800, "with nothing of ours near, points are kept")
assert(Y.odd == 2)

-- A newcomer's history: the same check, day by day
local today = math.floor(t / 86400)
H.Record(realm, 300, (today - 2) * 86400 + 40000, 5000, 4900, 30, 3)
Y.wantHistory, Y.odd = true, 0
whisper("H" .. b36(300) .. ":" .. table.concat({
  b36(today - 3) .. "," .. b36(250000) .. "," .. b36(30), -- 50x ours a day later: dropped
  b36(today - 1) .. "," .. b36(5200) .. "," .. b36(28),
  b36(today - 12) .. "," .. b36(90000) .. "," .. b36(30), -- nothing of ours near: kept
}, ";"))
whisper("F1")
local days = {}
local hh = realm.items[300].h
for i = 1, #hh, 4 do days[math.floor(hh[i] / 86400)] = hh[i + 1] end
assert(days[today - 3] == nil, "an odd history point got in")
assert(days[today - 1] == 5200 and days[today - 12] == 90000, "good history points were dropped")
assert(Y.odd == 1)
print("ok")
