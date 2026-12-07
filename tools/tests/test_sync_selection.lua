-- What a guild scan sends: the busiest 600 changed items and the 400 heaviest found gone,
-- picked without sorting the whole market, and the gone list found without unpacking the
-- history of every item (histories are saved packed and unpack when first read).
-- The lists must be the ones the old full sort gave.
local fi, env = dofile("tools/tests/addon.lua")
local t = 1700000000
env.time = function() return t end
env.GetTime = function() return 100 end
env.C_Timer = { After = function() end, NewTicker = function() end }
fi.settings = {}
fi.load("History")
fi.load("Sync")
local H, Y = fi.History, fi.Sync
local b36 = Y.b36

-- The old code, as it was, for comparison
local function byWeight(a, b) return a[3] > b[3] end
local function oldGone(t0, realm)
  local list = {}
  for id, it in pairs(realm.items) do
    local h = it.h
    local n = h and #h or 0
    if n >= 8 and h[n - 3] == t0 and h[n - 1] == 0 and h[n - 5] > 0 and t0 - h[n - 7] < 86400 then
      list[#list + 1] = { id, it, (it.mkt or 0) * h[n - 5] }
    end
  end
  table.sort(list, byWeight)
  local entries, ids = {}, {}
  for i = 1, math.min(400, #list) do entries[i], ids[i] = b36(list[i][1]), list[i][1] end
  return entries, ids
end
local function oldScan(t0, keep, realm)
  local list = {}
  for id, it in pairs(realm.items) do
    if it.seen == t0 and it.mkt and (it.qty or 0) > 0 and (not keep or keep(id, it)) then list[#list + 1] = { id, it, it.mkt * it.qty } end
  end
  table.sort(list, byWeight)
  local entries, ids = {}, {}
  for i = 1, math.min(600, #list) do
    local id, it = list[i][1], list[i][2]
    entries[i] = table.concat({ b36(id), b36(it.mkt), b36(it.min or it.mkt), b36(it.qty), b36(it.cnt or 1) }, ",")
    ids[i] = id
  end
  return entries, ids
end

-- A market: 450 items this session's scan found gone at t (more than the 400 sent),
-- one saved before goneAt existed (packed, gone at t), one gone at t but listed last
-- over a day before, and 600 packed bystanders that weren't gone at t.
local function market()
  local realm = { items = {} }
  fi.db = { realms = { home = realm } }
  for id = 1, 450 do
    H.Record(realm, id, t - 900, 1000 + id * 7, 1000 + id * 7, 5, 1)
    assert(H.RecordGone(realm, id, t))
    assert(realm.items[id].goneAt == t)
  end
  -- saved by an older version: no goneAt, history still packed
  realm.items[5000] = { mkt = 999999, qty = 0, seen = t - 1800,
    hs = H.Pack({ t - 1800, 999999, 3, 0, t, 0, 0, 0 }) }
  -- gone at t, but its last listing is from 2 days ago: nobody counts that as listed
  H.Record(realm, 5001, t - 2 * 86400, 5000000, 5000000, 9, 1)
  assert(H.RecordGone(realm, 5001, t))
  for id = 6000, 6599 do
    local kind = id % 3
    if kind == 0 then -- listed in this scan
      realm.items[id] = { mkt = 500, min = 450, qty = 4, seen = t, hs = H.Pack({ t - 900, 500, 4, 0, t, 500, 4, 0 }) }
    elseif kind == 1 then -- sold out long ago, by this version
      realm.items[id] = { mkt = 700, qty = 0, seen = t - 9 * 86400, goneAt = t - 8 * 86400,
        hs = H.Pack({ t - 9 * 86400, 700, 2, 0, t - 8 * 86400, 0, 0, 0 }) }
    else -- only ever imported
      realm.items[id] = { mkt = 300, imported = t - 3 * 86400, hs = H.Pack({ t - 3 * 86400, 300, 1, -1 }) }
    end
  end
  H.WatchPacked()
  return realm
end

local realm = market()
local entries, ids = Y.GoneEntries(t, realm)
for id = 6000, 6599 do
  assert(rawget(realm.items[id], "h") == nil, "a bystander's history was unpacked: " .. id)
end
local oe, oi = oldGone(t, market())
assert(#ids == 400 and #oi == 400, "400 gone items are sent")
for i = 1, 400 do
  assert(ids[i] == oi[i] and entries[i] == oe[i], "the gone list differs at " .. i)
end
assert(ids[1] == 5000, "an older save's item found gone at t is still sent")
for _, id in ipairs(ids) do assert(id ~= 5001, "listed over a day before isn't news") end

-- The busiest 600 of 2,000 changed items, with many equal weights: the same weights in
-- the same order as the old full sort, the same items wherever the weights differ, and
-- equal weights in item ID order.
local scanRealm = { items = {} }
for id = 1, 2000 do
  local q = 1 + (id * 7) % 13
  scanRealm.items[id * 3] = { mkt = 100 * (1 + (id * 11) % 17), min = 90, qty = q, cnt = 2, seen = t }
end
scanRealm.items[99999] = { mkt = 1, qty = 5, seen = t - 60 } -- an older scan's
local function weightOf(realmX, id) local it = realmX.items[id]; return it.mkt * it.qty end
local function check(keep)
  local ne, ni = Y.ScanEntries(t, keep, scanRealm)
  local oe2, oi2 = oldScan(t, keep, scanRealm)
  assert(#ni == #oi2, "as many items sent")
  -- the reference: every candidate sorted by weight, then item ID
  local all = {}
  for id, it in pairs(scanRealm.items) do
    if it.seen == t and (not keep or keep(id, it)) then all[#all + 1] = id end
  end
  table.sort(all, function(a, b)
    local wa, wb = weightOf(scanRealm, a), weightOf(scanRealm, b)
    return wa > wb or (wa == wb and a < b)
  end)
  local last = weightOf(scanRealm, ni[#ni])
  local oldSet, newSet = {}, {}
  for i = 1, #ni do
    assert(ni[i] == all[i], "not the busiest in order at " .. i)
    assert(weightOf(scanRealm, ni[i]) == weightOf(scanRealm, oi2[i]), "a different weight at " .. i)
    local e = ne[i]
    assert(e == table.concat({ b36(ni[i]), b36(scanRealm.items[ni[i]].mkt), b36(90), b36(scanRealm.items[ni[i]].qty), b36(2) }, ","))
    oldSet[oi2[i]], newSet[ni[i]] = true, true
  end
  -- (with equal weights at the cut, the old sort let any of them in)
  for id in pairs(oldSet) do assert(newSet[id] or weightOf(scanRealm, id) == last) end
  return #ni
end
assert(check(nil) == 600)
assert(check(function(id) return id % 2 == 0 end) == 600)
assert(check(function(id) return id < 600 end) == 199, "fewer than 600: all of them")
assert(#Y.ScanEntries(t + 1, nil, scanRealm) == 0)
print("ok")
