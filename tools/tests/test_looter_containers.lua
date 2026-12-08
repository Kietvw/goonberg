-- GoonbergLooter and containers (clams, lockboxes): opening one looted this session
-- swaps it for what's inside (items and coins, counted once); one from before the
-- session gives loot that isn't counted; corpses, and a disenchant's own loot window,
-- aren't containers.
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
function fi.LastBag() return 0 end
local itemInfo = {
  [7973]  = { "Big-mouth Clam", 1, 0, 0 },
  [5374]  = { "Small Pearl", 2, 250, 0 },
  [4632]  = { "Ornate Bronze Lockbox", 1, 0, 0 },
  [2589]  = { "Linen Cloth", 1, 13, 0 },
  [10000] = { "Hydra Leather Legs", 3, 4000, 2 },
  [11178] = { "Large Radiant Shard", 1, 0, 0 },
}
fi.GetItemInfo = function(arg)
  local id = type(arg) == "number" and arg or fi:ItemIDFromLink(arg)
  local e = id and itemInfo[id]
  if not e then return nil end
  return e[1], "|Hitem:" .. id .. "|h[" .. e[1] .. "]|h", e[2], 60, 1, "Misc", "Misc", 20, "", 134400, e[3], 0, 0, e[4]
end
function fi:ItemName(id) return itemInfo[id] and itemInfo[id][1] end
function fi:Realm() return {} end
function fi:Price(id) return ({ [7973] = 50, [5374] = 3000, [4632] = 2000, [2589] = 100, [11178] = 19000 })[id] end
function fi:ValuePrice(id) return self:Price(id) end
fi.Disenchant = { IsMaterial = function(id) return id == 11178 end }

-- the loot window: where each slot's loot comes from
local sources = {}
env.GetNumLootItems = function() return #sources end
env.GetLootSourceInfo = function(slot) return sources[slot] end
local itemByGuid = {}
env.C_Item = { GetItemIDByGUID = function(guid) return itemByGuid[guid] end }

fi.load("Looter")
local LT = fi.Looter
LT:SetEnabled(true)

local function loot(id, n)
  local link = "|cffffffff|Hitem:" .. id .. "::::::::60:::::|h[" .. itemInfo[id][1] .. "]|h|r"
  fi:Fire("CHAT_MSG_LOOT", "You receive loot: " .. link .. (n and n > 1 and ("x" .. n) or "") .. ".")
end
local function qty(id)
  for _, e in pairs(LT:Session().items) do if e.id == id then return e.qty end end
  return 0
end
local function open(guid, item, slots)
  sources = {}
  for i = 1, slots or 1 do sources[i] = guid end
  if item then itemByGuid[guid] = item end
  fi:Fire("LOOT_OPENED")
end

-- fished up two clams, opened one: a pearl and its meat replace that clam
loot(7973, 2)
open("Item-5000-0-4000000000000001", 7973, 2)
assert(qty(7973) == 1, "the opened clam is still counted")
loot(5374); loot(2589)
fi:Fire("LOOT_CLOSED")
assert(qty(5374) == 1 and qty(2589) == 1, "the clam's contents weren't counted")

-- a lockbox looted this session: its coins count in its place
now = now + 5
loot(4632)
local raw = LT:Session().rawGold
open("Item-5000-0-4000000000000002", 4632)
fi:Fire("CHAT_MSG_MONEY", "You loot 1 Gold, 20 Silver")
fi:Fire("LOOT_CLOSED")
assert(qty(4632) == 0, "the opened lockbox should leave the list")
assert(LT:Session().rawGold == raw + 12000, "the lockbox's coins weren't counted")

-- a lockbox you had before the session: neither its items nor its coins count
now = now + 5
open("Item-5000-0-4000000000000003", 4632)
loot(5374)
fi:Fire("CHAT_MSG_MONEY", "You loot 3 Gold")
now = now + 1
fi:Fire("LOOT_CLOSED")
loot(5374) -- a late loot line from that box, inside the grace
assert(qty(5374) == 1 and LT:Session().rawGold == raw + 12000, "an old lockbox's loot was counted")

-- a container we can't name: its loot isn't counted (no double count either way)
now = now + 10
loot(7973)
local clams = qty(7973)
itemByGuid = {}
env.C_Container = nil
open("Item-5000-0-4000000000000004", nil)
loot(5374)
fi:Fire("LOOT_CLOSED")
assert(qty(5374) == 1 and qty(7973) == clams, "an unnamed container's loot was counted")
-- ...but named from the one locked bag item when the GUID can't be read
now = now + 10
env.C_Item = nil
env.C_Container = {
  GetContainerNumSlots = function() return 2 end,
  GetContainerItemInfo = function(_, slot) return slot == 2 and { itemID = 7973, isLocked = true } or { itemID = 2589 } end,
}
open("Item-5000-0-4000000000000005", nil)
assert(qty(7973) == clams - 1, "the locked clam wasn't taken off")
loot(5374)
fi:Fire("LOOT_CLOSED")
assert(qty(5374) == 2)

-- once the window has closed (past the grace), loot counts as usual again
now = now + LT.BOX_GRACE + 1
loot(5374)
assert(qty(5374) == 3)

-- a corpse: ordinary loot, and it ends any container window left open
now = now + 10
open("Item-5000-0-4000000000000006", nil) -- (no LOOT_CLOSED seen for this one)
open("Creature-0-5000-0-100-1234-0000000001", nil)
loot(2589, 3)
assert(qty(2589) == 4, "corpse loot after a container was skipped")

-- a disenchant's loot window comes from an item too, but it's not a container
now = now + 10
loot(10000)
fi:Fire("FI_DISENCHANTED", 10000)
open("Item-5000-0-4000000000000007", 10000)
loot(11178)
fi:Fire("LOOT_CLOSED")
assert(qty(10000) == 0 and qty(11178) == 1, "a disenchant was handled as a container too")

-- off: containers change nothing
LT:SetEnabled(false)
open("Item-5000-0-4000000000000008", 5374)
assert(qty(5374) == 3)
print("ok")
