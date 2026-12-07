-- The Goonberg Index with guild sync. A guildmate's scan only brings the items that
-- changed: with 25 steady items and 2 of them up 20%, the receiver's index moved +20%
-- (the 2 movers alone), and the 23 unchanged ones then dropped out of the next scan of
-- our own too (last seen before the guild scan). Now: about +1.5%, and all 25 count.
-- Also: a received scan is saved over several frames, in order, each judged against the
-- one saved before it, and none is lost when leaving the world.
local base = 1800000000
local now = base
local realm, neutral = { items = {}, index = {} }, { items = {}, index = {} }
local fi = { db = {}, settings = {}, ahOpen = true, ahMarket = "home" }
local frames, listeners = {}, {}
function fi:Market(which) return which == "neutral" and neutral or realm end
function fi:On(event, fn)
  listeners[event] = listeners[event] or {}
  table.insert(listeners[event], fn)
end
function fi:Fire(event, ...)
  for _, fn in ipairs(listeners[event] or {}) do fn(event, ...) end
end
function fi:WorkUntil() return 0 end -- every budget check ends the frame's slice
function fi:CutRate() return 0.05 end
function fi:Me() return "Me" end
fi.Number = tostring
function fi:Print() end
function fi.GetItemInfoInstant() return nil, nil, nil, nil, nil, 7 end -- (not gear)

-- luacheck: push ignore 111 121 122
time, GetTime, debugprofilestop = function() return now end, function() return now end, function() return 1 end
IsInGuild = function() return true end
C_Timer = { After = function() end, NewTicker = function() end }
CreateFrame = function()
  local f = { Hide = function(self) self.shown = false end, Show = function(self) self.shown = true end,
    SetScript = function(self, key, fn) self[key] = fn end }
  frames[#frames + 1] = f
  return f
end
local auctions = {}
C_AuctionHouse = {
  ReplicateItems = function() end, GetNumReplicateItems = function() return #auctions end,
  GetReplicateItemInfo = function(i)
    local a = auctions[i + 1]
    return nil, nil, a[2], nil, nil, nil, nil, nil, nil, a[2] * a[3], nil, nil, nil, nil, nil, nil, a[1]
  end,
  GetReplicateItemTimeLeft = function() return 3 end,
}
-- luacheck: pop
for _, file in ipairs({ "History.lua", "Suffix.lua", "Resets.lua", "Scanner.lua", "Sync.lua" }) do
  assert(loadfile(file))("GT", fi)
end
local H, Y = fi.History, fi.Sync
local b36 = Y.b36

local function pump(limit)
  for _ = 1, limit or 500 do
    local busy = false
    for _, f in ipairs(frames) do
      if f.shown and f.OnUpdate then f:OnUpdate(0); busy = true end
    end
    if not busy then return end
  end
  error("still busy")
end

-- Our own full scan of these items: { id, units, unit price }
local function ownScan(list)
  auctions = list
  fi.db.lastFullScan, fi.db.lastScanRequest = 0, 0
  fi.Scanner:Start(true)
  fi:Fire("REPLICATE_ITEM_LIST_UPDATE")
  pump()
  assert(fi.Scanner.state == "idle" and realm.lastScan == now)
end

-- 25 liquid items, steadily selling (30 a scan, 4 hours apart), then our scan at base
for id = 1, 25 do
  for k, q in ipairs({ 200, 170, 140, 110 }) do H.Record(realm, id, base - (5 - k) * 4 * 3600, 100, 100, q, 5) end
end
realm.lastScan, realm.lastFull = base - 4 * 3600, base - 4 * 3600
local list = {}
for id = 1, 25 do list[#list + 1] = { id, 80, 100 } end
ownScan(list)
assert(realm.lastFull == base and H.IndexLevel(realm) == 100)

-- A guildmate's scan 15 minutes later: 2 items up 20%, the other 23 unchanged (not sent)
local function guildScan(who, t, lines, extra)
  local from = who .. "-Realm"
  local tt = b36(t)
  local function say(text) fi:Fire("CHAT_MSG_ADDON", "GoonbergSync", text, "GUILD", from) end
  say("S1:" .. tt .. ":" .. b36(#lines + (extra or 0)))
  local parts = {}
  for _, l in ipairs(lines) do parts[#parts + 1] = table.concat({ b36(l[1]), b36(l[2]), b36(l[2]), b36(l[3]), b36(2) }, ",") end
  if parts[1] then say("B" .. tt .. ":" .. table.concat(parts, ";")) end
  say("E" .. tt)
end
now = base + 900
local t1 = now
guildScan("Mate", t1, { { 1, 120, 80 }, { 2, 120, 80 } })
assert(realm.lastScan == base and Y:PendingCommits() == 1, "saved over the next frames, not at once")

-- Another guildmate's scan comes in meanwhile; and an older one, already behind the first
now = base + 960
local t2 = now
guildScan("Pal", t2, { { 3, 103, 80 } })
guildScan("Old", t1 - 30, { { 4, 999, 80 } })
assert(Y:PendingCommits() == 2, "a scan older than one waiting to be saved is ignored, as it would be once saved")
pump()
assert(Y:PendingCommits() == 0)
local idx = realm.index
-- the first: all 25 at equal weight, 2 of them up 20%
local expect1 = 100 * math.exp(2 * math.log(1.2) / 25)
assert(idx[#idx - 3] == t1 and math.abs(idx[#idx - 2] - expect1) < 1e-6,
  ("the index moved %.2f%% on a guild scan, expected about +1.5%%"):format(idx[#idx - 2] - 100))
-- the second was judged against the first (its previous scan): item 3 up 3%, and items
-- 1 and 2 weigh in at their new price (120 each, against 100 for the others)
local expect2 = expect1 * math.exp(100 * math.log(1.03) / (2 * 120 + 23 * 100))
assert(idx[#idx - 1] == t2 and math.abs(idx[#idx] - expect2) < 1e-6)
assert(realm.lastScan == t2 and realm.items[4].mkt == 100, "the older scan's line was saved")

-- Our next scan: every item takes part, those the guild scans didn't bring included
local prevCount
local candidates = H.IndexCandidates
H.IndexCandidates = function(r, prev, ...)
  local n = 0
  for _ in pairs(prev) do n = n + 1 end
  prevCount = math.max(prevCount or 0, n)
  return candidates(r, prev, ...)
end
now = base + 1800
list = {}
for id = 1, 25 do list[#list + 1] = { id, 80, id <= 2 and 120 or 110 } end
ownScan(list)
H.IndexCandidates = candidates
assert(prevCount == 25, "only " .. tostring(prevCount) .. " of the 25 items took part in our own scan's index step")

-- Leaving the world (a loading screen, a logout, a /reload) saves what's waiting at once;
-- a scan with messages lost on the way is marked partial when it's saved, not before
now = base + 2600
guildScan("Mate", now, { { 5, 101, 80 } }, 3)
assert(Y:PendingCommits() == 1 and not (Y.partial and Y.partial[now]))
fi:Fire("PLAYER_LEAVING_WORLD")
assert(Y:PendingCommits() == 0 and realm.lastScan == now and realm.items[5].mkt == 101)
assert(Y.partial and Y.partial[now] and realm.liveScan ~= now)
print("ok")
