-- Auctionator import skip: login import avoids GetPriceHistory when every item's
-- newest day is already in importSeen, imports an item with a newer day, and a
-- manual import reads every item.
local realm = { items = {}, importSeen = {} }
local fi = {
  db = {},
  settings = {},
  Number = tostring,
  Print = function() end,
  WorkUntil = function() return math.huge end,
}
function fi:Market() return realm end
function fi:Realm() return realm end
function fi:On() end
function fi:Fire() end

time = function() return 1700000000 end
debugprofilestop = function() return 0 end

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
local beforeImport = #frames
assert(loadfile("Import.lua"))("GT", fi)
local worker = frames[beforeImport + 1]
local I = fi.Import

local calls = {}
local db = {
  ["101"] = { h = { ["10"] = 100, ["12"] = 120 } },
  ["102"] = { h = { ["11"] = 200, ["12"] = 220 } },
  ["103"] = { h = { ["10"] = 300, ["12"] = 330 } },
}
Auctionator = {
  Constants = { SCAN_DAY_0 = 1600000000 },
  Database = {
    db = db,
    GetPriceHistory = function(self, key)
      calls[key] = (calls[key] or 0) + 1
      local e = self.db[key]
      local out = {}
      for day, price in pairs((type(e) == "table" and type(e.h) == "table") and e.h or {}) do
        out[#out + 1] = { rawDay = tostring(day), minSeen = price, available = 5 }
      end
      table.sort(out, function(a, b) return tonumber(a.rawDay) > tonumber(b.rawDay) end)
      return out
    end,
  },
}

local function drain()
  while worker.shown do worker.OnUpdate(worker) end
end

-- Every item's newest day already imported: login import never calls GetPriceHistory
realm.importSeen = { ["101"] = "12", ["102"] = "12", ["103"] = "12" }
calls = {}
I:Run(false)
drain()
assert(next(calls) == nil, "login import skips GetPriceHistory for already-imported items")

-- One item gets a newer day: only that item calls GetPriceHistory and is imported
db["102"].h["13"] = 250
calls = {}
I:Run(false)
drain()
assert(calls["102"] == 1, "item with newer day calls GetPriceHistory once")
assert(calls["101"] == nil and calls["103"] == nil, "unchanged items still skipped")
assert(realm.importSeen["102"] == "13", "importSeen updated to newer day")
assert(realm.items[102] ~= nil and realm.items[102].mkt == 250, "newer day imported into history")

-- Next login import skips all three again
calls = {}
I:Run(false)
drain()
assert(next(calls) == nil, "subsequent login import skips all items again")

-- Manual import reads every item regardless of importSeen
calls = {}
I:Run(true)
drain()
assert(calls["101"] == 1 and calls["102"] == 1 and calls["103"] == 1, "manual import reads all items")

-- Entry with unexpected shape (no e.h table) falls back to GetPriceHistory
db["104"] = { m = 50 }
realm.importSeen["104"] = "12"
calls = {}
I:Run(false)
drain()
assert(calls["104"] == 1, "entry without e.h table falls back to GetPriceHistory")
assert(calls["101"] == nil and calls["102"] == nil and calls["103"] == nil, "unchanged items with e.h still skipped")
