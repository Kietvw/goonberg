-- Packed history inspection: H.FirstTime and H.HasHistory read packed "hs" without
-- unpacking, including "!" tokens, and Sync's login historyDepth check keeps items packed.
local events = {}
local now = 1700000000
local realm = { items = {} }
local fi = {
  db = { realms = { home = realm }, repairedImports = true },
  settings = { guildSync = true },
  version = "0.66.0",
  Number = tostring,
  Print = function() end,
  WorkUntil = function() return math.huge end,
}
function fi:Market() return realm end
function fi:Realm() return realm end
function fi:Me() return "Tester" end
function fi:On(event, fn)
  events[event] = events[event] or {}
  table.insert(events[event], fn)
end
function fi:Fire(event, ...)
  for _, fn in ipairs(events[event] or {}) do fn(event, ...) end
end

time = function() return now end
GetTime = function() return 100 end
debugprofilestop = function() return 0 end
IsInGuild = function() return true end
local timers = {}
C_Timer = {
  After = function(delay, fn) timers[#timers + 1] = { delay = delay, fn = fn } end,
  NewTicker = function() end,
}
C_ChatInfo = {
  RegisterAddonMessagePrefix = function() end,
  SendAddonMessage = function() end,
}
CreateFrame = function()
  local f = {}
  function f:Hide() end
  function f:Show() end
  function f:SetScript() end
  return f
end

assert(loadfile("History.lua"))("GT", fi)
local H = fi.History

-- Normal packed history, float "!" token, explicit integer "!" token, empty string,
-- unpacked history, empty unpacked history, and item with no history.
local tNormal = now - 10 * 86400
local tFloat = now - 12 * 86400 + 0.5
local tBangInt = now - 8 * 86400

local packedNormal = { mkt = 500, hs = H.Pack({ tNormal, 500, 10, 0, tNormal + 3600, 520, 8, 2 }) }
local packedFloat = { mkt = 400, hs = H.Pack({ tFloat, 400, 5, 0, tFloat + 7200, 410, 4, 1 }) }
local packedBangInt = { mkt = 300, hs = "!" .. tostring(tBangInt) .. ",8c,3,0" }
local packedEmpty = { mkt = 200, hs = "" }
local unpackedItem = { mkt = 100, h = { now - 5 * 86400, 100, 2, 0 } }
local unpackedEmpty = { mkt = 100, h = {} }
local noHistory = { mkt = 100 }

realm.items[1] = packedNormal
realm.items[2] = packedFloat
realm.items[3] = packedBangInt
realm.items[4] = packedEmpty
realm.items[5] = unpackedItem
realm.items[6] = unpackedEmpty
realm.items[7] = noHistory

-- Verify packedFloat actually starts with a "!" token
assert(rawget(packedFloat, "hs"):sub(1, 1) == "!", "float timestamp encoded with ! prefix")

H.WatchPacked()

-- H.FirstTime matches unpacked first timestamp for every packed item
assert(H.FirstTime(packedNormal) == H.Unpack(rawget(packedNormal, "hs"))[1], "FirstTime matches normal packed")
assert(H.FirstTime(packedNormal) == tNormal, "FirstTime exact value for normal packed")
assert(H.FirstTime(packedFloat) == H.Unpack(rawget(packedFloat, "hs"))[1], "FirstTime matches ! float packed")
assert(H.FirstTime(packedFloat) == tFloat, "FirstTime exact value for ! float packed")
assert(H.FirstTime(packedBangInt) == H.Unpack(rawget(packedBangInt, "hs"))[1], "FirstTime matches ! integer packed")
assert(H.FirstTime(packedBangInt) == tBangInt, "FirstTime exact value for ! integer packed")
assert(H.FirstTime(packedEmpty) == nil, "FirstTime nil for empty hs")
assert(H.FirstTime(unpackedItem) == now - 5 * 86400, "FirstTime reads unpacked h[1]")
assert(H.FirstTime(unpackedEmpty) == nil, "FirstTime nil for empty h")
assert(H.FirstTime(noHistory) == nil, "FirstTime nil when no history")

-- H.HasHistory results
assert(H.HasHistory(packedNormal) == true, "HasHistory true for normal packed")
assert(H.HasHistory(packedFloat) == true, "HasHistory true for ! float packed")
assert(H.HasHistory(packedBangInt) == true, "HasHistory true for ! integer packed")
assert(H.HasHistory(packedEmpty) == false, "HasHistory false for empty hs")
assert(H.HasHistory(unpackedItem) == true, "HasHistory true for unpacked h")
assert(H.HasHistory(unpackedEmpty) == false, "HasHistory false for empty h")
assert(H.HasHistory(noHistory) == false, "HasHistory false when no history")

-- None of the packed items were unpacked by FirstTime or HasHistory
assert(rawget(packedNormal, "h") == nil and rawget(packedNormal, "hs") ~= nil, "packedNormal stayed packed")
assert(rawget(packedFloat, "h") == nil and rawget(packedFloat, "hs") ~= nil, "packedFloat stayed packed")
assert(rawget(packedBangInt, "h") == nil and rawget(packedBangInt, "hs") ~= nil, "packedBangInt stayed packed")
assert(rawget(packedEmpty, "h") == nil and rawget(packedEmpty, "hs") == "", "packedEmpty stayed packed")

-- Now test Sync.lua's login historyDepth(200) against 250 packed items
realm.items = {}
for id = 1, 250 do
  realm.items[id] = { mkt = 100, qty = 5, hs = H.Pack({ now - 10 * 86400, 100, 5, 0 }) }
end
H.WatchPacked()

assert(loadfile("Sync.lua"))("GT", fi)
fi:Fire("PLAYER_LOGIN")
for _, t in ipairs(timers) do
  if t.delay == 15 then t.fn() end
end

assert(not fi.Sync.wantHistory, "250 old items reaches depth limit 200 without requesting history")
for id = 1, 250 do
  assert(rawget(realm.items[id], "h") == nil, "Sync login historyDepth did not unpack item " .. id)
end

-- With fewer than 200 old items, login requests history and still leaves items packed
timers = {}
realm.items = {}
for id = 1, 3 do
  realm.items[id] = { mkt = 100, qty = 5, hs = H.Pack({ now - 10 * 86400, 100, 5, 0 }) }
end
H.WatchPacked()
fi.Sync.wantHistory = nil
fi:Fire("PLAYER_LOGIN")
for _, t in ipairs(timers) do
  if t.delay == 15 then t.fn() end
end

assert(fi.Sync.wantHistory == true, "3 old items is under 200 so newcomer history is requested")
for id = 1, 3 do
  assert(rawget(realm.items[id], "h") == nil, "item " .. id .. " still packed after login historyDepth")
end
