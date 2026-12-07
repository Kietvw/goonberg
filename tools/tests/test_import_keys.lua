-- Auctionator import: the same keys are read as before (plain item IDs only, never an
-- empty key), at least one item a frame and none past the frame's share once it's used,
-- and the list of keys is let go when the import ends.
local realm = { items = {}, importSeen = {} }
local clockNow, stopAt = 0, math.huge
local fi = { db = {}, settings = {}, Number = tostring, Print = function() end }
function fi:WorkUntil() return stopAt end
function fi:Market() return realm end
function fi:On() end
function fi:Fire() end
time = function() return 1700000000 end
debugprofilestop = function() return clockNow end
local frames = {}
CreateFrame = function()
  local f = { shown = false }
  function f:Hide() self.shown = false end
  function f:Show() self.shown = true end
  function f:SetScript(ev, fn) self[ev] = fn end
  frames[#frames + 1] = f
  return f
end
assert(loadfile("History.lua"))("GT", fi)
local before = #frames
assert(loadfile("Import.lua"))("GT", fi)
local worker, I = frames[before + 1], fi.Import

local keys = { "101", "102", "", "12a", "-5", " 12", "0012", "1.5", "1e3", "0x10", "103 ", "g:1:2", "p:3",
  "104", "99999999" }
local db = {}
for _, k in ipairs(keys) do db[k] = { h = { ["10"] = 100 } } end
db[7] = { h = { ["10"] = 100 } } -- (not a string)
local read = {}
Auctionator = {
  Constants = { SCAN_DAY_0 = 1600000000 },
  Database = {
    db = db,
    GetPriceHistory = function(_, key)
      read[#read + 1] = key
      return { { rawDay = "10", minSeen = 100, available = 5 } }
    end,
  },
}

-- which keys the old code took
local want = {}
for key in pairs(db) do
  if type(key) == "string" and key:match("^%d+$") then want[key] = true end
end
I:Run(true)
local n = 0
for _, k in ipairs(I.keys) do assert(want[k], "took key " .. k); n = n + 1 end
local m = 0
for _ in pairs(want) do m = m + 1 end
assert(n == m and m == 5, "the same keys as before")

-- the frame's share already used up: still one item a frame, never more
stopAt, clockNow = 0, 1
local frames0 = 0
while worker.shown do
  local was = #read
  worker.OnUpdate(worker)
  frames0 = frames0 + 1
  assert(#read - was <= 1, "more than one item past the frame's share")
end
assert(frames0 == 5 and #read == 5, "one item a frame")
assert(I.keys == nil and not I.running, "the key list is let go once the import is done")
assert(realm.items[101] and realm.items[104] and realm.items[12] and not realm.items[0])
print("ok")
