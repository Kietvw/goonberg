-- Loot drop chances and a run's worth (opus-math-arb #4, #6, H).
local fi, env = dofile("tools/tests/addon.lua")
local now = 1800000000
env.time = function() return now end
local realm = { lastScan = 100, items = {} }
fi.db = { loot = { enc = {}, trash = {}, seen = {}, bossNpc = {} } }
function fi:Realm() return realm end
function fi:ItemName() end
local items = {}
function fi:Item(id) return items[id] end
function fi.GetItemInfo(id)
  return "Item " .. id, nil, 3, nil, 30, nil, nil, nil, "INVTYPE_HEAD", nil, 0, 4, nil, 2
end
fi.load("Loot")
local L = fi.Loot
local G = 10000
local function rows()
  L.cache = nil
  local out = {}
  for _, r in ipairs(L:Rows()) do out[r.id] = r end
  return out
end

-- --- #4: one kill can't make an unlisted drop 100% -----------------------------------
-- a boss with item 1 (listed 10%) and item 2 (no listed chance), both 200g; one kill
-- that dropped both
L.sources = { { name = "Boss", key = "b", instance = "Dungeon", items = { 1, 2 }, listed = { [1] = 0.1 } } }
items[1] = { mkt = 200 * G, qty = 3 }
items[2] = { mkt = 200 * G, qty = 3 }
fi.db.loot.enc.b = { n = "Boss", i = "Dungeon", k = 1, d = { [1] = 1, [2] = 1 } }
local r = rows()
assert(math.abs(r[1].chance - 3 / 21) < 1e-9, "the listed one keeps its prior")
assert(r[2].chance < 0.5, "one lucky drop read as " .. r[2].chance)
assert(math.abs(r[2].chance - 2 / 21) < 1e-9 and r[2].uncertain)
-- a run's worth: not 228.6g; the guessed one is left out
local dg = L:Dungeons(L:Rows())[1]
assert(math.abs(dg.perClear - r[1].perKill) < 1e-6, "worth per run: " .. dg.perClear / G)
-- with enough kills it counts, at a chance shrunk toward 5%
fi.db.loot.enc.b = { n = "Boss", i = "Dungeon", k = 10, d = { [1] = 1, [2] = 5 } }
r = rows()
assert(not r[2].uncertain and math.abs(r[2].chance - 6 / 30) < 1e-9)
dg = L:Dungeons(L:Rows())[1]
assert(math.abs(dg.perClear - r[1].perKill - r[2].perKill) < 1e-6)
-- never seen to drop: still none (not a made-up chance)
fi.db.loot.enc.b = { n = "Boss", i = "Dungeon", k = 10, d = { [1] = 1 } }
assert(rows()[2].chance == 0)

-- --- #6: a rare spawn isn't up every run ------------------------------------------------
fi.db.loot.enc = {}
L.sources = {
  { name = "Boss", key = "b", instance = "Dungeon", items = { 1 }, listed = { [1] = 0.1 } },
  { name = "Bruegal", key = "r", instance = "Dungeon", items = { 3 }, listed = { [3] = 0.5 }, rare = true },
}
items[3] = { mkt = 100 * G, qty = 3 }
r = rows()
assert(r[3].rareSpawn and r[3].perKill == 50 * G)
dg = L:Dungeons(L:Rows())[1]
assert(math.abs(dg.perClear - 20 * G) < 1e-6, "a rare spawn counted every run: " .. dg.perClear / G)
assert(dg.perRare == 50 * G)

print("ok")
