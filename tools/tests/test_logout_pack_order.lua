-- Histories are packed after every other PLAYER_LOGOUT handler (Portfolio values what
-- you hold from them at logout), with handlers run in the order they were added, as
-- Core.lua's dispatcher does (neon-perf-open Finding 3).
local fi = dofile("tools/tests/addon.lua")
local realm = { items = {} }
fi.db = { realms = { home = realm }, repairedImports = true }
function fi:Market() return realm end
function fi:Realm() return realm end
fi.load("History")
local H = fi.History
local now = 20000 * 86400
local saved = H.Pack({ now - 7200, 100, 5, 0, now - 3600, 110, 4, 1 })
realm.items[1] = { mkt = 110, hs = saved }        -- saved packed, not read yet
realm.items[2] = { mkt = 50, h = { now, 50, 3, 0 } } -- new this session
H.WatchPacked()

-- a module loaded after History.lua (Portfolio.lua) values held items at logout
local seen = {}
fi:On("PLAYER_LOGOUT", function()
  for id, it in pairs(realm.items) do seen[id] = it.h and #it.h or 0 end
end)

fi:Fire("PLAYER_LOGIN")
fi:Fire("PLAYER_LOGOUT")
assert(seen[1] == 8, "the logout handler found a packed history it had to unpack again")
assert(seen[2] == 4, "the logout handler found no history for an item new this session")
for id = 1, 2 do
  local it = realm.items[id]
  assert(rawget(it, "h") == nil and type(rawget(it, "hs")) == "string", "item " .. id .. " saved unpacked")
end
assert(rawget(realm.items[1], "hs") == saved, "an unchanged history is saved as the string it came from")
assert(H.Unpack(rawget(realm.items[2], "hs"))[2] == 50)

-- a second PLAYER_LOGIN (tests fire it more than once) doesn't pack twice
fi:Fire("PLAYER_LOGIN")
local n = 0
local packAll = H.PackAll
H.PackAll = function() n = n + 1; return packAll() end
fi:Fire("PLAYER_LOGOUT")
assert(n == 1)
print("ok")
