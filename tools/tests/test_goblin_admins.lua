-- Goonberg admins: a one-word entry ("yoit") is that character on any realm; a two-word
-- entry ("claude sub") needs both words, whether WoW writes "Claude Sub" or "Claude-Sub".
-- Grants are checked against the sender exactly as WoW gave it, never the first name.
local fi, env = dofile("tools/tests/addon.lua")
fi.load("Casino")
fi.load("Slots")
fi.load("Goblins")
local GB = fi.Goblins or fi.GB
assert(GB, "no goblins table")
assert(GB.IsAdmin("Claude Sub"))
assert(GB.IsAdmin("Claude-Sub"))
assert(GB.IsAdmin("Claude Sub-Doomhowl"))
assert(GB.IsAdmin("claude  sub"))
assert(not GB.IsAdmin("Claude"))
assert(not GB.IsAdmin("Claude Other"))
assert(not GB.IsAdmin("Claude-Other"))
assert(not GB.IsAdmin("Subby Claude"))
assert(GB.IsAdmin("Yoit") and GB.IsAdmin("Yoit-Realm") and GB.IsAdmin("Yoit Realm"))
assert(not GB.IsAdmin("Yoitt") and not GB.IsAdmin(""))

-- this character: UnitName may be "Claude Sub", or just "Claude" with the realm apart
env.UnitName = function() return "Claude Sub" end
assert(GB.IsAdmin(GB.MeFull()))
env.UnitName = function() return "Claude" end
env.GetRealmName = function() return "Sub" end
assert(GB.MeFull() == "Claude-Sub" and GB.IsAdmin(GB.MeFull()))
env.GetRealmName = function() return "Other" end
assert(not GB.IsAdmin(GB.MeFull()))

-- the receiving side: a grant from the admin lands, one from another Claude doesn't
fi.db, fi.settings = {}, {}
local t = 0
local m = GB.Market.New("Lou", function() end, function() return t end)
local before = GB:Points()
m:OnMessage("Claude Sub", "GP:Lou:500:aa0001")
assert(GB:Points() == before + 500, "grant from Claude Sub was dropped")
m:OnMessage("Claude-Sub", "GP:Lou:250:aa0002")
assert(GB:Points() == before + 750, "grant from Claude-Sub was dropped")
m:OnMessage("Claude Other", "GP:Lou:999:aa0003")
m:OnMessage("Claude", "GP:Lou:999:aa0004")
assert(GB:Points() == before + 750, "a grant from a different Claude was accepted")
m:OnMessage("Yoit Bert", "GP:Lou:5:aa0005")
assert(GB:Points() == before + 755, "grant from Yoit was dropped")
m:OnMessage("Claude Sub", "GP:Lou:500:aa0001") -- the same nonce again: once only
assert(GB:Points() == before + 755)
print("ok")
