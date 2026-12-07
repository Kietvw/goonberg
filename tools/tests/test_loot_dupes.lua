-- Loot (neon-math-arb #11, #12, nit 11):
--  - an item counts once per corpse (two loot slots of one item, or a guildmate's message
--    naming it 64 times, made more drops than kills); a chance is never over 100%, even
--    from kills saved before that
--  - a price over two weeks old is no dungeon's "most valuable drop", and sets no
--    Twink or Rare drop tag; with no usual price (FI:ValuePrice) there's no price
--  - kills of a boss of the same name in another dungeon aren't merged into this one's
local fi, env = dofile("tools/tests/addon.lua")
local now = 1800000000
env.time = function() return now end
local realm = { lastScan = 100, items = {} }
fi.db = { loot = { enc = {}, trash = {}, seen = {}, bossNpc = {} } }
function fi:Realm() return realm end
function fi:ItemName() end
function fi:Debounce() end
local items = {}
function fi:Item(id) return items[id] end
local quality = {}
function fi.GetItemInfo(id)
  -- a level 25 Bind on Equip head (a 29 bracket twink piece), or as set
  return "Item " .. id, nil, quality[id] or 3, nil, 25, nil, nil, nil, "INVTYPE_HEAD", nil, 0, 4, nil, 2
end
fi.load("Loot")
local L = fi.Loot
local G = 10000
local function rows()
  L.cache = nil
  local out = {}
  for _, r in ipairs(L:Rows()) do out[r.boss .. "/" .. r.instance .. "/" .. r.id] = r end
  return out
end

-- --- #11: one kill, one 500g item (listed 20%) named 64 times --------------------------
L.sources = { { name = "Taragaman", key = "n11520", instance = "Ragefire Chasm", items = { 1 }, listed = { [1] = 0.2 } } }
items[1] = { mkt = 500 * G, qty = 1, seen = now - 3600 }
local many = {}
for i = 1, 64 do many[i] = 1 end
assert(L:Record("Creature-0-1-2-3-11520-A", "Ragefire Chasm", "n11520", "Taragaman", many, now))
local e = fi.db.loot.enc.n11520
assert(e.k == 1 and e.d[1] == 1, "drops in one kill: " .. tostring(e.d[1]))
local r = rows()["Taragaman/Ragefire Chasm/1"]
assert(math.abs(r.chance - (0.2 * 20 + 1) / 21) < 1e-9, "chance " .. r.chance) -- not 324%
-- two different items in one corpse both count; trash corpses too
assert(L:Record("Creature-0-1-2-3-11520-B", "Ragefire Chasm", "n11520", "Taragaman", { 1, 2, 2, 1 }, now))
assert(e.k == 2 and e.d[1] == 2 and e.d[2] == 1)
assert(L:Record("Creature-0-1-2-3-999-C", "Ragefire Chasm", nil, nil, { 5, 5, 5 }, now))
assert(fi.db.loot.trash["Ragefire Chasm"].d[5] == 1)
-- kills saved before (more drops than kills) are left as they are, and read at most 100%
fi.db.loot.enc.n11520 = { n = "Taragaman", i = "Ragefire Chasm", k = 1, d = { [1] = 64, [2] = 3 } }
r = rows()
assert(r["Taragaman/Ragefire Chasm/1"].chance == 1, "a listed chance over 100%")
assert(r["Taragaman/Ragefire Chasm/2"].chance <= 1, "an unlisted chance over 100%")
assert(fi.db.loot.enc.n11520.d[1] == 64, "saved kills rewritten")
assert(r["Taragaman/Ragefire Chasm/1"].perKill == 500 * G)

-- --- #12: a 60-day-old 500g price and a fresh 20g one ----------------------------------
fi.db.loot.enc = {}
L.sources = { { name = "Arugal", key = "nA", instance = "Shadowfang Keep", items = { 10, 11, 12, 13, 14 },
  listed = { [10] = 0.05, [11] = 0.2, [12] = 0.2, [13] = 0.2, [14] = 0.2 } } }
items[10] = { mkt = 500 * G, qty = 1, seen = now - 60 * 86400 }
for id = 11, 14 do items[id] = { mkt = 20 * G, qty = 3, seen = now - 3600 } end
r = rows()
local old = r["Arugal/Shadowfang Keep/10"]
assert(old.priceOld and old.price == 500 * G)
assert(old.twink == false and old.rare == false, "an old price set a tag")
assert(r["Arugal/Shadowfang Keep/11"].twink, "the fresh 20g ones are the bracket's own")
local dg
for _, g in ipairs(L:Dungeons(L:Rows())) do if g.name == "Shadowfang Keep" then dg = g end end
assert(dg.best and dg.best.id ~= 10 and dg.best.price == 20 * G, "an old price as the most valuable drop")
-- an epic at an old price isn't a rare drop either
quality[10] = 4
assert(rows()["Arugal/Shadowfang Keep/10"].rare == false)
quality[10] = nil
-- no usual price at all (FI:ValuePrice gives none): no price, not the raw market one
function fi:ValuePrice(id) local it = items[id]; return it and it.usual end
items[11].usual = 18 * G
r = rows()
assert(r["Arugal/Shadowfang Keep/11"].price == 18 * G and r["Arugal/Shadowfang Keep/12"].price == nil)
fi.ValuePrice = nil

-- --- nit 11: a boss of the same name in two dungeons ------------------------------------
fi.db.loot.enc = {
  nA = { n = "Arugal", i = "Shadowfang Keep", k = 4, d = { [11] = 1 } },
  e1 = { n = "Arugal", i = "Shadowfang Keep", k = 2, d = { [11] = 1 } },          -- by encounter: merged
  e2 = { n = "Arugal", i = "Some Other Keep", k = 10, d = { [11] = 10, [15] = 1 } }, -- another dungeon's
}
items[15] = { mkt = 20 * G, qty = 3, seen = now - 3600 }
r = rows()
local here = r["Arugal/Shadowfang Keep/11"]
assert(here.kills == 6 and here.drops == 2, "kills " .. here.kills)
assert(not r["Arugal/Shadowfang Keep/15"], "another dungeon's drop under this boss")
assert(r["Arugal/Some Other Keep/11"].kills == 10 and r["Arugal/Some Other Keep/15"])
-- a wing's kill is saved under the whole instance's name: still this boss's
L.sources = { { name = "Herod", key = "nH", instance = "Scarlet Monastery Armory", items = { 11 }, listed = { [11] = 0.2 } } }
fi.db.loot.enc = {
  nH = { n = "Herod", i = "Scarlet Monastery", k = 3, d = {} },
  e3 = { n = "Herod", i = "Scarlet Monastery", k = 2, d = { [11] = 1 } },
  e4 = { n = "Herod", k = 1, d = {} }, -- (no dungeon: a guildmate's)
}
r = rows()
assert(r["Herod/Scarlet Monastery Armory/11"].kills == 6 and not r["Herod/Scarlet Monastery/11"])

print("ok")
