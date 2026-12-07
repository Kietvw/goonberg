-- The Overview builder looks at the clock every 5 items (it was 25), and builds the
-- same rows as building it in one go (opus-perf-open #4).
local fi, env = dofile("tools/tests/addon.lua")
local DAY, HR = 86400, 3600
local now = 20000 * DAY
env.time = function() return now end
local frames = {}
local make = env.CreateFrame
env.CreateFrame = function(...) local f = make(...); frames[#frames + 1] = f; return f end
local realm = { items = {}, lastScan = now }
function fi:Realm() return realm end
function fi:Market() return realm end
function fi:Category() return "Trade Goods" end
fi.Pack = { Walk = function(_, _, _, it) return it end }
fi.load("History")
local H = fi.History
local builder = frames[1]
assert(builder and builder.OnUpdate)

for id = 1, 2000 do
  local h = {}
  for k = 0, 5 do
    local n = #h
    h[n + 1], h[n + 2], h[n + 3], h[n + 4] = now - (6 - k) * HR, 100 + id, 100 - k * (id % 7), k > 0 and (id % 7) or 0
  end
  realm.items[id] = { h = h, mkt = 100 + id, qty = h[#h - 1], seen = now - HR, cnt = 1 }
end
local sync = H.Overview(realm, now)
H.cache = nil

-- every clock reading is past the slice's end
fi.WorkUntil = function() return 0 end
env.debugprofilestop = function() return 1 end
local ready = 0
fi:On("FI_OVERVIEW_READY", function() ready = ready + 1 end)
local _, building = H.OverviewAsync(realm, now)
assert(building and H.building)
builder:OnUpdate()
assert(H.building.i == 5, "a slice ran " .. H.building.i .. " items past its time")
local slices = 1
while H.building do builder:OnUpdate(); slices = slices + 1 end
assert(ready == 1 and slices == 401)

local async = H.cache
assert(#async.rows == #sync.rows and async.listed == sync.listed and async.gold7 == sync.gold7)
local byId = {}
for _, r in ipairs(sync.rows) do byId[r.id] = r end
for _, r in ipairs(async.rows) do
  local s = byId[r.id]
  for _, k in ipairs({ "price", "qty", "sold7", "soldPerDay", "c1", "c6", "onAH" }) do assert(r[k] == s[k], k) end
end
print("ok")
