-- Numbers from guildmates and ledger partners are range-checked before use.
local fi, env = dofile("tools/tests/addon.lua")
local now = 1700000000
env.time = function() return now end
fi.load("History")
fi.load("Sync")
local Y = fi.Sync
assert(Y.ValidItem(19019) and not Y.ValidItem(0) and not Y.ValidItem(1.5) and not Y.ValidItem(1e9))
assert(Y.ValidPrice(1) and not Y.ValidPrice(0) and not Y.ValidPrice(1e30))
assert(Y.ValidCount(0) and not Y.ValidCount(-1) and not Y.ValidCount(1e12))

fi.load("Partner")
local P = fi.Partner
local b36 = Y.b36
local function entry(sn, t, q, g, f) return table.concat({ b36(sn), b36(t), "s", b36(q), b36(g), b36(f), "Copper Ore" }, ",") end
local e = assert(P.Decode(entry(3, now, 20, 5000, 250)))
assert(e.sn == 3 and e.q == 20 and e.g == 5000 and e.f == 250 and e.k == "sale")
assert(not P.Decode(entry(3, now + 2 * 86400, 20, 5000, 250)), "a trade from the future")
assert(not P.Decode("3,zzzzzzzzzzzzzzzzzzzz,s,1,1,1,Copper Ore"), "an absurd time")
assert(not P.Decode(entry(3, now, 20, 1e15, 0)), "more gold than exists")
assert(not P.Decode("garbage"))
