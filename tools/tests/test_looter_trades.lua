-- GoonbergLooter and trades with players: gold in counts and gold out comes off (the
-- Trades line), items you get are added, loot from this session that you trade away
-- leaves the list (the gold you got replaces it, never both), and it can be turned off.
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
  [2770]  = { "Copper Ore", 1, 5, 0 },
  [11178] = { "Large Radiant Shard", 1, 0, 0 },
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
function fi:Price(id) return ({ [2770] = 100, [11178] = 19000, [2589] = 100 })[id] end
function fi:ValuePrice(id) return self:Price(id) end

fi.load("Looter")
local LT = fi.Looter
LT:SetEnabled(true)
assert(LT:TradesOn(), "trades should count by default")

local function loot(id, n)
  local link = "|cffffffff|Hitem:" .. id .. "::::::::60:::::|h[" .. itemInfo[id][1] .. "]|h|r"
  fi:Fire("CHAT_MSG_LOOT", "You receive loot: " .. link .. (n and n > 1 and ("x" .. n) or "") .. ".")
end
local function qty(id)
  for _, e in pairs(LT:Session().items) do if e.id == id then return e.qty end end
  return 0
end

-- a trade into a fresh session starts the timer
fi:Fire("FI_TRADE_COMPLETE", { who = "Bob", give = 0, take = 5000, gave = {}, got = {} })
assert(LT:IsRunning(), "a trade should start a fresh session")
assert(LT:Summary().tradeGold == 5000 and LT:Summary().total == 5000, "a tip should count")

-- farmed 20 ore, sold 15 of them to a player for 30s: 5 ore left, 30s in, not both
loot(2770, 20)
local before = LT:Summary().total
fi:Fire("FI_TRADE_COMPLETE", { who = "Bob", give = 0, take = 3000, gave = { 2770, 15 }, got = {} })
assert(qty(2770) == 5, "the ore traded away is still counted")
assert(LT:Summary().total == before - 15 * 100 + 3000)
-- more than you farmed (some from before): the rest just goes, the row leaves
fi:Fire("FI_TRADE_COMPLETE", { who = "Bob", give = 0, take = 1000, gave = { 2770, 8 }, got = {} })
assert(qty(2770) == 0 and LT:Session().items["2770"] == nil, "the ore row should be gone")
assert(LT:Summary().tradeGold == 9000)

-- bought 2 shards with 30g: they're added, the gold comes off
fi:Fire("FI_TRADE_COMPLETE", { who = "Ann", give = 300000, take = 0, gave = {}, got = { 11178, 2 } })
assert(qty(11178) == 2, "items you get should be added")
assert(LT:Summary().tradeGold == 9000 - 300000, "gold you pay should come off")

-- a swap: linen for ore
loot(2589, 4)
fi:Fire("FI_TRADE_COMPLETE", { who = "Ann", give = 0, take = 0, gave = { 2589, 4 }, got = { 2770, 3 } })
assert(qty(2589) == 0 and qty(2770) == 3)

-- nothing changed hands: nothing happens
local snap = LT:Summary().total
fi:Fire("FI_TRADE_COMPLETE", { who = "Ann", give = 0, take = 0, gave = {}, got = {} })
assert(LT:Summary().total == snap)

-- turned off: trades don't count
LT:Command("trades off")
assert(not LT:TradesOn())
fi:Fire("FI_TRADE_COMPLETE", { who = "Bob", give = 0, take = 99999, gave = {}, got = {} })
assert(LT:Summary().total == snap, "a trade counted while trades were off")
LT:Command("trades on")
assert(LT:TradesOn())

-- reset clears the trade gold too
LT:Reset()
assert(LT:Summary().tradeGold == 0 and LT:Summary().total == 0)
print("ok")
