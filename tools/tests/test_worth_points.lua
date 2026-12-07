-- The net worth line keeps a point about every hour you play. It used to move its newest
-- point to every new record, so the hour never passed and a whole session left one.
local fi, env = dofile("tools/tests/addon.lua")
local start = 1700000000
local now = start
env.time = function() return now end
env.GetMoney = function() return 100000 end
env.UnitName = function() return "Main" end
env.C_Timer = { After = function() end }
local home = {}
fi.db = { gold = {} }
function fi:Market() return home end
function fi:Debounce() end
function fi:ValuePrice() return nil end
function fi:CutRate() return 0.05 end
fi.LastBag = function() return -1 end
fi.load("Portfolio")
local P = fi.Portfolio
P:SaveGold()

-- a 5-hour session, recorded every 2 minutes
for i = 0, 150 do
  now = start + i * 120
  P:Record()
end
local h = P:History(0)
assert(#h >= 5, ("a 5-hour session kept %d point(s)"):format(#h))
assert(#h <= 7, ("too many points: %d"):format(#h))
assert(P:WorthAt(start + 4 * 3600) ~= nil, "no point in the session's first four hours")
-- the newest point is always the latest record
assert(h[#h][1] == now)
-- points are at least about an hour apart (apart from the newest, which follows you)
for i = 2, #h - 1 do assert(h[i][1] - h[i - 1][1] >= 3600 - 120) end
-- one character's own line too
assert(#P:History(0, "Main") >= 5)
print("ok")
