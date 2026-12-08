-- GoonbergLooter and disenchanting: gear looted this session is swapped for the
-- materials it gives (counted once, not twice); materials from gear you had before
-- the session aren't counted; ordinary loot and late materials count as usual.
local fi, env = dofile("tools/tests/addon.lua")

local now = 1000000
env.time = function() return now end
env.UnitName = function() return "Farmer" end
env.GetRealmName = function() return "Doomhowl" end
env.C_Timer = { After = function() end }

fi.db = { settings = {}, realms = {} }
fi.settings = fi.db.settings
function fi.Readable(msg) return type(msg) == "string" end
function fi:ItemIDFromLink(link)
  local id = type(link) == "string" and link:match("item:(%d+)")
  return id and tonumber(id)
end
local itemInfo = {
  [11178] = { "Large Radiant Shard", 1, 0, 0 },
  [10000] = { "Hydra Leather Legs", 3, 4000, 2 },
  [10001] = { "Old Bag Bracers", 3, 3000, 2 },
  [2589]  = { "Linen Cloth", 1, 13, 0 },
}
fi.GetItemInfo = function(arg)
  local id = type(arg) == "number" and arg or fi:ItemIDFromLink(arg)
  local e = id and itemInfo[id]
  if not e then return nil end
  return e[1], "|Hitem:" .. id .. "|h[" .. e[1] .. "]|h", e[2], 60, 1, "Misc", "Misc", 20, "", 134400, e[3], 0, 0, e[4]
end
function fi:ItemName(id) return itemInfo[id] and itemInfo[id][1] end
function fi:Realm() return {} end
function fi:Price(id) return id == 11178 and 19000 or id == 2589 and 100 or nil end
function fi:ValuePrice(id) return self:Price(id) end
fi.Disenchant = { IsMaterial = function(id) return id == 11178 end }

fi.load("Looter")
local LT = fi.Looter
LT:SetEnabled(true)

local function loot(id, n)
  local name = itemInfo[id][1]
  local link = "|cff0070dd|Hitem:" .. id .. "::::::::60:::::|h[" .. name .. "]|h|r"
  fi:Fire("CHAT_MSG_LOOT", "You receive loot: " .. link .. (n and n > 1 and ("x" .. n) or "") .. ".")
end
local function qty(id)
  for _, e in pairs(LT:Session().items) do if e.id == id then return e.qty end end
  return 0
end

-- two blue legs looted, then one disenchanted into a shard: one legs + one shard left
loot(10000); loot(10000)
assert(qty(10000) == 2)
fi:Fire("FI_DISENCHANTED", 10000)
assert(qty(10000) == 1, "the disenchanted legs are still counted")
loot(11178)
assert(qty(11178) == 1, "the shard from looted gear wasn't counted")

-- the second one too: the legs leave the list, the shards stay
now = now + 3
fi:Fire("FI_DISENCHANTED", 10000)
assert(qty(10000) == 0 and LT:Session().items["10000"] == nil, "the legs row should be gone")
loot(11178, 2)
assert(qty(11178) == 3)

-- gear from before the session: its shard isn't farmed loot, so it's not counted
now = now + 3
fi:Fire("FI_DISENCHANTED", 10001)
loot(11178)
assert(qty(11178) == 3, "a shard from old gear was counted")
-- ...and neither when we couldn't see which item it was
now = now + 3
fi:Fire("FI_DISENCHANTED", nil)
loot(11178)
assert(qty(11178) == 3, "a shard from an unknown disenchant was counted")
-- but anything that isn't a material still counts right after a disenchant
loot(2589, 4)
assert(qty(2589) == 4)

-- long after the disenchant, a shard (from a mob, say) counts again
now = now + LT.DE_WINDOW + 1
loot(11178)
assert(qty(11178) == 4, "a later shard should count as ordinary loot")

-- off: disenchants change nothing
LT:SetEnabled(false)
fi:Fire("FI_DISENCHANTED", 2589)
assert(qty(2589) == 4)
print("ok")
