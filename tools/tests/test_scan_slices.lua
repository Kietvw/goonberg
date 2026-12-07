-- Saving a scan in slices: the pass over every item starts the frame after the last
-- auction is read (not on top of that frame's reading), and items found gone are
-- written one budget check at a time (it used to be every 50).
local now = 1800000000
local realm = { items = {}, index = {} }
local fi = { db = {}, settings = {}, ahOpen = true, ahMarket = "home" }
local frames, listeners = {}, {}
function fi:Market() return realm end
function fi:On(event, fn)
  listeners[event] = listeners[event] or {}
  table.insert(listeners[event], fn)
end
function fi:Fire(event, ...)
  for _, fn in ipairs(listeners[event] or {}) do fn(event, ...) end
end
function fi:WorkUntil() return 0 end -- every budget check ends the frame's slice
function fi:CutRate() return 0.05 end
fi.Number = tostring
function fi:Print() end
function fi.GetItemInfoInstant() return nil, nil, nil, nil, nil, 7 end
-- luacheck: push ignore 111 121 122
time, GetTime, debugprofilestop = function() return now end, function() return now end, function() return 1 end
C_Timer = { After = function() end }
CreateFrame = function()
  local f = { Hide = function(self) self.shown = false end, Show = function(self) self.shown = true end,
    SetScript = function(self, key, fn) self[key] = fn end }
  frames[#frames + 1] = f
  return f
end
local auctions = { { 1, 5, 100 }, { 2, 5, 100 } }
C_AuctionHouse = {
  ReplicateItems = function() end, GetNumReplicateItems = function() return #auctions end,
  GetReplicateItemInfo = function(i)
    local a = auctions[i + 1]
    return nil, nil, a[2], nil, nil, nil, nil, nil, nil, a[2] * a[3], nil, nil, nil, nil, nil, nil, a[1]
  end,
  GetReplicateItemTimeLeft = function() return 3 end,
}
-- luacheck: pop
for _, file in ipairs({ "History.lua", "Suffix.lua", "Resets.lua", "Scanner.lua" }) do
  assert(loadfile(file))("GT", fi)
end
local H, S = fi.History, fi.Scanner
-- 60 items listed before, gone now
for id = 100, 159 do H.Record(realm, id, now - 3600, 100, 100, 4, 1) end
realm.lastScan, realm.fullItems = now - 3600, 60

local gone, perFrame = 0, {}
local recordGone = H.RecordGone
H.RecordGone = function(...) gone = gone + 1; return recordGone(...) end
fi.db.lastFullScan, fi.db.lastScanRequest = 0, 0
S:Start(true)
fi:Fire("REPLICATE_ITEM_LIST_UPDATE")
local function frame()
  for _, f in ipairs(frames) do if f.shown and f.OnUpdate then f:OnUpdate(0) end end
end
frame() -- reads both auctions
assert(S.fin and not S.fin.ready and #S.fin.gone == 0, "the pass over every item ran in the reading frame")
frame()
assert(S.fin.ready and #S.fin.gone == 60, "the pass over every item gets a frame of its own")
for _ = 1, 500 do
  local before = gone
  frame()
  perFrame[#perFrame + 1] = gone - before
  if S.state == "idle" then break end
end
assert(S.state == "idle" and gone == 60)
for _, n in ipairs(perFrame) do assert(n <= 1, "more than one gone item past the budget") end
assert(realm.items[100].qty == 0 and realm.items[1].qty == 5 and realm.lastFull == now)
print("ok")
